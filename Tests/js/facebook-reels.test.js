const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');

// FacebookReels.js: one playing reel, position kept across comment sheets, provider-confirmed double-tap Like,
// state-only messages, and full cleanup on leaving Reels (QF-FB-REELS-001).
const SOURCE = bundledScript('FacebookReels');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const ALLOWED_KEYS = new Set(['type', 'active', 'state', 'muted', 'event']);

function reelBody(count = 3) {
  let items = '';
  for (let i = 0; i < count; i += 1) {
    items += `<div id="item${i}" class="item"><video id="v${i}" data-top="${i * 768}"></video>
      <div role="button" aria-label="Like" id="like${i}"></div><div role="button" aria-label="Comment" id="comment${i}"></div></div>`;
  }
  return `<div id="list" style="scroll-snap-type: y mandatory">${items}</div>`;
}

function shortSnapBody() {
  return `<div id="frame"><div id="list" style="height: 694px; scroll-snap-type: y mandatory">
    <div id="item0" class="item" style="height: 644px"><video id="v0" data-top="0"></video></div>
    <div id="item1" class="item" style="height: 644px"><video id="v1" data-top="768"></video></div>
  </div></div>`;
}

function open(url = 'https://m.facebook.com/reel/123/', body = reelBody(), setup = () => {}) {
  const dom = new JSDOM(`<!doctype html><html><head></head><body>${body}</body></html>`,
    { url, runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  const P = w.HTMLMediaElement.prototype;
  Object.defineProperty(P, 'paused', { configurable: true, get() { return this._paused !== false; } });
  Object.defineProperty(P, 'ended', { configurable: true, get() { return !!this._ended; } });
  Object.defineProperty(P, 'readyState', { configurable: true, get() { return 4; } });
  Object.defineProperty(P, 'currentTime', { configurable: true, get() { return this._time || 0; }, set(v) { this._time = v; } });
  Object.defineProperty(P, 'muted', {
    configurable: true, get() { return this._muted !== false; },
    set(v) { this._muted = !!v; this.dispatchEvent(new w.Event('volumechange')); }
  });
  P.play = function () {
    if (this._paused !== false) { this._paused = false; this.dispatchEvent(new w.Event('play')); this.dispatchEvent(new w.Event('playing')); }
    return Promise.resolve();
  };
  P.pause = function () {
    if (this._paused === false) { this._paused = true; this.dispatchEvent(new w.Event('pause')); }
  };
  P.load = function () { this._loads = (this._loads || 0) + 1; };
  w.Element.prototype.getBoundingClientRect = function () {
    if (this.tagName === 'VIDEO') {
      const top = Number(this.getAttribute('data-top'));
      return { top, bottom: top + 768, height: 768, width: 400, left: 0, right: 400 };
    }
    return { top: 0, bottom: 40, height: 40, width: 40, left: 0, right: 40 };
  };
  w.Element.prototype.getClientRects = function () { return this.hasAttribute('hidden') ? [] : [{}]; };
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => messages.push(m) } } };
  setup(w);
  w.eval(SOURCE);
  const $ = (id) => w.document.getElementById(id);
  const playing = () => [...w.document.querySelectorAll('video')].filter((v) => !v.paused).map((v) => v.id);
  return { dom, w, messages, $, playing };
}

function swipeTo(ctx, index) {
  for (const v of ctx.w.document.querySelectorAll('video')) {
    const i = Number(v.id.slice(1));
    v.setAttribute('data-top', String((i - index) * 768));
  }
  ctx.$('list').dispatchEvent(new ctx.w.Event('scroll'));
}

function tap(ctx, target, x = 200, y = 300, startY = y) {
  const start = new ctx.w.Event('touchstart', { bubbles: true });
  start.touches = [{ clientX: x, clientY: startY }];
  target.dispatchEvent(start);
  const event = new ctx.w.Event('touchend', { bubbles: true, cancelable: true });
  event.changedTouches = [{ clientX: x, clientY: y }];
  event.touches = [];
  target.dispatchEvent(event);
}

function close(ctx) {
  ctx.w.requestAnimationFrame = () => 0;
  ctx.w.setTimeout = () => 0;
  ctx.w.close();
}

test('does nothing outside Reels pages', async () => {
  const ctx = open('https://m.facebook.com/', reelBody());
  await wait(60);
  assert.deepEqual(ctx.messages, []);
  assert.deepEqual(ctx.playing(), []);
  close(ctx);
});

test('plays only the reel that fills the screen and reports state words only', async () => {
  const ctx = open();
  await wait(60);
  assert.deepEqual(ctx.playing(), ['v0']);
  const last = ctx.messages.at(-1);
  assert.equal(last.type, 'facebookReels');
  assert.equal(last.active, true);
  assert.equal(last.state, 'playing');
  for (const m of ctx.messages) for (const key of Object.keys(m)) assert.ok(ALLOWED_KEYS.has(key), key);
  assert.equal(ctx.$('v1').preload, 'auto', 'the next reel is preloaded through the standard hint');
  close(ctx);
});

