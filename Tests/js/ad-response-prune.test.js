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
