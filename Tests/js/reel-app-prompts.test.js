const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// WebModel.appExperiencePromptSource and tiktokPromotionSource: the "Get the full experience" pop-ups that block
// Reels are closed with the site's own control, or hidden when there is none / the press is ignored (QF-SOCIAL-058).
const swift = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');
function extract(open) {
  const start = swift.indexOf(open) + open.length;
  return swift.slice(start, swift.indexOf('"""#', start)).replace(/\\#\((enabled)\)/, 'true');
}
const APP_PROMPT = require('./bundled-script').bundledScript('AppExperiencePrompt');
const TIKTOK = extract('private static func tiktokPromotionSource(_ rules: [FilterRule]) -> String {\n        let enabled = rules.contains { $0.key == "stay_in_quietfeed" }\n        return #"""');

function shut(w) {
  w.requestAnimationFrame = () => 0;
  w.setTimeout = () => 0;
  w.close();
}

function load(url, body, source) {
  const dom = new JSDOM(`<!doctype html><html><head></head><body>${body}</body></html>`,
    { url, runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  w.Element.prototype.getClientRects = function () { return this.hasAttribute('data-quietfeed-app-prompt') || this.hasAttribute('data-quietfeed-tiktok-promotion') ? [] : [{}]; };
  w.Element.prototype.getBoundingClientRect = function () { return { width: 40, height: 40, top: 0, left: 0 }; };
  const events = [];
  for (const el of w.document.querySelectorAll('[id]')) {
    for (const type of ['pointerdown', 'mousedown', 'click']) el.addEventListener(type, () => events.push(`${el.id}:${type}`));
  }
  w.eval(source);
  return { w, events };
}

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

test('Facebook pop-up with a Close control is pressed, not hidden', async () => {
  const { w, events } = load('https://m.facebook.com/reel/1/',
    '<div id="d" role="dialog">Get the full experience <button id="open">Open Facebook</button><button id="x" aria-label="Close"></button></div>', APP_PROMPT);
  await wait(60);
  assert.ok(events.includes('x:pointerdown') && events.includes('x:click'));
  assert.ok(!events.some((e) => e.startsWith('open:')));
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), false);
  shut(w);
});

test('Facebook reel Log in sheet without a dismiss control is hidden', async () => {
  const { w, events } = load('https://m.facebook.com/reel/1/',
    '<div id="d" role="dialog">Get the full experience <button id="login">Log in</button></div>', APP_PROMPT);
  await wait(60);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), true);
  assert.deepEqual(events, []);
  shut(w);
});

test('Unrelated Facebook dialogs are left alone', async () => {
  const { w, events } = load('https://m.facebook.com/',
    '<div id="d" role="dialog">Share this post <button id="x">Close</button></div>', APP_PROMPT);
  await wait(60);
  assert.deepEqual(events, []);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), false);
  shut(w);
});

test('TikTok pop-up is closed with a full press on Not now', async () => {
  const { w, events } = load('https://www.tiktok.com/foryou',
    '<div id="d" role="dialog" aria-label="Get the full app experience"><button id="open">Open TikTok</button><button id="no" aria-label="Not now"></button></div>', TIKTOK);
  await wait(60);
  assert.ok(events.includes('no:pointerdown') && events.includes('no:click'));
  assert.ok(!events.some((e) => e.startsWith('open:')));
  shut(w);
});

test('TikTok pop-up that ignores the press is hidden after 1.5s', async () => {
  const { w } = load('https://www.tiktok.com/foryou',
    '<div id="d" role="dialog" aria-label="Get the full app experience"><button id="open">Open TikTok</button><button id="no" aria-label="Not now"></button></div>', TIKTOK);
  await wait(60);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-tiktok-promotion'), false);
  await wait(1700);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-tiktok-promotion'), true);
  shut(w);
});

test('TikTok backdrop and X beside the card are part of the hidden layer', async () => {
  const { w } = load('https://www.tiktok.com/foryou',
    `<div id="feed"><video></video></div>
     <div id="layer" style="position:fixed"><div id="backdrop"></div><button id="no" aria-label="Not now"></button>
       <div id="d" role="dialog" aria-label="Get the full app experience"><button id="open">Open TikTok</button></div></div>`, TIKTOK);
  await wait(1800);
  assert.equal(w.document.getElementById('layer').hasAttribute('data-quietfeed-tiktok-promotion'), true);
  assert.equal(w.document.getElementById('feed').hasAttribute('data-quietfeed-tiktok-promotion'), false);
  shut(w);
});

test('Facebook never hides a wrapper that holds the reel video', async () => {
  const { w } = load('https://m.facebook.com/reel/1/',
    `<div id="page" style="position:fixed"><video></video>
       <div id="d" role="dialog">Get the full experience <button id="login">Log in</button></div></div>`, APP_PROMPT);
  await wait(60);
  assert.equal(w.document.getElementById('page').hasAttribute('data-quietfeed-app-prompt'), false);
  assert.equal(w.document.getElementById('d').hasAttribute('data-quietfeed-app-prompt'), true);
  shut(w);
});

test('Facebook reel viewer is centred on a black page only on reel pages', async () => {
  const body = `<div id="frame"><div id="list" style="scroll-snap-type: y mandatory">
    <div id="reel1"><div id="wrap"><video id="v"></video></div></div><div id="reel2"></div></div></div>`;
  const reel = load('https://m.facebook.com/reel/1/', body, APP_PROMPT);
  Object.defineProperty(reel.w.HTMLElement.prototype, 'offsetHeight', { get() { return this.id === 'frame' ? 698 : 0; } });
  await wait(400);
  const frame = reel.w.document.getElementById('frame');
  assert.ok(frame.hasAttribute('data-quietfeed-reel-frame'));
  assert.ok(reel.w.document.documentElement.hasAttribute('data-quietfeed-reel-page'));
  assert.equal(reel.w.document.getElementById('v').style.height, '');
  shut(reel.w);
  const feed = load('https://m.facebook.com/', body, APP_PROMPT);
  await wait(60);
  assert.equal(feed.w.document.getElementById('frame').hasAttribute('data-quietfeed-reel-frame'), false);
  assert.equal(feed.w.document.documentElement.hasAttribute('data-quietfeed-reel-page'), false);
  shut(feed.w);
});