test('swiping moves playback to the new reel and pauses the previous one', async () => {
  const ctx = open();
  await wait(60);
  swipeTo(ctx, 1);
  await wait(60);
  assert.deepEqual(ctx.playing(), ['v1']);
  swipeTo(ctx, 0);
  await wait(60);
  assert.deepEqual(ctx.playing(), ['v0']);
  close(ctx);
});

test('full-height fitting marks the real snap items and preserves one-reel stops', async () => {
  const ctx = open('https://m.facebook.com/reel/123/', shortSnapBody());
  await wait(60);
  assert.equal(ctx.$('frame').hasAttribute('data-quietfeed-reel-fit'), true);
  assert.equal(ctx.$('list').hasAttribute('data-quietfeed-reel-fit-item'), true);
  assert.equal(ctx.$('item0').hasAttribute('data-quietfeed-reel-fit-reel'), true);
  assert.equal(ctx.$('item1').hasAttribute('data-quietfeed-reel-fit-reel'), true);
  const style = ctx.w.document.querySelector('[data-quietfeed-reel-fit-style]').textContent;
  assert.match(style, /scroll-snap-align: start !important/);
  assert.match(style, /scroll-snap-stop: always !important/);
  close(ctx);
});

test('a stray off-screen video that starts is paused, so two reels never play together', async () => {
  const ctx = open();
  await wait(60);
  ctx.$('v2').play();
  await wait(20);
  assert.deepEqual(ctx.playing(), ['v0']);
  close(ctx);
});

test('a reel the person paused stays paused while the page changes around it', async () => {
  const ctx = open();
  await wait(60);
  ctx.$('v0').pause();
  await wait(60);
  ctx.$('list').appendChild(ctx.w.document.createElement('div'));
  ctx.$('list').dispatchEvent(new ctx.w.Event('scroll'));
  await wait(60);
  assert.deepEqual(ctx.playing(), []);
  assert.equal(ctx.messages.at(-1).state, 'paused');
  close(ctx);
});

test('the sound choice carries to the next reel', async () => {
  const ctx = open();
  await wait(60);
  ctx.$('v0').muted = false;
  swipeTo(ctx, 1);
  await wait(60);
  assert.equal(ctx.$('v1').muted, false);
  assert.equal(ctx.messages.at(-1).muted, false);
  close(ctx);
});

test('closing comments restores a reset position and resumes playback', async () => {
  const ctx = open();
  await wait(60);
  const video = ctx.$('v0');
  video.currentTime = 12;
  // Facebook pauses, then shows its sheet, then resets the video.
  video.pause();
  const sheet = ctx.w.document.createElement('div');
  sheet.setAttribute('role', 'dialog');
  ctx.w.document.body.appendChild(sheet);
  await wait(60);
  video.currentTime = 0;
  sheet.remove();
  await wait(60);
  assert.equal(video.currentTime, 12);
  assert.deepEqual(ctx.playing(), ['v0']);
  close(ctx);
});

for (const closing of ['faded', 'visibility', 'aria-hidden wrapper', 'offscreen']) {
  test('closing comments that stay mounted (' + closing + ') still restores and resumes', async () => {
    const ctx = open();
    const doc = ctx.w.document;
    doc.head.insertAdjacentHTML('beforeend',
      '<style>.faded{opacity:0;pointer-events:none}.gone{visibility:hidden}</style>');
    await wait(60);
    const video = ctx.$('v0');
    video.currentTime = 12;
    video.pause();
    doc.body.insertAdjacentHTML('beforeend', '<div id="wrap"><div role="dialog" id="sheet" class="sheet">Comments</div></div>');
    await wait(60);
    video.currentTime = 0;
    const sheet = ctx.$('sheet');
    // Facebook closes the sheet without removing it.
    if (closing === 'faded') sheet.classList.add('faded');
    if (closing === 'visibility') sheet.classList.add('gone');
    if (closing === 'aria-hidden wrapper') ctx.$('wrap').setAttribute('aria-hidden', 'true');
    if (closing === 'offscreen') {
      sheet.getBoundingClientRect = () => ({ top: 768, bottom: 1368, height: 600, width: 400, left: 0, right: 400 });
      sheet.className = 'sheet closed';
    }
    await wait(60);
    assert.equal(video.currentTime, 12);
    assert.deepEqual(ctx.playing(), ['v0']);
    close(ctx);
  });
}

