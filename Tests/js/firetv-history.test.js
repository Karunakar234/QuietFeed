'use strict';
// QuietFeedFireTV/app/src/main/assets/History.js: what Continue and Watch Later on Fire TV are built from.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { JSDOM } = require('jsdom');

const source = fs.readFileSync(path.join(__dirname, '../../QuietFeedFireTV/app/src/main/assets/History.js'), 'utf8');
const ID = 'aaaaaaaaaaa';
const wait = (ms) => new Promise((done) => setTimeout(done, ms));

function open({ hash = `#/watch?v=${ID}`, time = 5, duration = 600, resume, playerClass = '' } = {}) {
  const dom = new JSDOM(`<!doctype html><div class="html5-video-player ${playerClass}"><video></video></div>`, {
    url: 'https://www.youtube.com/tv' + hash, runScripts: 'outside-only'
  });
  const { window } = dom;
  const sent = [];
  window.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => sent.push({ ...m }) } } };
  const video = window.document.querySelector('video');
  const state = { time, seeks: [] };
  Object.defineProperty(video, 'currentTime', { get: () => state.time, set: (v) => { state.time = v; state.seeks.push(v); } });
  Object.defineProperty(video, 'duration', { get: () => duration });
  if (resume) window.__qfResume = resume;
  window.eval(source);
  const play = async () => { video.dispatchEvent(new window.Event('playing')); await wait(80); };
  return { window, sent, state, play, close: () => window.close() };
}

test('reports the video, its place and the title from YouTube’s own player data', async () => {
  const page = open({ time: 42.7 });
  page.window.eval(`JSON.parse('{"videoDetails":{"videoId":"${ID}","title":"A title","author":"A channel"}}')`);
  await page.play();
  assert.deepEqual(page.sent, [{ type: 'playback', v: ID, title: 'A title', author: 'A channel', t: 42, d: 600 }]);
  page.close();
});

test('JSON.parse still returns the page’s data unchanged', () => {
  const page = open();
  assert.equal(page.window.eval(`JSON.stringify(JSON.parse('{"a":[1,null,{"b":"c"}]}'))`), '{"a":[1,null,{"b":"c"}]}');
  assert.throws(() => page.window.eval(`JSON.parse('{')`));
  page.close();
});

test('an ad, a page that is not a video, and a bad id report nothing', async () => {
  for (const options of [{ playerClass: 'ad-showing' }, { hash: '#/browse?c=home' }, { hash: '#/watch?v=../../evil' }, { hash: '' }]) {
    const page = open(options);
    await page.play();
    assert.deepEqual(page.sent, [], JSON.stringify(options));
    page.close();
  }
});

test('a live stream has no duration, so it is never offered to resume', async () => {
  const page = open({ duration: Infinity });
  await page.play();
  assert.equal(page.sent[0].d, 0);
  page.close();
});

test('resumes once, and not again after a reload or a manual seek back', async () => {
  const page = open({ time: 1, resume: { v: ID, t: 300, token: 'x' } });
  await page.play();
  assert.deepEqual(page.state.seeks, [300]);
  page.state.time = 0.5;
  await page.play();
  assert.deepEqual(page.state.seeks, [300]);
  page.close();
});

test('never moves a different video, one already under way, or to the very end', async () => {
  for (const options of [
    { time: 1, resume: { v: 'bbbbbbbbbbb', t: 300, token: 'a' } },
    { time: 90, resume: { v: ID, t: 300, token: 'b' } },
    { time: 1, resume: { v: ID, t: 598, token: 'c' } }
  ]) {
    const page = open(options);
    await page.play();
    assert.deepEqual(page.state.seeks, []);
    page.close();
  }
});

test('waits for the player to switch before crediting a new video with the old one’s place', async () => {
  const page = open({ time: 300 });
  let loaded = 'bbbbbbbbbbb';
  page.window.document.querySelector('.html5-video-player').getVideoData = () => ({ video_id: loaded, title: 'T' });
  await page.play();
  assert.deepEqual(page.sent, []);
  loaded = ID;
  await page.play();
  assert.equal(page.sent.length, 1);
  page.close();
});

test('leaving the video sends idle, so the menu stops offering to save it', async () => {
  const page = open();
  await page.play();
  page.window.location.hash = '#/browse';
  await wait(400);
  assert.deepEqual(page.sent.at(-1), { type: 'idle' });
  page.close();
});

test('Fire TV’s extra platforms use only rules the pinned engine understands', () => {
  const app = path.join(__dirname, '../../QuietFeedFireTV');
  const extra = JSON.parse(fs.readFileSync(path.join(app, 'app/src/main/assets/platforms-extra.json'), 'utf8'));
  const pinned = JSON.parse(fs.readFileSync(path.join(app, 'legacy-filter-assets/rules.json'), 'utf8'));
  const fields = new Set(pinned.rules.flatMap((rule) => Object.keys(rule)));
  const actions = new Set(pinned.rules.map((rule) => rule.action));
  const known = new Set(pinned.platforms.map((p) => p.id));
  for (const p of extra.platforms) assert.ok(!known.has(p.id), `${p.id} is already pinned`);
  for (const rule of extra.rules) {
    assert.ok(actions.has(rule.action), rule.action);
    for (const field of Object.keys(rule)) assert.ok(fields.has(field), `${rule.platform_id}.${rule.key}: ${field}`);
    // A hide rule whose label check was lost would hide everything its selectors match.
    assert.notEqual(rule.key, 'hide_sponsored');
  }
});
