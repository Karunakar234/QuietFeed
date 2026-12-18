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

function open(url = 'https://m.facebook.com/reel/123/', body = reelBody()) {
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