test('a comment sheet still fading in keeps the reel as Facebook set it', async () => {
  const ctx = open();
  const doc = ctx.w.document;
  doc.head.insertAdjacentHTML('beforeend', '<style>.entering{opacity:0}</style>');
  await wait(60);
  const video = ctx.$('v0');
  video.currentTime = 12;
  video.pause();
  doc.body.insertAdjacentHTML('beforeend', '<div role="dialog" id="sheet" class="entering">Comments</div>');
  await wait(60);
  video.currentTime = 0;
  ctx.$('sheet').classList.add('still');
  await wait(60);
  assert.equal(video.currentTime, 0);
  assert.deepEqual(ctx.playing(), []);
  close(ctx);
});

test('double tap presses Facebook\'s Like once and reports only after Facebook confirms', async () => {
  const ctx = open();
  await wait(60);
  const like = ctx.$('like0');
  let presses = 0;
  like.addEventListener('click', () => { presses += 1; setTimeout(() => like.setAttribute('aria-pressed', 'true'), 50); });
  tap(ctx, ctx.$('v0'));
  await wait(30);
  assert.equal(presses, 0, 'a single tap is Facebook\'s own pause');
  tap(ctx, ctx.$('v0'));
  await wait(400);
  assert.equal(presses, 1);
  assert.ok(ctx.messages.some((m) => m.event === 'liked'));
  // Already liked: a second double tap never toggles it back.
  await wait(400);
  tap(ctx, ctx.$('v0'));
  tap(ctx, ctx.$('v0'));
  await wait(60);
  assert.equal(presses, 1);
  close(ctx);
});

test('a tap on the reel reports a tap word for the header, and taps on controls do not', async () => {
  const ctx = open();
  await wait(60);
  const taps = () => ctx.messages.filter((m) => m.event === 'tapped').length;
  tap(ctx, ctx.$('comment0'));
  await wait(30);
  assert.equal(taps(), 0);
  tap(ctx, ctx.$('v0'));
  await wait(30);
  assert.equal(taps(), 1);
  const last = ctx.messages.filter((m) => m.event === 'tapped').at(-1);
  assert.equal(JSON.stringify(last), JSON.stringify({ type: 'facebookReels', active: true, event: 'tapped' }));
  close(ctx);
});

test('an unconfirmed Like press reports nothing, and taps on controls never like', async () => {
  const ctx = open();
  await wait(60);
  let presses = 0;
  ctx.$('like0').addEventListener('click', () => { presses += 1; });
  tap(ctx, ctx.$('comment0'));
  tap(ctx, ctx.$('comment0'));
  await wait(30);
  assert.equal(presses, 0);
  tap(ctx, ctx.$('v0'));
  tap(ctx, ctx.$('v0'));
  await wait(2900);
  assert.equal(presses, 1);
  assert.ok(!ctx.messages.some((m) => m.event === 'liked'));
  close(ctx);
});

test('Retry reloads the visible reel through its own element and keeps the position', async () => {
  const ctx = open();
  await wait(60);
  const video = ctx.$('v0');
  video.currentTime = 7;
  assert.equal(ctx.w.__quietfeedFacebookReels.command('retry'), true);
  assert.equal(video._loads, 1);
  video.dispatchEvent(new ctx.w.Event('loadedmetadata'));
  assert.equal(video.currentTime, 7);
  assert.equal(ctx.w.__quietfeedFacebookReels.command('unknown'), false);
  close(ctx);
});

test('glass controls act only on the visible reel: toggle, skip within bounds, seek, mute, snapshot', async () => {
  const ctx = open();
  await wait(60);
  const video = ctx.$('v0');
  Object.defineProperty(video, 'duration', { configurable: true, value: 120 });
  const reels = ctx.w.__quietfeedFacebookReels;
  video.currentTime = 50;
  assert.deepEqual(JSON.parse(JSON.stringify(reels.snapshot())), { time: 50, duration: 120, paused: false, muted: true });
  assert.equal(reels.command('skip', 10), true);
  assert.equal(video.currentTime, 60);
  video.currentTime = 20;
  assert.equal(reels.command('skip', -30), true);
  assert.equal(video.currentTime, 0, 'never before the start');
  reels.command('seekTo', 500);
  assert.ok(video.currentTime < 120, 'never past the end');
  assert.equal(reels.command('skip', 600), false, 'oversized skips are refused');
  assert.equal(reels.command('skip', Number.NaN), false);
  assert.equal(reels.command('seekTo', -5), false);
  reels.command('toggle');
  assert.equal(video.paused, true);
  await wait(30);
  reels.command('toggle');
  assert.equal(video.paused, false, 'a paused reel plays again from the control');
  reels.command('mute');
  assert.equal(video.muted, false);
  assert.deepEqual(ctx.playing(), ['v0'], 'other reels stay paused');
  close(ctx);
});

test('controls do nothing outside Reels', async () => {
  const ctx = open('https://m.facebook.com/', reelBody());
  await wait(60);
  assert.equal(ctx.w.__quietfeedFacebookReels.command('toggle'), false);
  assert.equal(ctx.w.__quietfeedFacebookReels.snapshot(), null);
  close(ctx);
});

