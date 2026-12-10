const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { load, tick, defaultRules } = require('./harness');

// DEBUG ad probe for Spotify and Instagram. Fake responses stand in for provider traffic.
const probeLines = page => page.messages
  .filter(m => m.type === 'debug' && String(m.message).includes('mode=probe'))
  .map(m => String(m.message));

function open(platform, url, { diagnostics = true, fetchBody } = {}) {
  return load({
    url,
    rules: defaultRules(platform),
    beforeBoot: w => {
      w.Response = Response;
      w.Headers = Headers;
      w.fetch = async () => new Response(JSON.stringify(fetchBody || {}),
        { headers: { 'content-type': 'application/json' } });
    },
    afterEngine: w => { if (diagnostics) w.__stillfeed.setAdDiagnostics(true); }
  });
}

test('Spotify: an ad endpoint is reported by path and ad key names only', async () => {
  const page = open('spotify', 'https://open.spotify.com/', {
    fetchBody: { ads: [{ adId: 'SECRET-AD-ID', creative: 'https://cdn.example/a.mp3' }], slots: [], userName: 'listener' }
  });
  await page.window.fetch('https://spclient.wg.spotify.com/ads/v2/config/4uLU6hMCjMI75M1A2tKUQC?market=US&token=abc');
  await tick(50);
  const lines = probeLines(page);
  assert.equal(lines.length, 1);
  const line = lines[0];
  assert.match(line, /platform=spotify mode=probe source=fetch host=spclient\.wg endpoint=ads\/v2\/config\/:id op=- body=json/);
  assert.match(line, /adKeys=ads\+adId/);
  for (const secret of ['4uLU6hMCjMI75M1A2tKUQC', 'market', 'US', 'token', 'abc', 'SECRET-AD-ID', 'cdn.example', 'listener', 'https://']) {
    assert.equal(line.includes(secret), false, `probe line must not contain ${secret}`);
  }
  page.close();
});

test('Spotify: a GraphQL operation name is reported, its variables are not', async () => {
  const page = open('spotify', 'https://open.spotify.com/', { fetchBody: { data: { track: { name: 'Song' } } } });
  await page.window.fetch('https://api-partner.spotify.com/pathfinder/v1/query?operationName=getTrack&variables=%7B%22uri%22%3A%22spotify%3Atrack%3Ax%22%7D');
  await tick(50);
  const [line] = probeLines(page);
  assert.match(line, /host=api-partner endpoint=pathfinder\/v1\/query op=getTrack body=json adKeys=none/);
  assert.equal(line.includes('variables'), false);
  assert.equal(line.includes('Song'), false);
  page.close();
});

test('Spotify: a POST GraphQL body gives its operation name; its variables and hashes are not logged', async () => {
  const page = open('spotify', 'https://open.spotify.com/', { fetchBody: { data: {} } });
  await page.window.fetch('https://api-partner.spotify.com/pathfinder/v2/query', {
    method: 'POST',
    body: JSON.stringify({ operationName: 'queryAdSlots', variables: { uri: 'spotify:track:x' }, extensions: { persistedQuery: { sha256Hash: 'deadbeef' } } })
  });
  await tick(50);
  const [line] = probeLines(page);
  assert.match(line, /endpoint=pathfinder\/v2\/query op=queryAdSlots/);
  for (const secret of ['spotify:track', 'deadbeef', 'variables']) assert.equal(line.includes(secret), false, secret);
  page.close();
});

test('Spotify: service names stay readable; IDs are replaced', async () => {
  const page = open('spotify', 'https://open.spotify.com/', { fetchBody: {} });
  await page.window.fetch('https://gue1-spclient.spotify.com/gabo-receiver-service/public/v3/events/4uLU6hMCjMI75M1A2tKUQC/1234567');
  await tick(50);
  const [line] = probeLines(page);
  assert.match(line, /endpoint=gabo-receiver-service\/public\/v3\/events\/:id /);
  page.close();
});

