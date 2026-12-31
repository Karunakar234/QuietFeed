const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');

// DailymotionPlayer.js: reports content progress from Dailymotion's documented Player SDK (window.dailymotion)
// through playbackStatus, never ad time, and never identifying data.
const SOURCE = bundledScript('DailymotionPlayer');
const ALLOWED_KEYS = ['airPlayVideoAvailable', 'airPlayVideoRouted', 'duration', 'errorCode', 'metadata', 'paused', 'position', 'status', 'type'];
const EVENTS = Object.fromEntries(['AD_START', 'AD_END', 'AD_ERROR', 'VIDEO_START', 'VIDEO_PLAYING', 'VIDEO_PAUSE',
  'VIDEO_TIMECHANGE', 'VIDEO_END', 'PLAYER_ERROR'].map((name) => [name, 'dm:' + name.toLowerCase()]));
const flush = () => new Promise((resolve) => setImmediate(resolve));

function fakePlayer() {
  const listeners = {};
  return {
    on(event, callback) { (listeners[event] ||= []).push(callback); },
    emit(name, state = {}) { for (const callback of listeners[EVENTS[name]] || []) callback(state); },
    count(name) { return (listeners[EVENTS[name]] || []).length; }
  };
}

async function setup({ url = 'https://www.dailymotion.com/video/xc97uz6', sdk = true, handler = true } = {}) {
  const dom = new JSDOM('<!doctype html><body></body>', { url, runScripts: 'outside-only' });
  const { window } = dom;
  const messages = [];
  let now = 1_000_000;
  window.Date.now = () => now;
  if (handler) window.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => messages.push(m) } } };
  const players = [fakePlayer()];
  if (sdk) window.dailymotion = { events: EVENTS, getAllPlayers: async () => players };
  window.eval(SOURCE);
  await flush();
  return { window, messages, players, advance: (ms) => { now += ms; }, close: () => window.close() };
}

test('reports content status from the SDK with only the allowed fields', async () => {
  const page = await setup();
  const [player] = page.players;
  player.emit('VIDEO_PLAYING', { videoTime: 12.5, videoDuration: 340, playerIsPlaying: true, videoTitle: 'secret', videoId: 'xc97uz6' });
  player.emit('VIDEO_PAUSE', { videoTime: 13, videoDuration: 340, playerIsPlaying: false });
  player.emit('VIDEO_END', { videoTime: 340, videoDuration: 340 });
  player.emit('PLAYER_ERROR', { videoTime: 0, videoDuration: 0 });
  assert.deepEqual(page.messages.map((m) => [m.status, m.position, m.duration, m.paused]), [
    ['playing', 12.5, 340, false], ['paused', 13, 340, true], ['ended', 340, 340, true], ['error', 0, 0, true]
  ]);
  for (const message of page.messages) {
    assert.deepEqual(Object.keys(message).sort(), ALLOWED_KEYS);
    assert.equal(message.type, 'playbackStatus');
    assert.equal(message.metadata, null);
    assert.ok(!JSON.stringify(message).includes('secret') && !JSON.stringify(message).includes('xc97uz6'));
  }
  page.close();
});

test('progress is throttled to one report every five seconds', async () => {
  const page = await setup();
  const [player] = page.players;
  const tick = (t) => player.emit('VIDEO_TIMECHANGE', { videoTime: t, videoDuration: 100, playerIsPlaying: true });
  tick(1); tick(2);
  page.advance(4999); tick(3);
  page.advance(1); tick(4);
  assert.deepEqual(page.messages.map((m) => m.position), [1, 4]);
  player.emit('VIDEO_TIMECHANGE', { videoTime: 5, videoDuration: 100, playerIsPlaying: false });
  page.advance(5000);
  player.emit('VIDEO_TIMECHANGE', { videoTime: 5, videoDuration: 100, playerIsPlaying: false });
  assert.equal(page.messages.at(-1).status, 'paused');
  page.close();
});