test('leaving Reels stops everything; evaluating again keeps one coordinator', async () => {
  const ctx = open();
  await wait(60);
  ctx.w.eval(SOURCE);
  await wait(60);
  const plays = ctx.messages.filter((m) => m.state === 'playing').length;
  ctx.w.history.pushState({}, '', '/');
  await wait(30);
  assert.equal(JSON.stringify(ctx.messages.at(-1)), JSON.stringify({ type: 'facebookReels', active: false }));
  const count = ctx.messages.length;
  swipeTo(ctx, 1);
  ctx.$('v2').play();
  await wait(60);
  assert.equal(ctx.messages.length, count, 'no listener survives leaving Reels');
  assert.ok(plays <= 2);
  ctx.w.history.pushState({}, '', '/reel/456/');
  await wait(60);
  assert.equal(ctx.messages.filter((m) => m.active === true).length > 0, true);
  close(ctx);
});

test('other sites and insecure pages are ignored', async () => {
  for (const url of ['http://m.facebook.com/reel/1/', 'https://www.instagram.com/reel/1/', 'https://facebook.example.com/reel/1/']) {
    const ctx = open(url);
    await wait(30);
    assert.deepEqual(ctx.messages, [], url);
    assert.equal(ctx.w.__quietfeedFacebookReels, undefined, url);
    close(ctx);
  }
});

for (const change of ['swipe', 'another reel', 'comments', 'source change']) {
  test('Facebook does not combine taps across ' + change, async t => {
    const ctx = open();
    t.after(() => close(ctx));
    await wait(60);
    let presses = 0;
    for (const id of ['like0', 'like1']) ctx.$(id).onclick = () => presses++;
    const v = ctx.$('v0');
    tap(ctx, v, 200, 300, change === 'swipe' ? 600 : 300);
    if (change === 'another reel') { swipeTo(ctx, 1); await wait(60); }
    if (change === 'comments') ctx.w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog"></div>');
    if (change === 'source change') Object.defineProperty(v, 'currentSrc', {value:'new'});
    tap(ctx, change === 'another reel' ? ctx.$('v1') : v);
    assert.equal(presses, 0);
  });
}

for (const change of ['new source', 'offscreen', 'new route', 'hidden item', 'horizontal exit']) {
  test('Facebook discards saved comment position for ' + change, async t => {
    const ctx = open();
    t.after(() => close(ctx));
    await wait(60);
    const video = ctx.$('v0');
    video.currentTime = 18;
    video.pause();
    ctx.w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog"></div>');
    await wait(60);
    video.currentTime = 0;
    if (change === 'new source') Object.defineProperty(video, 'currentSrc', {value:'new'});
    if (change === 'new route') ctx.w.history.pushState({}, '', '/reel/456/');
    if (change === 'offscreen') video.dataset.top = '-768';
    if (change === 'hidden item') ctx.$('item0').hidden = true;
    if (change === 'horizontal exit') {
      const rect = video.getBoundingClientRect();
      video.getBoundingClientRect = () => ({ ...rect, left: -400, right: 0 });
    }
    ctx.w.document.querySelector('[role="dialog"]').remove();
    await wait(60);
    assert.equal(video.currentTime, 0);
    assert.equal(video.paused, true);
  });
}

for (const scenario of ['pending press', 'hidden control', 'untappable control', 'retargeted control', 'recycled video',
  'unrelated label', 'replacement button', 'swipe before confirmation']) {
  test('Facebook Reel Like safety: ' + scenario, async t => {
    const ctx = open();
    t.after(() => close(ctx));
    await wait(60);
    const v = ctx.$('v0'), button = ctx.$('like0');
    let presses = 0;
    button.onclick = () => presses++;
    if (scenario === 'hidden control') button.setAttribute('aria-hidden', 'true');
    if (scenario === 'untappable control') button.style.pointerEvents = 'none';
    if (scenario === 'retargeted control') {
      button.addEventListener('pointerdown', () => button.setAttribute('aria-label', 'Share'));
    }
    const doubleTap = () => { tap(ctx, v); tap(ctx, v); };
    doubleTap();
    if (scenario === 'pending press') doubleTap();
    assert.equal(presses, ['hidden control', 'untappable control', 'retargeted control'].includes(scenario) ? 0 : 1);
    if (scenario === 'recycled video') {
      Object.defineProperty(v, 'currentSrc', {value:'new'});
      button.setAttribute('aria-pressed', 'true');
    }
    if (scenario === 'swipe before confirmation') {
      swipeTo(ctx, 1);
      button.setAttribute('aria-pressed', 'true');
    }
    if (scenario === 'unrelated label') ctx.$('item0').insertAdjacentHTML('beforeend', '<span aria-label="Unlike"></span>');
    if (scenario === 'replacement button') button.outerHTML = '<button aria-label="Unlike"></button>';
    await wait(340);
    assert.equal(ctx.messages.filter(m => m.event === 'liked').length, scenario === 'replacement button' ? 1 : 0);
  });
}

