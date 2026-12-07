const test = require('node:test');
const assert = require('node:assert/strict');
const { load, tick, defaultRules } = require('./harness');

// Ad schedule removal on YouTube: the engine deletes ad keys from the player response only.
// The fake fetch stands in for YouTube's player endpoint; no live provider data.
const AD_RESPONSE = () => ({
  adPlacements: [{ id: 'a' }], playerAds: [{ id: 'b' }], adSlots: [{ id: 'c' }],
  playerResponse: { adPlacements: [{ id: 'd' }] },
  videoDetails: { videoId: 'v1' }, streamingData: { formats: [1] }
});

function open(skip) {
  return load({
    url: 'https://m.youtube.com/watch?v=v1',
    rules: defaultRules('youtube', { skip_ads: skip }),
    beforeBoot: w => {
      w.Response = Response;
      w.Headers = Headers;
      w.fetch = async () => new Response(JSON.stringify(AD_RESPONSE()),
        { headers: { 'content-type': 'application/json', 'content-length': '999' } });
    }
  });
}

test('YouTube: the first player response has its ad schedule removed; video data is kept', async () => {
  const page = open(true);
  page.window.eval('var ytInitialPlayerResponse = ' + JSON.stringify(AD_RESPONSE()) + ';');
  const value = page.window.ytInitialPlayerResponse;
  assert.equal(value.adPlacements, undefined);
  assert.equal(value.playerAds, undefined);
  assert.equal(value.adSlots, undefined);
  assert.equal(value.videoDetails.videoId, 'v1');
  // Values made inside the page come from its own realm, so compare them as JSON.
  assert.equal(JSON.stringify(value.streamingData.formats), '[1]');
  page.close();
});

test('YouTube: a fetched player response has its ad schedule removed, including the nested one', async () => {
  const page = open(true);
  const data = await (await page.window.fetch('https://m.youtube.com/youtubei/v1/player?prettyPrint=false')).json();
  assert.equal(data.adPlacements, undefined);
  assert.equal(data.playerAds, undefined);
  assert.equal(data.adSlots, undefined);
  assert.equal(data.playerResponse.adPlacements, undefined);
  assert.equal(data.videoDetails.videoId, 'v1');
  page.close();
});

test('YouTube: other requests are passed through untouched', async () => {
  const page = open(true);
  const data = await (await page.window.fetch('https://m.youtube.com/youtubei/v1/next')).json();
  assert.deepEqual(data.adPlacements, [{ id: 'a' }]);
  page.close();
});

test('YouTube: with ad skipping off, nothing is removed', async () => {
  const page = open(false);
  page.window.eval('var ytInitialPlayerResponse = ' + JSON.stringify(AD_RESPONSE()) + ';');
  assert.equal(JSON.stringify(page.window.ytInitialPlayerResponse.adPlacements), '[{"id":"a"}]');
  const data = await (await page.window.fetch('https://m.youtube.com/youtubei/v1/player')).json();
  assert.deepEqual(data.adPlacements, [{ id: 'a' }]);
  page.close();
});

test('YouTube: turning ad skipping off at runtime stops removal', async () => {
  const page = open(true);
  page.window.__stillfeed.update(defaultRules('youtube', { skip_ads: false }));
  await tick(10);
  const data = await (await page.window.fetch('https://m.youtube.com/youtubei/v1/player')).json();
  assert.deepEqual(data.adPlacements, [{ id: 'a' }]);
  page.close();
});

// XMLHttpRequest path: a local server stands in for the player endpoint.
const http = require('node:http');
function serve() {
  return new Promise(resolve => {
    const server = http.createServer((req, res) => {
      res.writeHead(200, { 'content-type': 'application/json', 'access-control-allow-origin': '*' });
      res.end(JSON.stringify(AD_RESPONSE()));
    });
    server.listen(0, '127.0.0.1', () => resolve(server));
  });
}
function xhr(window, url, responseType) {
  return new Promise((resolve, reject) => {
    const request = new window.XMLHttpRequest();
    request.open('POST', url);
    if (responseType) request.responseType = responseType;
    request.onload = () => resolve(request);
    request.onerror = reject;
    request.send('{}');
  });
}

test('YouTube: a player response loaded with XMLHttpRequest has its ad schedule removed', async () => {
  const server = await serve();
  const base = `http://127.0.0.1:${server.address().port}`;
  const page = open(true);
  try {
    const text = JSON.parse((await xhr(page.window, `${base}/youtubei/v1/player?key=x`)).responseText);
    assert.equal(text.adPlacements, undefined);
    assert.equal(text.playerResponse.adPlacements, undefined);
    assert.equal(text.videoDetails.videoId, 'v1');
    const json = (await xhr(page.window, `${base}/youtubei/v1/player`, 'json')).response;
    assert.equal(json.playerAds, undefined);
    assert.equal(json.videoDetails.videoId, 'v1');
    const other = JSON.parse((await xhr(page.window, `${base}/youtubei/v1/next`)).responseText);
    assert.equal(other.adPlacements.length, 1, 'other requests are untouched');
  } finally {
    page.close();
    server.close();
  }
});

test('YouTube mobile: a get_watch response (a list of parts) has its ad schedule removed', async () => {
  const page = load({
    url: 'https://m.youtube.com/watch?v=v1',
    rules: defaultRules('youtube', { skip_ads: true }),
    beforeBoot: w => {
      w.Response = Response;
      w.Headers = Headers;
      w.fetch = async () => new Response(JSON.stringify([
        { playerResponse: { adPlacements: [1], playerAds: [2], videoDetails: { videoId: 'v1' } } },
        { response: { contents: {} }, adSlots: [3] }
      ]), { headers: { 'content-type': 'application/json' } });
    }
  });
  const data = await (await page.window.fetch('https://m.youtube.com/youtubei/v1/get_watch?prettyPrint=false')).json();
  assert.equal(data[0].playerResponse.adPlacements, undefined);
  assert.equal(data[0].playerResponse.playerAds, undefined);
  assert.equal(data[0].playerResponse.videoDetails.videoId, 'v1');
  assert.equal(data[1].adSlots, undefined);
  assert.ok(data[1].response.contents);
  page.close();
});

test('YouTube: endpoints that only start with "player" are not treated as the player', async () => {
  const page = open(true);
  const data = await (await page.window.fetch('https://m.youtube.com/youtubei/v1/player_heartbeat')).json();
  assert.equal(data.adPlacements.length, 1);
  page.close();
});