test('ad time is never reported as watch position', async () => {
  const page = await setup();
  const [player] = page.players;
  player.emit('VIDEO_PLAYING', { videoTime: 30, videoDuration: 100 });
  player.emit('AD_START', {});
  page.advance(10_000);
  player.emit('VIDEO_TIMECHANGE', { videoTime: 7, videoDuration: 15, playerIsPlaying: true });
  player.emit('VIDEO_PLAYING', { videoTime: 7, videoDuration: 15 });
  player.emit('VIDEO_PAUSE', { videoTime: 8, videoDuration: 15 });
  assert.equal(page.messages.length, 1, 'nothing is sent while an ad plays');
  player.emit('AD_END', {});
  player.emit('VIDEO_PLAYING', { videoTime: 30, videoDuration: 100 });
  assert.deepEqual(page.messages.map((m) => m.position), [30, 30]);
  // The state flag alone also suppresses a report, in case an ad event was missed.
  player.emit('VIDEO_PAUSE', { videoTime: 3, videoDuration: 15, adIsPlaying: true });
  assert.equal(page.messages.length, 2);
  // A failed ad hands back to content.
  player.emit('AD_START', {});
  player.emit('AD_ERROR', {});
  player.emit('VIDEO_PAUSE', { videoTime: 31, videoDuration: 100 });
  assert.equal(page.messages.at(-1).position, 31);
  page.close();
});

test('values are bounded and invalid numbers become zero', async () => {
  const page = await setup();
  const [player] = page.players;
  player.emit('VIDEO_PLAYING', { videoTime: 500, videoDuration: 100 });
  player.emit('VIDEO_PAUSE', { videoTime: Number.NaN, videoDuration: Number.POSITIVE_INFINITY });
  player.emit('VIDEO_PAUSE', { videoTime: -4, videoDuration: '90' });
  assert.deepEqual(page.messages.map((m) => [m.position, m.duration]), [[100, 100], [0, 0], [0, 0]]);
  page.close();
});

test('a player created after in-page navigation is attached once', async () => {
  const page = await setup();
  const replacement = fakePlayer();
  page.players.push(replacement);
  page.window.eval('void 0');
  await new Promise((resolve) => setTimeout(resolve, 5200));
  await flush();
  assert.equal(replacement.count('VIDEO_PLAYING'), 1);
  assert.equal(page.players[0].count('VIDEO_PLAYING'), 1, 'the first player is not attached twice');
  assert.equal(page.window.__quietfeedDailymotionPlayer.players, 2);
  replacement.emit('VIDEO_PLAYING', { videoTime: 2, videoDuration: 10 });
  assert.equal(page.messages.at(-1).position, 2);
  page.close();
});

test('players returned as promises, as the live SDK does, are attached', async () => {
  const dom = new JSDOM('<!doctype html><body></body>', { url: 'https://www.dailymotion.com/video/xc97uz6', runScripts: 'outside-only' });
  const { window } = dom;
  const messages = [];
  window.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => messages.push(m) } } };
  const player = fakePlayer();
  // getAllPlayers() returns a plain array whose entries are promises of players.
  window.dailymotion = { events: EVENTS, getAllPlayers: () => [Promise.resolve(player), Promise.reject(new Error('gone'))] };
  window.eval(SOURCE);
  await flush(); await flush();
  assert.equal(player.count('VIDEO_PLAYING'), 1);
  player.emit('VIDEO_PLAYING', { videoTime: 4, videoDuration: 40 });
  assert.equal(messages.at(-1).position, 4);
  window.close();
});

test('the bridge is inert off Dailymotion, without the SDK or the native handler, and installs once', async () => {
  for (const url of ['https://evil-dailymotion.com/video/x1', 'http://www.dailymotion.com/video/x1', 'https://www.youtube.com/watch?v=x']) {
    const page = await setup({ url });
    assert.equal(page.window.__quietfeedDailymotionPlayer, undefined, url);
    assert.equal(page.players[0].count('VIDEO_PLAYING'), 0, url);
    page.close();
  }
  const noHandler = await setup({ handler: false });
  assert.equal(noHandler.window.__quietfeedDailymotionPlayer, undefined);
  noHandler.close();
  const noSDK = await setup({ sdk: false });
  assert.equal(noSDK.window.__quietfeedDailymotionPlayer.players, 0);
  // The SDK can arrive after the script; a hidden document still attaches it.
  Object.defineProperty(noSDK.window.document, 'visibilityState', { value: 'hidden' });
  const late = fakePlayer();
  noSDK.window.dailymotion = { events: EVENTS, getAllPlayers: async () => [late] };
  await new Promise((resolve) => setTimeout(resolve, 1200));
  await flush();
  assert.equal(late.count('VIDEO_PLAYING'), 1);
  noSDK.close();
  const twice = await setup();
  twice.window.eval(SOURCE);
  await flush();
  assert.equal(twice.players[0].count('VIDEO_PLAYING'), 1);
  twice.close();
});