test('glass controls yield immediately to comments, a half swipe and a route change', async () => {
  const ctx = open();
  await wait(60);
  const reel = ctx.w.__quietfeedFacebookReels;
  const video = ctx.$('v0');
  Object.defineProperty(video, 'duration', { configurable: true, value: 100 });
  const blocked = () => {
    assert.equal(reel.snapshot(), null);
    for (const name of ['toggle', 'mute', 'skip', 'seekTo', 'retry']) assert.equal(reel.command(name, 10), false);
    assert.equal(video.currentTime, 0);
    assert.equal(video.muted, true);
    assert.equal(video.paused, false);
  };
  ctx.w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog" id="comments"></div>');
  blocked();
  ctx.$('comments').remove();
  assert.ok(reel.snapshot());
  video.setAttribute('data-top', '-384');
  blocked();
  video.setAttribute('data-top', '0');
  assert.ok(reel.snapshot());
  ctx.w.history.replaceState({}, '', '/friends/');
  blocked();
  close(ctx);
});

test('portrait reel fills the snap item and yields to comments, rotation and route changes', async t => {
  const ctx = open(undefined, shortSnapBody());
  t.after(() => close(ctx));
  const { w, $ } = ctx;
  w.innerWidth = 360;
  const v = $('v0');
  v.style.cssText = 'position:absolute;height:610px';
  const original = v.style.cssText;
  const marker = 'data-quietfeed-reel-cover';
  const metadata = (width, height) => {
    Object.defineProperties(v, {
      videoWidth: { configurable: true, value: width },
      videoHeight: { configurable: true, value: height }
    });
    v.dispatchEvent(new w.Event('loadedmetadata'));
  };
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
  metadata(1080, 1920);
  await wait(70);
  assert.equal(v.hasAttribute(marker), true);
  assert.equal(w.getComputedStyle(v).objectFit, 'cover');
  assert.equal($('v1').hasAttribute(marker), false);
  const sheet = w.document.createElement('div');
  sheet.setAttribute('role', 'dialog');
  w.document.body.append(sheet);
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
  sheet.remove();
  await wait(70);
  assert.equal(v.hasAttribute(marker), true);
  w.innerWidth = 900;
  w.dispatchEvent(new w.Event('resize'));
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
  w.innerWidth = 360;
  metadata(1920, 1080);
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
  metadata(1080, 1920);
  await wait(70);
  assert.equal(v.hasAttribute(marker), true);
  w.history.pushState({}, '', '/');
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
  assert.equal(v.style.cssText, original);
});

test('cover keeps in-flow video sizing and ignores thumbnails and square clips', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  const v = ctx.$('v0');
  ctx.w.innerWidth = 360;
  Object.defineProperties(v, {
    videoWidth: { value: 1080 },
    videoHeight: { configurable: true, value: 1080 }
  });
  const marker = 'data-quietfeed-reel-cover';
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
  Object.defineProperty(v, 'videoHeight', { value: 1920 });
  const bounds = v.getBoundingClientRect.bind(v);
  v.getBoundingClientRect = () => ({ ...bounds(), width: 130, right: 130 });
  ctx.w.dispatchEvent(new ctx.w.Event('resize'));
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
  v.getBoundingClientRect = bounds;
  ctx.w.dispatchEvent(new ctx.w.Event('resize'));
  await wait(70);
  assert.equal(v.getAttribute(marker), 'fit');
  swipeTo(ctx, 1);
  await wait(70);
  assert.equal(v.hasAttribute(marker), false);
});

for (const mode of ['native', 'standard']) {
  test('Reel controls yield to ' + mode + ' fullscreen and recover without seeking', async t => {
    const ctx = open();
    t.after(() => close(ctx));
    await wait(80);
    const { w, $ } = ctx;
    const api = w.__quietfeedFacebookReels;
    const video = $('v0');
    video.currentTime = 14;
    function fullscreen(active) {
      if (mode === 'native') video.dispatchEvent(new w.Event(active ? 'webkitbeginfullscreen' : 'webkitendfullscreen'));
      else {
        Object.defineProperty(w.document, 'fullscreenElement', { configurable: true, value: active ? video : null });
        w.document.dispatchEvent(new w.Event('fullscreenchange'));
      }
    }
    fullscreen(true);
    assert.equal(api.snapshot(), null);
    assert.equal(api.command('toggle'), false);
    assert.equal(api.command('mute'), false);
    assert.equal(video.paused, false);
    fullscreen(false);
    await wait(70);
    assert.equal(api.snapshot().time, 14);
    assert.equal(api.command('toggle'), true);
    assert.equal(video.paused, true);
  });
}