test('Spotify: a repeated request is reported once', async () => {
  const page = open('spotify', 'https://open.spotify.com/', { fetchBody: { ads: [] } });
  for (let i = 0; i < 3; i++) await page.window.fetch('https://spclient.wg.spotify.com/ads/v2/config');
  await tick(50);
  assert.equal(probeLines(page).length, 1);
  page.close();
});

test('Instagram: a GraphQL XHR is reported by friendly name and sponsored key names', async () => {
  const server = await new Promise(resolve => {
    const s = http.createServer((req, res) => {
      res.writeHead(200, { 'content-type': 'application/json', 'access-control-allow-origin': '*' });
      res.end('for (;;);' + JSON.stringify({ data: { feed: { edges: [{ node: { is_ad: true, ad_id: '9988776655', sponsor_tags: [], caption: 'private text' } }] } } }));
    });
    s.listen(0, '127.0.0.1', () => resolve(s));
  });
  const page = open('instagram', 'https://www.instagram.com/');
  try {
    await new Promise((resolve, reject) => {
      const xhr = new page.window.XMLHttpRequest();
      xhr.open('POST', `http://127.0.0.1:${server.address().port}/api/graphql`);
      xhr.onload = resolve;
      xhr.onerror = reject;
      xhr.send('av=17841400000000000&fb_api_req_friendly_name=PolarisFeedTimelineQuery&variables=%7B%7D&doc_id=123');
    });
    await tick(50);
    const [line] = probeLines(page);
    assert.match(line, /platform=instagram mode=probe source=xhr host=127\.0\.0\.1 endpoint=api\/graphql op=PolarisFeedTimelineQuery body=json/);
    for (const key of ['is_ad', 'ad_id', 'sponsor_tags']) assert.ok(line.includes(key), `expected key name ${key}`);
    for (const secret of ['9988776655', 'private text', '17841400000000000', 'doc_id', '123']) {
      assert.equal(line.includes(secret), false, `probe line must not contain ${secret}`);
    }
  } finally {
    page.close();
    server.close();
  }
});

test('release builds never probe: with diagnostics off, fetch is not wrapped and nothing is posted', async () => {
  let nativeFetch;
  const page = load({
    url: 'https://open.spotify.com/',
    rules: defaultRules('spotify'),
    beforeBoot: w => {
      w.Response = Response;
      w.fetch = nativeFetch = async () => new Response('{"ads":[]}', { headers: { 'content-type': 'application/json' } });
    }
  });
  assert.equal(page.window.fetch, nativeFetch);
  await page.window.fetch('https://spclient.wg.spotify.com/ads/v2/config');
  await tick(50);
  assert.equal(probeLines(page).length, 0);
  page.close();
});

test('other platforms are not probed', async () => {
  const page = open('netflix', 'https://www.netflix.com/browse', { fetchBody: { ads: [] } });
  await page.window.fetch('https://www.netflix.com/api/ads');
  await tick(50);
  assert.equal(probeLines(page).length, 0);
  page.close();
});


test('Prime: debug diagnostics leave fetch and XHR unwrapped', async () => {
  let nativeFetch, nativeOpen, nativeSend;
  const page = load({ url: 'https://www.primevideo.com/detail/0ABC/', rules: defaultRules('amazon_prime'),
    beforeBoot: w => {
      w.fetch = nativeFetch = async () => new Response('{"ads":[]}', { headers: { 'content-type': 'application/json' } });
      nativeOpen = w.XMLHttpRequest.prototype.open;
      nativeSend = w.XMLHttpRequest.prototype.send;
    },
    afterEngine: w => w.__stillfeed.setAdDiagnostics(true)
  });
  try {
    assert.equal(page.window.fetch, nativeFetch);
    assert.equal(page.window.XMLHttpRequest.prototype.open, nativeOpen);
    assert.equal(page.window.XMLHttpRequest.prototype.send, nativeSend);
    await page.window.fetch('https://www.primevideo.com/api/example');
    await tick(50);
    assert.equal(probeLines(page).length, 0);
  } finally { page.close(); }
});