test('an ended Reel cannot rewind the native fullscreen player', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(80);
  const video = ctx.$('v0');
  video.currentTime = 32;
  video._ended = true;
  video.dispatchEvent(new ctx.w.Event('ended'));
  video.dispatchEvent(new ctx.w.Event('webkitbeginfullscreen'));
  await wait(800);
  assert.equal(video.currentTime, 32);
});


// QF-FB-REELS-002: full-screen pager, settle-only switching, sheets, Back and cleanup.
const PAGER = 'data-quietfeed-reel-pager';
const LOCK = 'data-quietfeed-reel-sheet-open';
const pagerCss = (ctx) => ctx.w.document.querySelector('[data-quietfeed-reel-pager-style]').textContent;
function moveTo(ctx, offsets) {
  for (const [id, top] of Object.entries(offsets)) ctx.$(id).setAttribute('data-top', String(top));
  ctx.$('list').dispatchEvent(new ctx.w.Event('scroll'));
}

test('Facebook\'s own snap list becomes a one-reel pager with scoped snapping', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  assert.equal(ctx.$('list').hasAttribute(PAGER), true);
  const css = pagerCss(ctx);
  assert.match(css, /scroll-snap-type: y mandatory !important/);
  assert.match(css, /overscroll-behavior-y: contain !important/);
  assert.match(css, /scroll-behavior: auto !important/);
  assert.match(css, /overflow-x: hidden !important/);
  assert.match(css, /> \* \{ scroll-snap-align: start !important; scroll-snap-stop: always !important; box-sizing: border-box !important; \}/);
  assert.equal(ctx.w.document.querySelectorAll(`[${PAGER}]`).length, 1, 'only the list Facebook scrolls');
});

test('rapid consecutive swipes settle on exactly one playing reel', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  swipeTo(ctx, 1);
  swipeTo(ctx, 2);
  await wait(250);
  assert.deepEqual(ctx.playing(), ['v2']);
  swipeTo(ctx, 1);
  swipeTo(ctx, 0);
  await wait(250);
  assert.deepEqual(ctx.playing(), ['v0']);
});

test('a slow partial swipe keeps the current reel until it settles on the next', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  moveTo(ctx, { v0: -300, v1: 468, v2: 1236 });
  await wait(40);
  assert.deepEqual(ctx.playing(), ['v0'], 'no switch while the old reel still fills most of the screen');
  moveTo(ctx, { v0: -500, v1: 268, v2: 1036 });
  await wait(40);
  assert.deepEqual(ctx.playing(), ['v0'], 'hysteresis: still held mid-swipe');
  // The snap completes and the scroll stops.
  moveTo(ctx, { v0: -768, v1: 0, v2: 768 });
  await wait(250);
  assert.deepEqual(ctx.playing(), ['v1']);
  assert.equal(ctx.$('v0').paused, true, 'the previous reel is paused');
});

test('a swipe that snaps back keeps the same reel playing without restarting it', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  const v0 = ctx.$('v0');
  v0.currentTime = 9;
  moveTo(ctx, { v0: -250, v1: 518, v2: 1286 });
  await wait(30);
  moveTo(ctx, { v0: 0, v1: 768, v2: 1536 });
  await wait(250);
  assert.deepEqual(ctx.playing(), ['v0']);
  assert.equal(v0.currentTime, 9, 'no unexpected position reset');
});

test('the full-screen height follows the measured visual viewport, including resizes', async t => {
  const ctx = open('https://m.facebook.com/reel/123/', shortSnapBody());
  t.after(() => close(ctx));
  await wait(60);
  const fit = () => ctx.w.document.querySelector('[data-quietfeed-reel-fit-style]').textContent;
  assert.match(fit(), /height: 768px !important/, 'layout viewport without visualViewport');
  ctx.w.visualViewport = { height: 720, width: 400 };
  ctx.w.dispatchEvent(new ctx.w.Event('resize'));
  await wait(60);
  assert.match(fit(), /\[data-quietfeed-reel-fit-reel\] \{ height: 720px !important/);
  ctx.w.visualViewport = { height: 820, width: 400 };
  ctx.w.dispatchEvent(new ctx.w.Event('resize'));
  await wait(60);
  assert.match(fit(), /height: 820px !important/);
  assert.doesNotMatch(fit(), /720px/);
});

test('Facebook\'s own Reels title bar is hidden even when its viewer already fills the screen', async t => {
  const body = `<div id="frame"><div id="bar">Reels</div><div id="list" style="height: 768px; scroll-snap-type: y mandatory">
    <div id="item0" style="height: 768px"><video id="v0" data-top="0"></video></div>
    <div id="item1" style="height: 768px"><video id="v1" data-top="768"></video></div></div></div>`;
  const ctx = open('https://m.facebook.com/reels/', body);
  t.after(() => close(ctx));
  await wait(60);
  assert.equal(ctx.$('bar').hasAttribute('data-quietfeed-reel-fit-top'), true);
  assert.equal(ctx.$('list').hasAttribute('data-quietfeed-reel-fit-top'), false);
  assert.equal(ctx.$('frame').hasAttribute('data-quietfeed-reel-fit'), false, 'no resizing needed');
  assert.match(ctx.w.document.querySelector('[data-quietfeed-reel-fit-style]').textContent, /visibility: hidden/);
  ctx.w.history.pushState({}, '', '/');
  await wait(30);
  assert.equal(ctx.$('bar').hasAttribute('data-quietfeed-reel-fit-top'), false, 'restored on leaving Reels');
});

for (const sheet of ['comments', 'share']) {
  test(sheet + ' sheet holds the reel: no background paging, no switch, same position after closing', async t => {
    const ctx = open();
    t.after(() => close(ctx));
    await wait(60);
    const v0 = ctx.$('v0');
    v0.currentTime = 12;
    ctx.w.document.body.insertAdjacentHTML('beforeend', `<div role="dialog" aria-label="${sheet}" id="sheet"></div>`);
    await wait(60);
    assert.equal(ctx.$('list').hasAttribute(LOCK), true, 'the list stops scrolling under the sheet');
    // Facebook loads the next reel underneath; it must not take over.
    moveTo(ctx, { v0: -768, v1: 0, v2: 768 });
    await wait(250);
    assert.deepEqual(ctx.playing(), ['v0']);
    moveTo(ctx, { v0: 0, v1: 768, v2: 1536 });
    v0.currentTime = 0;
    ctx.$('sheet').remove();
    await wait(60);
    assert.equal(ctx.$('list').hasAttribute(LOCK), false);
    assert.equal(v0.currentTime, 12, 'position restored');
    assert.deepEqual(ctx.playing(), ['v0']);
  });
}

test('a reel paused by the person stays paused after a sheet closes', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  ctx.$('v0').pause();
  await wait(40);
  ctx.w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog" id="sheet"></div>');
  await wait(60);
  ctx.$('sheet').remove();
  await wait(60);
  assert.deepEqual(ctx.playing(), []);
});

test('Facebook replacing video elements still leaves exactly one playing reel', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  ctx.$('item1').querySelector('video').outerHTML = '<video id="v1" data-top="768"></video>';
  await wait(60);
  swipeTo(ctx, 1);
  await wait(250);
  assert.deepEqual(ctx.playing(), ['v1']);
  assert.equal(ctx.$('v1').isConnected, true);
});

test('engagement controls stay attached to their own reel and get readable 44 pt targets', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  const css = pagerCss(ctx);
  assert.match(css, /\[aria-label\^="like" i\]/);
  assert.match(css, /\[aria-label\^="comment" i\]/);
  assert.match(css, /\[aria-label\^="share" i\]/);
  assert.match(css, /drop-shadow/);
  assert.match(css, /min-width: 44px; min-height: 44px/);
  // Styling only: nothing is moved out of the reel item.
  assert.equal(ctx.$('like1').parentElement, ctx.$('item1'));
  assert.equal(ctx.$('comment0').parentElement, ctx.$('item0'));
});

test('double tap likes the reel on screen, never the previous one', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  swipeTo(ctx, 1);
  await wait(250);
  let first = 0, second = 0;
  ctx.$('like0').onclick = () => first++;
  ctx.$('like1').onclick = () => second++;
  tap(ctx, ctx.$('v1'));
  tap(ctx, ctx.$('v1'));
  assert.equal(first, 0);
  assert.equal(second, 1);
});

test('background and foreground: resumes only a reel that was playing', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  const hidden = (value) => {
    Object.defineProperty(ctx.w.document, 'hidden', { configurable: true, value });
    ctx.w.document.dispatchEvent(new ctx.w.Event('visibilitychange'));
  };
  hidden(true);
  ctx.$('v0').pause();
  hidden(false);
  await wait(60);
  assert.deepEqual(ctx.playing(), ['v0']);
  ctx.$('v0').pause();
  await wait(40);
  hidden(true);
  hidden(false);
  await wait(60);
  assert.deepEqual(ctx.playing(), [], 'a manual pause survives the round trip');
});

test('leaving Reels pauses the reel, removes the pager and disconnects observers', async t => {
  const observers = [];
  const ctx = open(undefined, reelBody(), (w) => {
    w.IntersectionObserver = class {
      constructor(callback, options) { this.callback = callback; this.options = options; this.targets = new Set(); this.connected = true; observers.push(this); }
      observe(target) { this.targets.add(target); }
      disconnect() { this.connected = false; this.targets.clear(); }
    };
  });
  t.after(() => close(ctx));
  await wait(60);
  assert.equal(observers.length, 1);
  assert.equal(observers[0].targets.size, 3, 'each reel video is observed once');
  assert.deepEqual([...observers[0].options.threshold], [0, 0.2, 0.5, 0.6, 1]);
  // Visibility changes reported by the observer drive the same settled choice.
  ctx.$('v0').setAttribute('data-top', '-768');
  ctx.$('v1').setAttribute('data-top', '0');
  observers[0].callback([]);
  await wait(60);
  assert.deepEqual(ctx.playing(), ['v1']);
  ctx.w.history.pushState({}, '', '/');
  await wait(30);
  assert.deepEqual(ctx.playing(), [], 'no audio follows the person off Reels');
  assert.equal(observers[0].connected, false);
  assert.equal(ctx.w.document.querySelectorAll(`[${PAGER}],[${LOCK}]`).length, 0);
  assert.equal(ctx.w.document.querySelector('[data-quietfeed-reel-pager-style]'), null);
});

test('system fullscreen freezes paging decisions and returns to the same reel', async t => {
  const ctx = open();
  t.after(() => close(ctx));
  await wait(60);
  const v0 = ctx.$('v0');
  v0.currentTime = 20;
  v0.dispatchEvent(new ctx.w.Event('webkitbeginfullscreen'));
  swipeTo(ctx, 1);
  await wait(250);
  assert.deepEqual(ctx.playing(), ['v0'], 'nothing switches under the native player');
  swipeTo(ctx, 0);
  v0.dispatchEvent(new ctx.w.Event('webkitendfullscreen'));
  await wait(250);
  assert.deepEqual(ctx.playing(), ['v0']);
  assert.equal(v0.currentTime, 20);
});

for (const transition of ['return Home', 'recycled source', 'comments open']) {
  test('a delayed unmuted play rejection cannot restart a stale reel: '+transition, async t => {
    let reject, attempts=0;
    const ctx=open('https://m.facebook.com/reel/123/',reelBody(),w=>{
      const v=w.document.getElementById('v0');
      v._muted=false;
      v.play=function () {
        attempts++;
        if (attempts===1) return new Promise((_,fail)=>{reject=fail;});
        this._paused=false;
        return Promise.resolve();
      };
    });
    t.after(()=>close(ctx));
    await wait(60);
    assert.equal(attempts,1);
    const video=ctx.$('v0');
    if (transition==='return Home') {
      ctx.w.history.pushState({},'','/');
      await wait(40);
    }
    if (transition==='recycled source') Object.defineProperty(video,'currentSrc',{value:'replacement'});
    if (transition==='comments open') ctx.w.document.body.insertAdjacentHTML('beforeend','<div role="dialog"></div>');
    reject(new Error('Autoplay rejected'));
    await wait(20);
    assert.equal(attempts,1);
    assert.equal(video.muted,false);
    assert.equal(video.paused,true);
    if (transition==='return Home') assert.equal(ctx.messages.at(-1).active,false);
  });
}

test('a current, visible reel can still fall back to muted playback after rejection', async t=>{
  let reject, attempts=0;
  const ctx=open('https://m.facebook.com/reel/123/',reelBody(),w=>{
    const v=w.document.getElementById('v0');
    v._muted=false;
    v.play=function () {
      attempts++;
      if (attempts===1) return new Promise((_,fail)=>{reject=fail;});
      this._paused=false;
      return Promise.resolve();
    };
  });
  t.after(()=>close(ctx));
  await wait(60);
  reject(new Error('Autoplay rejected'));
  await wait(30);
  assert.equal(attempts,2);
  assert.equal(ctx.$('v0').muted,true);
  assert.equal(ctx.$('v0').paused,false);
});

for (const transition of ['return Home','new reel route','new source','swipe away']) {
  test('Retry never restores a prior reel position after '+transition, async t=>{
    const ctx=open();
    t.after(()=>close(ctx));
    await wait(60);
    const video=ctx.$('v0');
    video.currentTime=18;
    assert.equal(ctx.w.__quietfeedFacebookReels.command('retry'),true);
    if (transition==='return Home') ctx.w.history.pushState({},'','/');
    if (transition==='new reel route') ctx.w.history.pushState({},'','/reel/456/');
    if (transition==='new source') Object.defineProperty(video,'currentSrc',{value:'replacement'});
    if (transition==='swipe away') swipeTo(ctx,1);
    await wait(60);
    video.currentTime=0;
    video.dispatchEvent(new ctx.w.Event('loadedmetadata'));
    assert.equal(video.currentTime,0);
  });
}

test('a Home video starting before Reels teardown is not paused by the old coordinator', async t=>{
  const ctx=open();
  t.after(()=>close(ctx));
  await wait(60);
  ctx.w.history.pushState({},'','/');
  ctx.$('v1').play();
  assert.equal(ctx.$('v1').paused,false);
  await wait(60);
  assert.equal(ctx.$('v1').paused,false);
  assert.equal(ctx.messages.at(-1).active,false);
});
