const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');

// Each simulated presentation owns a visibility timer. Tear it down even on assertion failure.
const openWindows = new Set();
test.afterEach(() => {
  for (const window of openWindows) window.close();
  openWindows.clear();
});

// jsdom has no WebKit video fullscreen, so give the prototype WebKit's methods first;
// they must stay untouched unless the iPhone flag is set.
function page({ iPhone, url = 'about:blank' }) {
  const dom = new JSDOM(`<!doctype html><body>
    <div id="player-container-id"><div id="player" class="player-size">
      <div id="movie_player" class="html5-video-player" style="height:200px"><div class="html5-video-container">
      <video></video></div></div></div><div class="ytm-progress-bar"></div>
      <button class="icon-button fullscreen-icon"><span>icon</span></button></div><p>feed</p></body>`,
    { url, runScripts: 'outside-only', pretendToBeVisual: true });
  const { window } = dom;
  openWindows.add(window);
  const nativeCalls = [];
  window.HTMLVideoElement.prototype.webkitEnterFullscreen = function () { nativeCalls.push('enter'); };
  window.HTMLVideoElement.prototype.webkitExitFullscreen = function () { nativeCalls.push('exit'); };
  const messages = [];
  window.webkit = { messageHandlers: { stillfeed: { postMessage: m => messages.push(m) } } };
  if (iPhone) window.__qfInWindowVideo = true;
  window.eval(bundledScript('InWindowFullscreen'));
  const doc = window.document;
  return { window, doc, video: doc.querySelector('video'), player: doc.getElementById('player-container-id'), movie: doc.getElementById('movie_player'),
    nativeCalls, messages };
}

async function watch(t) {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const w = p.window, v = p.video;
  let now = 0, id = 0;
  const timers = new Map();
  w.performance.now = () => now;
  w.setTimeout = (fn, ms) => { timers.set(++id, {fn, due:now + ms}); return id; };
  w.clearTimeout = key => timers.delete(key);
  p.tick = ms => {
    now += ms;
    for (const [key, timer] of timers) if (timer.due <= now) { timers.delete(key); timer.fn(); }
  };
  Object.defineProperties(v, {
    currentSrc:{value:'blob:one', writable:true}, duration:{value:120, writable:true},
    seekable:{value:{length:1, start:()=>5, end:()=>115}, writable:true}
  });
  v.currentTime = 50;
  v.getBoundingClientRect = () => ({left:0,top:0,width:800,height:400});
  p.pointer = (name, x, target = v, attrs = {}) => {
    const e = new w.Event(name, {bubbles:true, cancelable:true});
    Object.assign(e, {pointerType:'touch', pointerId:1, isPrimary:true, clientX:x, clientY:200}, attrs);
    assert.equal(target.dispatchEvent(e), true);
  };
  p.tap = (x, target, attrs) => {
    p.pointer('pointerdown', x, target, attrs);
    p.tick(35);
    p.pointer('pointerup', x, target, attrs);
    p.tick(60);
  };
  await v.webkitEnterFullscreen();
  return p;
}

test('iPhone YouTube seeks once after two unclaimed taps and removes feedback', async t => {
  const p = await watch(t);
  let taps = 0;
  p.video.addEventListener('pointerup', () => taps++);
  p.tap(650); p.tap(660);
  assert.equal(p.video.currentTime, 50);
  p.tick(350);
  assert.equal(taps, 2);
  assert.equal(p.video.currentTime, 60);
  assert.match(p.player.textContent, /\+10 s · 1:00/);
  p.tick(600);
  assert.doesNotMatch(p.player.textContent, /\+10 s/);
  assert.equal(p.video.paused, true);
  p.tap(150); p.tap(150); p.tick(350);
  assert.equal(p.video.currentTime, 50);
});

test('seeks stay inside the current seekable range', async t => {
  const p = await watch(t);
  p.video.currentTime = 8;
  p.tap(150); p.tap(150); p.tick(350);
  assert.equal(p.video.currentTime, 5);
  p.video.currentTime = 112;
  p.tap(650); p.tap(650); p.tick(350);
  assert.equal(p.video.currentTime, 115);
  assert.match(p.player.textContent, /\+3 s · 1:55/);
});

for (const reason of ['provider seek','seeking event','rotation','exit','source','navigation','ad','live','competing video','PiP','cancel','no range']) {
  test('double tap yields to ' + reason, async t => {
    const p = await watch(t);
    p.tap(650); p.tap(650);
    if (reason === 'provider seek') p.video.currentTime = 60;
    if (reason === 'seeking event') p.video.dispatchEvent(new p.window.Event('seeking'));
    if (reason === 'rotation') p.window.dispatchEvent(new p.window.Event('orientationchange'));
    if (reason === 'exit') await p.doc.exitFullscreen();
    if (reason === 'source') p.video.currentSrc = 'blob:two';
    if (reason === 'navigation') p.window.history.pushState({}, '', '/watch?v=new');
    if (reason === 'ad') p.movie.classList.add('ad-showing');
    if (reason === 'live') p.video.duration = Infinity;
    if (reason === 'competing video') p.player.appendChild(p.doc.createElement('video'));
    if (reason === 'PiP') p.video.dispatchEvent(new p.window.Event('enterpictureinpicture'));
    if (reason === 'cancel') p.pointer('pointercancel',650);
    if (reason === 'no range') p.video.seekable = {length:0};
    p.tick(400);
    assert.equal(p.video.currentTime, reason === 'provider seek' ? 60 : 50);
    assert.doesNotMatch(p.player.textContent, /\+10 s/);
  });
}

test('dragging, center taps, menu controls, multi-touch and separated taps do not seek', async t => {
  const p = await watch(t);
  for (const target of [p.doc.querySelector('.ytm-progress-bar'), p.doc.querySelector('button')]) {
    p.tap(650,target); p.tap(650,target); p.tick(400);
  }
  p.tap(400); p.tap(400); p.tick(400);
  p.tap(650); p.tick(400); p.tap(650); p.tick(400);
  p.tap(650); p.tap(650,p.video,{isPrimary:false}); p.tick(400);
  p.tap(650); p.pointer('pointerdown',650); p.pointer('pointermove',550); p.pointer('pointerup',650); p.tick(400);
  assert.equal(p.video.currentTime,50);
});

test('fullscreen respects original page styles and follows the dynamic viewport', async t => {
  const p = page({iPhone:true});
  p.doc.body.style.cssText = 'background: red; overflow: auto';
  p.doc.documentElement.style.background = 'blue';
  await p.video.webkitEnterFullscreen();
  assert.match(p.doc.getElementById('quietfeed-fullscreen-style').textContent, /height: 100dvh !important/);
  await p.doc.exitFullscreen();
  assert.equal(p.doc.body.style.overflow,'auto');
  assert.equal(p.doc.body.style.background,'red');
  assert.equal(p.doc.documentElement.style.background,'blue');
});

test('iPhone: video.webkitEnterFullscreen stays in the page on the provider player, never AVKit', async () => {
  const p = page({ iPhone: true });
  let changes = 0;
  p.doc.addEventListener('fullscreenchange', () => changes++);
  await p.video.webkitEnterFullscreen();
  assert.deepEqual(p.nativeCalls, []);
  assert.equal(p.doc.fullscreenElement, p.video);
  assert.ok(p.player.classList.contains('quietfeed-in-window-fullscreen'));
  assert.equal(p.player.style.position, 'fixed');
  assert.equal(p.video.webkitDisplayingFullscreen, true);
  assert.equal(changes, 1);
  await p.video.webkitExitFullscreen();
  assert.deepEqual(p.nativeCalls, []);
  assert.equal(p.doc.fullscreenElement, null);
  assert.equal(p.player.getAttribute('style'), null);
  assert.equal(p.movie.getAttribute('style'), 'height:200px');
  assert.ok(!p.player.classList.contains('quietfeed-in-window-fullscreen'));
  assert.equal(p.doc.querySelectorAll('.quietfeed-in-window-fill').length, 0);
  assert.equal(p.doc.body.style.overflow, '');
  assert.equal(changes, 2);
});

test('iPhone: the HTML Fullscreen API toggles the same in-page player', async () => {
  const p = page({ iPhone: true });
  assert.equal(p.doc.fullscreenEnabled, true);
  await p.player.requestFullscreen();
  assert.equal(p.doc.fullscreenElement, p.player);
  assert.equal(p.video.webkitDisplayingFullscreen, true);
  await p.doc.exitFullscreen();
  assert.equal(p.doc.fullscreenElement, null);
  assert.equal(p.video.webkitDisplayingFullscreen, false);
});

test('iPhone: exiting a video that is not the in-window one changes nothing', async () => {
  const p = page({ iPhone: true });
  const other = p.doc.createElement('video');
  p.doc.querySelector('p').appendChild(other);
  await p.video.webkitEnterFullscreen();
  await other.webkitExitFullscreen();
  assert.equal(p.doc.fullscreenElement, p.video);
});

test('Mac (no flag): WebKit video fullscreen is left alone', async () => {
  const p = page({ iPhone: false });
  p.video.webkitEnterFullscreen();
  assert.deepEqual(p.nativeCalls, ['enter']);
  assert.equal(p.doc.fullscreenElement, null);
});

test('iPhone: requestFullscreen on the bare video presents its player (device: YouTube kept 638x359)', async () => {
  const p = page({ iPhone: true });
  await p.video.requestFullscreen();
  assert.equal(p.doc.fullscreenElement, p.video);
  assert.ok(p.player.classList.contains('quietfeed-in-window-fullscreen'));
  assert.equal(p.player.style.width, '100vw');
  await p.doc.exitFullscreen();
  assert.equal(p.player.getAttribute('style'), null);
});

test('Mac (no flag): requestFullscreen on a video keeps that video', async () => {
  const p = page({ iPhone: false });
  await p.video.requestFullscreen();
  assert.equal(p.doc.fullscreenElement, p.video);
});

test('iPhone: presents the ancestor that holds the seek bar and stretches the wrappers in between', async () => {
  const p = page({ iPhone: true });
  let resized = 0;
  p.window.addEventListener('resize', () => resized++);
  await p.video.webkitEnterFullscreen();
  assert.ok(p.player.classList.contains('quietfeed-in-window-fullscreen'));
  const fill = [...p.doc.querySelectorAll('.quietfeed-in-window-fill')].map(n => n.id || n.className.split(' ')[0]);
  assert.deepEqual(fill, ['player', 'movie_player', 'html5-video-container']);
  assert.equal(resized, 1);
  assert.ok(p.player.classList.contains('quietfeed-in-window-column'));
  const css = p.doc.getElementById('quietfeed-fullscreen-style').textContent;
  assert.match(css, /\.quietfeed-in-window-fill \{[^}]*padding: 0 !important/);
  assert.match(css, /\.quietfeed-in-window-column \.fullscreen-action-menu \{\s*display: none !important/);
  assert.doesNotMatch(css, /\.quietfeed-in-window-column video \{[^}]*translate:/);
  assert.match(css, /\.quietfeed-in-window-column \.ytPlayerProgressBarHost \{\s*z-index/);
  // Both orientations show the whole picture in its own shape; Fill is only a panel choice.
  assert.match(css, /\.quietfeed-in-window-column video \{ object-fit: contain !important; \}/);
  assert.doesNotMatch(css, /@media \(orientation: landscape\)/);
  // The picture fills the screen; only the controls keep the bottom inset.
  assert.match(css, /\.quietfeed-in-window-column video \{[^}]*position: fixed !important[^}]*height: 100vh !important/);
  assert.match(css, /html\.quietfeed-fullscreen \.quietfeed-in-window-column :is\([^)]*\.ytProgressBarLineProgressBarPlayed[^)]*\.ytProgressBarPlayheadProgressBarPlayheadDot\s*\)\s*\{\s*background: #ff0033 !important/);
  await p.video.webkitExitFullscreen();
  assert.ok(!p.player.classList.contains('quietfeed-in-window-column'));
  assert.equal(p.doc.querySelectorAll('.quietfeed-in-window-fill').length, 0);
  assert.equal(resized, 2);
});

test('absolute and flex controls share the fullscreen inset across rotation and exit', async () => {
  const p = page({ iPhone: true });
  const track = p.player.querySelector('.ytm-progress-bar');
  track.style.cssText = 'position:absolute;bottom:0';
  const original = track.style.cssText;
  await p.video.webkitEnterFullscreen();
  const rules = [...p.doc.getElementById('quietfeed-fullscreen-style').sheet.cssRules];
  const column = '.quietfeed-in-window-column';
  const base = rules.find(rule => rule.selectorText === column).style;
  const portrait = rules.find(rule => rule.media?.mediaText === '(orientation: portrait)')
    .cssRules[0];
  assert.equal(portrait.selectorText, column);
  assert.equal(base.getPropertyValue('box-sizing'), 'border-box');
  assert.equal(base.getPropertyValue('padding-block'), '0');
  assert.equal(base.getPropertyValue('border-top'), '0 solid transparent');
  assert.equal(base.getPropertyValue('border-bottom'), '48px solid transparent');
  assert.equal(base.getPropertyValue('border-bottom-width'), 'calc(36px + max(env(safe-area-inset-bottom, 0px), 12px))');
  assert.equal(portrait.style.getPropertyValue('border-top-width'), 'max(env(safe-area-inset-top, 0px), 50px)');
  assert.equal(portrait.style.getPropertyValue('border-bottom-width'), 'calc(40px + max(env(safe-area-inset-bottom, 0px), 24px))');
  assert.ok(p.player.matches(column));
  await p.video.webkitExitFullscreen();
  assert.ok(!p.player.matches(column));
  assert.equal(track.style.cssText, original);
});

test('Mac (no flag): requestFullscreen on the player stretches nothing', async () => {
  const p = page({ iPhone: false });
  await p.movie.requestFullscreen();
  assert.equal(p.doc.fullscreenElement, p.movie);
  assert.equal(p.doc.querySelectorAll('.quietfeed-in-window-fill,.quietfeed-in-window-column').length, 0);
});

test('iPhone: a toggle that compares fullscreenElement with its video can exit', async () => {
  const p = page({ iPhone: true });
  // How a provider's fullscreen button decides: exit if its video is the fullscreen element.
  const toggle = () => p.doc.fullscreenElement === p.video ? p.doc.exitFullscreen() : p.video.requestFullscreen();
  await toggle();
  assert.ok(p.player.classList.contains('quietfeed-in-window-fullscreen'));
  await toggle();
  assert.equal(p.doc.fullscreenElement, null);
  assert.ok(!p.player.classList.contains('quietfeed-in-window-fullscreen'));
  await toggle();
  assert.equal(p.doc.fullscreenElement, p.video);
});

test('iPhone: YouTube\'s own fullscreen button exits, and its handler never sees that tap', async () => {
  const p = page({ iPhone: true });
  const button = p.doc.querySelector('button.fullscreen-icon');
  let pageHandler = 0;
  button.addEventListener('click', () => pageHandler++);
  await p.video.requestFullscreen();
  button.querySelector('span').dispatchEvent(new p.window.MouseEvent('click', { bubbles: true, cancelable: true }));
  assert.equal(p.doc.fullscreenElement, null);
  assert.ok(!p.player.classList.contains('quietfeed-in-window-fullscreen'));
  assert.equal(pageHandler, 0);
  // Inline, the same button belongs to the page again.
  button.click();
  assert.equal(pageHandler, 1);
});

test('iPhone: reports when YouTube\'s controls fade out and back, only while presented', async () => {
  const p = page({ iPhone: true });
  // jsdom lays nothing out; treat every element as rendered.
  p.window.Element.prototype.getClientRects = () => [{}];
  const reports = () => p.messages.filter(m => m.type === 'fullscreenControls').map(m => m.visible);
  const wait = () => new Promise(resolve => setTimeout(resolve, 260));
  await p.video.webkitEnterFullscreen();
  await wait();
  assert.deepEqual(reports(), [true]);
  p.doc.querySelector('.fullscreen-icon').parentElement.style.opacity = '0';
  await wait();
  assert.deepEqual(reports(), [true, false]);
  p.doc.querySelector('.fullscreen-icon').parentElement.style.opacity = '1';
  await wait();
  assert.deepEqual(reports(), [true, false, true]);
  await p.video.webkitExitFullscreen();
  p.doc.querySelector('.fullscreen-icon').parentElement.style.opacity = '0';
  await wait();
  assert.deepEqual(reports(), [true, false, true]);
});

test('iPhone: a fullscreen row hidden for good (portrait) still follows the other controls', async () => {
  const p = page({ iPhone: true });
  p.window.Element.prototype.getClientRects = () => [{}];
  const play = p.doc.createElement('button');
  play.className = 'player-control-play-pause-icon';
  p.player.appendChild(play);
  p.doc.querySelector('.fullscreen-icon').style.display = 'none';
  const reports = () => p.messages.filter(m => m.type === 'fullscreenControls').map(m => m.visible);
  const wait = () => new Promise(resolve => setTimeout(resolve, 260));
  await p.video.webkitEnterFullscreen();
  await wait();
  assert.deepEqual(reports(), [true]);
  play.style.opacity = '0';
  await wait();
  assert.deepEqual(reports(), [true, false]);
  await p.video.webkitExitFullscreen();
});

test('app API enters the watch player, reports its size, snaps fill and exits', async t => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const api = p.window.__quietfeedInWindowFullscreen;
  assert.equal(api.enter(), false, 'no loaded video yet');
  Object.defineProperties(p.video, {
    currentSrc:{value:'blob:one'}, videoWidth:{value:1080, configurable:true}, videoHeight:{value:1920, configurable:true}
  });
  p.video.classList.add('html5-main-video');
  assert.equal(api.setFill(true), false, 'fill only while presented');
  assert.equal(api.enter(), true);
  assert.ok(p.player.classList.contains('quietfeed-in-window-fullscreen'));
  const sizes = () => p.messages.filter(m => m.type === 'fullscreenVideoSize');
  assert.deepEqual({...sizes().at(-1)}, {type:'fullscreenVideoSize', width:1080, height:1920});
  // Autoplay to a wide picture reports the new size once.
  Object.defineProperties(p.video, { videoWidth:{value:1920}, videoHeight:{value:1080} });
  p.video.dispatchEvent(new p.window.Event('resize'));
  p.video.dispatchEvent(new p.window.Event('resize'));
  assert.equal(sizes().filter(m => m.width === 1920).length, 1);
  assert.equal(api.setFill(true), true);
  assert.ok(p.doc.documentElement.classList.contains('quietfeed-fill'));
  assert.equal(api.setFill('yes'), false);
  assert.equal(api.state().width, 1920);
  assert.equal(api.exit(), true);
  assert.ok(!p.doc.documentElement.classList.contains('quietfeed-fill'));
  assert.ok(!p.player.classList.contains('quietfeed-in-window-fullscreen'));
  assert.equal(api.exit(), false);
  p.window.eval('window.__quietfeedInWindowFullscreen = null');
  assert.equal(p.window.__quietfeedInWindowFullscreen, api, 'the page cannot replace the API');
});

test('app API is absent outside iPhone and refuses non-watch pages', t => {
  const mac = page({iPhone:false, url:'https://m.youtube.com/watch?v=xyz'});
  assert.equal(mac.window.__quietfeedInWindowFullscreen, undefined);
  const feed = page({iPhone:true, url:'https://m.youtube.com/'});
  Object.defineProperty(feed.video, 'currentSrc', {value:'blob:one'});
  assert.equal(feed.window.__quietfeedInWindowFullscreen.enter(), false);
});

test('info reports page-shown labels and the bands of visible provider controls only', async t => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const api = p.window.__quietfeedInWindowFullscreen;
  assert.equal(api.info(), null, 'nothing before presentation');
  p.doc.title = 'A Talk - YouTube';
  await p.video.webkitEnterFullscreen();
  Object.defineProperty(p.window, 'innerHeight', {value: 400});
  const button = p.doc.querySelector('button.fullscreen-icon');
  const bar = p.doc.querySelector('.ytm-progress-bar');
  button.getBoundingClientRect = () => ({top:10, bottom:54, width:44, height:44});
  bar.getBoundingClientRect = () => ({top:340, bottom:350, width:300, height:10});
  button.getClientRects = bar.getClientRects = () => [{}];
  const info = api.info();
  assert.equal(info.title, 'A Talk');
  assert.equal(info.channel, null);
  assert.equal(info.chapter, null);
  assert.equal(info.topBand, 54);
  assert.equal(info.bottomBand, 340);
  assert.equal(info.page, 'https://m.youtube.com/watch?v=xyz');
  // Hidden controls are not measured, so nothing can be placed.
  button.style.opacity = '0'; bar.style.opacity = '0';
  assert.equal(api.info().topBand, null);
});

test('jumps over a minute report the time left; undo returns without a second report', async t => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const v = p.video;
  Object.defineProperties(v, {
    currentSrc:{value:'blob:one'}, duration:{value:600},
    seekable:{value:{length:1, start:()=>0, end:()=>600}}
  });
  await v.webkitEnterFullscreen();
  const fire = name => v.dispatchEvent(new p.window.Event(name));
  const jumps = () => p.messages.filter(m => m.type === 'fullscreenSeekJump').map(m => ({...m}));
  v.currentTime = 30; fire('timeupdate');
  v.currentTime = 70; fire('seeked');
  assert.equal(jumps().length, 0, 'a 40 s move is not a jump');
  v.currentTime = 300; fire('seeked');
  assert.deepEqual(jumps(), [{type:'fullscreenSeekJump', from:70, to:300}]);
  const api = p.window.__quietfeedInWindowFullscreen;
  assert.equal(api.undoSeek(70), true);
  assert.equal(v.currentTime, 70);
  fire('seeked');
  assert.equal(jumps().length, 1, 'undo is not reported as a new jump');
  assert.equal(api.undoSeek(9999), false);
  assert.equal(api.undoSeek(Number.NaN), false);
});

test('rapid taps coalesce and the configured fallback can be disabled', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  assert.equal(api.configure({skip:5}), true);
  p.tap(650); p.tap(650); p.tap(650); p.tap(650);
  assert.equal(p.video.currentTime, 50);
  p.tick(350);
  assert.equal(p.video.currentTime, 65);
  api.configure({skip:0});
  p.tap(150); p.tap(150); p.tick(350);
  assert.equal(p.video.currentTime, 65);
  assert.equal(api.configure({skip:999}), false);
});

for (const end of ['pointerup','pointercancel','blur','fullscreenchange','pause']) {
  test('opt-in hold restores playback rate on ' + end, async t => {
    const p = await watch(t), v = p.video;
    Object.defineProperty(v, 'paused', {value:false});
    v.playbackRate = 1.25;
    p.window.__quietfeedInWindowFullscreen.configure({skip:10, hold:true});
    p.pointer('pointerdown', 400);
    p.tick(550);
    assert.equal(v.playbackRate, 2);
    if (end === 'blur') p.window.dispatchEvent(new p.window.Event(end));
    else p.pointer(end, 400);
    assert.equal(v.playbackRate, 1.25);
    assert.equal(v.currentTime, 50);
  });
}

test('hold respects movement, provider speed changes and replacement sources', async t => {
  const p = await watch(t), v = p.video;
  Object.defineProperty(v, 'paused', {value:false});
  p.window.__quietfeedInWindowFullscreen.configure({skip:15, hold:true});
  p.pointer('pointerdown', 650); p.pointer('pointermove', 550); p.tick(600);
  assert.equal(v.playbackRate, 1);
  p.pointer('pointerdown', 650); p.tick(600);
  v.playbackRate = 1.5;
  p.pointer('pointerup', 650);
  assert.equal(v.playbackRate, 1.5);
  p.pointer('pointerdown', 650); p.tick(600);
  v.currentSrc = 'blob:replacement';
  p.pointer('pointercancel', 650);
  assert.equal(v.playbackRate, 2);
});

test('precision seeks validate source, range, page and presentation without changing pause', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  const {timeline, page} = api.info();
  const request = {page, id:timeline.id, time:83};
  assert.equal(api.precisionSeek({...request, time:116}), false);
  assert.equal(api.precisionSeek({...request, page:'wrong'}), false);
  assert.equal(api.precisionSeek(request), true);
  assert.equal(p.video.currentTime, 83);
  assert.equal(p.video.paused, true);
  api.exit();
  assert.equal(api.precisionSeek(request), false);
  await p.video.webkitEnterFullscreen();
  assert.equal(api.precisionSeek(request), false);
  request.id = api.info().timeline.id;
  p.video.currentSrc = 'blob:replacement';
  assert.equal(api.precisionSeek(request), false);
  p.movie.classList.add('ad-showing');
  assert.equal(api.info().timeline, null);
});

test('live edge follows the latest window and refuses gaps and expired targets', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  p.video.duration = Infinity;
  let end = 100;
  p.video.seekable = {length:2, start:i=>i ? 40 : 0, end:i=>i ? end : 30};
  const {timeline, page} = api.info();
  assert.equal(timeline.edge, true);
  end = 120;
  assert.equal(api.precisionSeek({id:timeline.id, page, time:35}), false);
  assert.equal(api.precisionSeek({id:timeline.id, page, edge:true}), true);
  assert.equal(p.video.currentTime, 119.75);
  p.video.currentTime = 5;
  assert.equal(api.info().timeline.edge, false);
  assert.equal(api.precisionSeek({id:timeline.id, page, edge:true}), false);
});

test('50 presentation cycles invalidate old targets and keep the original player', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  for (let i=0; i<50; i++) {
    const {timeline, page} = api.info();
    api.exit();
    await p.video.webkitEnterFullscreen();
    assert.equal(api.precisionSeek({id:timeline.id, page, time:18}), false);
    assert.equal(p.doc.querySelectorAll('video').length, 1);
    assert.equal(p.doc.querySelector('video'), p.video);
  }
});

test('panel uses exposed chapters, caption and audio tracks with stable identity', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  const en = {kind:'captions', label:'English',mode:'showing'};
  const te = {kind:'subtitles', language:'te',mode:'disabled'};
  const metadata = {kind:'metadata', label:'Internal',mode:'hidden'};
  const chapter = {kind:'chapters',cues:[{startTime:0,text:'expired'},{startTime:15,text:'Intro'}]};
  const audio = [{language:'en', enabled:true},{language:'te',enabled:false}];
  Object.defineProperties(p.video,{textTracks:{value:[en,te,metadata,chapter]},audioTracks:{value:audio}});
  const {extras, timeline, page} = api.info(true);
  assert.equal(extras.chapters.length,1);
  assert.equal(extras.chapters[0].title,'Intro');
  assert.equal(extras.captions.length,2);
  const request = {id:timeline.id, page, kind:'captions',track:extras.captions[1].id};
  assert.equal(api.selectTrack(request),true);
  assert.equal(te.mode,'showing');
  assert.equal(en.mode,'disabled');
  assert.equal(api.selectTrack({...request,track:0}),true);
  assert.equal(te.mode,'disabled');
  assert.equal(metadata.mode,'hidden');
  assert.equal(api.selectTrack({...request,kind:'audio',track:extras.audio[1].id}),true);
  assert.equal(audio[1].enabled,true);
  p.video.textTracks.splice(1,1);
  assert.equal(api.selectTrack(request),false);
  p.video.currentSrc = 'blob:replacement';
  assert.equal(api.selectTrack({...request,track:extras.captions[0].id}),false);
});

test('no custom track choices on protected or ambiguous video', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  Object.defineProperty(p.video,'mediaKeys',{value:{}});
  assert.equal(api.info(true).extras,null);
  p.player.append(p.doc.createElement('video'));
  assert.equal(api.info(true),null);
});

test('optional horizontal seek previews locally, commits once and cancels on a competing seek', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  api.configure({skip:10,swipe:true});
  p.pointer('pointerdown',400); p.pointer('pointermove',560);
  p.pointer('pointermove',640,p.video,{clientY:100});
  assert.equal(p.video.currentTime,50);
  p.pointer('pointerup',640);
  p.tick(180);
  assert.equal(p.video.currentTime,74.75);
  p.pointer('pointerdown',400); p.pointer('pointermove',560);
  p.pointer('pointerup',560); p.pointer('seeking',560); p.tick(180);
  assert.equal(p.video.currentTime,74.75);
  p.pointer('pointerdown',400); p.pointer('pointermove',560);
  p.pointer('pointercancel',560); p.tick(180);
  assert.equal(p.video.currentTime,74.75);
});

test('center tap fallback only runs when enabled and playback is unchanged', async t => {
  const p = await watch(t);
  let plays = 0;
  p.video.play = () => { plays++; return Promise.resolve(); };
  p.tap(400); p.tap(400); p.tick(400);
  assert.equal(plays,0);
  p.window.__quietfeedInWindowFullscreen.configure({skip:10,center:true});
  p.tap(400); p.tap(400); p.tick(400);
  assert.equal(plays,1);
  p.tap(400); p.tap(400);
  Object.defineProperty(p.video,'paused',{value:false});
  p.tick(400);
  assert.equal(plays,1);
});

for (const cause of ['source','navigation','another seek','expiry','re-entry','PiP','loadstart','wrong time']) {
  test('undo never changes the playhead after ' + cause, async t => {
    const p = await watch(t), v = p.video, api = p.window.__quietfeedInWindowFullscreen;
    const fire = name => v.dispatchEvent(new p.window.Event(name));
    v.currentTime = 10; fire('timeupdate');
    v.currentTime = 100; fire('seeked');
    assert.ok(p.messages.some(m => m.type === 'fullscreenSeekJump'));
    if (cause === 'source') v.currentSrc = 'blob:next';
    if (cause === 'navigation') p.window.history.pushState({}, '', '/watch?v=next');
    if (cause === 'another seek') { v.currentTime = 95; fire('seeked'); }
    if (cause === 'expiry') p.tick(3100);
    if (cause === 're-entry') { api.exit(); await v.webkitEnterFullscreen(); }
    if (cause === 'PiP') fire('enterpictureinpicture');
    if (cause === 'loadstart') fire('loadstart');
    const before = v.currentTime;
    assert.equal(api.undoSeek(cause === 'wrong time' ? 25 : 10), false);
    assert.equal(v.currentTime, before);
  });
}

test('undo is single-use and a new video cannot inherit the prior steady time', async t => {
  const p = await watch(t), v = p.video, api = p.window.__quietfeedInWindowFullscreen;
  const fire = name => v.dispatchEvent(new p.window.Event(name));
  v.currentTime = 10; fire('timeupdate');
  v.currentTime = 100; fire('seeked');
  assert.equal(api.undoSeek(10),true);
  assert.equal(api.undoSeek(10),false);
  fire('seeked');
  p.window.history.pushState({}, '', '/watch?v=next');
  v.currentTime = 99; fire('seeked');
  assert.equal(p.messages.filter(m => m.type === 'fullscreenSeekJump').length,1);
});

test('loss of active pointer capture restores hold speed, unrelated loss does nothing', async t => {
  const p = await watch(t), v = p.video;
  Object.defineProperty(v,'paused',{value:false});
  p.window.__quietfeedInWindowFullscreen.configure({skip:10,hold:true});
  p.pointer('pointerdown',400); p.tick(600);
  p.pointer('lostpointercapture',400,v,{pointerId:2});
  assert.equal(v.playbackRate,2);
  p.pointer('lostpointercapture',400);
  assert.equal(v.playbackRate,1);
});

test('implicit capture release after pointerup preserves the pending double tap', async t => {
  const p = await watch(t);
  p.tap(650); p.pointer('lostpointercapture',650);
  p.tap(650); p.pointer('lostpointercapture',650);
  p.tick(400);
  assert.equal(p.video.currentTime,60);
});

for (const event of ['play','pause','seeking','ended','error']) {
  test('a pending precision request yields to provider ' + event, async t => {
    const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
    const {timeline, page} = api.info(true);
    p.pointer(event,400);
    assert.equal(api.precisionSeek({id:timeline.id, page, time:85}),false);
    assert.equal(p.video.currentTime,50);
    assert.equal(api.precisionSeek({id:api.info(true).timeline.id, page, time:65}),true);
  });
}

test('precision commit consumes the snapshot before asynchronous seeking events', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  const {timeline, page} = api.info(true);
  const request = {id:timeline.id, page, time:73};
  assert.equal(api.precisionSeek(request),true);
  assert.equal(api.precisionSeek({...request,time:40}),false);
  assert.equal(p.video.currentTime,73);
});

for (const event of ['play','pause','ratechange','ended','error']) {
  test('delayed YouTube double tap yields even if provider returns to same state after ' + event, async t => {
    const p = await watch(t);
    p.tap(650); p.tap(650); p.pointer(event,650); p.tick(400);
    assert.equal(p.video.currentTime,50);
  });
}

test('horizontal seek preserves fractional changes below half a second', async t => {
  const p = await watch(t);
  p.window.__quietfeedInWindowFullscreen.configure({skip:10,swipe:true});
  p.pointer('pointerdown',400); p.pointer('pointermove',440);
  p.pointer('pointermove',402); p.pointer('pointerup',402); p.tick(180);
  assert.ok(Math.abs(p.video.currentTime - 50.275) < 0.001);
  assert.match(p.player.textContent,/0\.3 s/);
});

test('a hold survives its own rate event and yields permanently to a provider override', async t => {
  const p = await watch(t), v = p.video;
  Object.defineProperty(v,'paused',{value:false});
  p.window.__quietfeedInWindowFullscreen.configure({skip:10,hold:true});
  p.pointer('pointerdown',400); p.tick(600); p.pointer('ratechange',400);
  assert.equal(v.playbackRate,2);
  v.playbackRate = 1.5; p.pointer('ratechange',400);
  v.playbackRate = 2; p.pointer('ratechange',400);
  p.pointer('pointerup',400);
  assert.equal(v.playbackRate,2);
});

test('same URL reload cannot inherit a seek or caption selection from the old document', async t => {
  const old = await watch(t), current = await watch(t);
  for (const p of [old,current]) {
    Object.defineProperty(p.video,'textTracks',{value:[{kind:'captions',label:'English',mode:'disabled'}]});
  }
  const before = old.window.__quietfeedInWindowFullscreen.info(true);
  const api = current.window.__quietfeedInWindowFullscreen;
  const request = {id:before.timeline.id,page:before.page};
  assert.equal(api.precisionSeek({...request,time:90}),false);
  const fresh = api.info(true);
  assert.ok(Number.isSafeInteger(fresh.timeline.id) && fresh.timeline.id > 0);
  assert.equal(api.selectTrack({...request,kind:'captions',track:before.extras.captions[0].id}),false);
  assert.equal(current.video.textTracks[0].mode,'disabled');
  assert.equal(current.video.currentTime,50);
  assert.equal(api.precisionSeek({...request,id:fresh.timeline.id,time:80}),true);
});

for (const transition of ['pagehide','popstate','missing ranges','temporary ad','competing video','live switch','DVR discontinuity']) {
  test('expired fullscreen panel cannot move playback after ' + transition, async t => {
    const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
    const v = p.video;
    if (transition === 'DVR discontinuity') v.duration = Infinity;
    const {timeline,page} = api.info(true);
    if (transition === 'pagehide' || transition === 'popstate') p.window.dispatchEvent(new p.window.Event(transition));
    if (transition === 'missing ranges') {
      const previous = v.seekable;
      v.seekable = {length:0};
      assert.equal(api.info(true).timeline,null);
      v.seekable = previous;
    }
    if (transition === 'temporary ad') {
      p.movie.classList.add('ad-showing');
      assert.equal(api.info(true).timeline,null);
      p.movie.classList.remove('ad-showing');
    }
    if (transition === 'competing video') {
      const extra = p.doc.createElement('video');
      p.player.append(extra);
      assert.equal(api.info(true),null);
      extra.remove();
    }
    if (transition === 'live switch') v.duration = Infinity;
    if (transition === 'DVR discontinuity') {
      v.seekable = {length:1,start:()=>300,end:()=>450};
      v.currentTime = 350;
    }
    const before = v.currentTime;
    assert.equal(api.precisionSeek({id:timeline.id,page,time:70,edge:timeline.edge}),false);
    assert.equal(v.currentTime,before);
    const next = api.info(true).timeline;
    assert.notEqual(next.id,timeline.id);
    assert.equal(api.precisionSeek({id:next.id,page,time:next.start+1}),true);
  });
}

test('overlapping DVR updates retain the current gesture and follow its moving edge', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  p.video.duration = Infinity;
  const {timeline,page} = api.info(true);
  p.video.seekable = {length:1,start:()=>15,end:()=>130};
  assert.equal(api.info(true).timeline.id,timeline.id);
  assert.equal(api.precisionSeek({id:timeline.id,page,edge:true}),true);
  assert.equal(p.video.currentTime,129.75);
});

test('history traversal clears a delayed seek and restores an active hold', async t => {
  const p = await watch(t);
  p.tap(650); p.tap(650);
  p.window.dispatchEvent(new p.window.Event('popstate'));
  p.tick(400);
  assert.equal(p.video.currentTime,50);
  Object.defineProperty(p.video,'paused',{value:false});
  p.window.__quietfeedInWindowFullscreen.configure({skip:10,hold:true});
  p.pointer('pointerdown',400); p.tick(600);
  assert.equal(p.video.playbackRate,2);
  p.window.dispatchEvent(new p.window.Event('popstate'));
  assert.equal(p.video.playbackRate,1);
});

test('removing the fullscreen player restores page layout and emits one exit', async t => {
  const p = await watch(t);
  p.player.remove();
  await Promise.resolve();
  assert.equal(p.doc.fullscreenElement,null);
  assert.equal(p.doc.documentElement.classList.contains('quietfeed-fullscreen'),false);
  assert.equal(p.player.style.position,'');
  assert.equal(p.player.querySelector('.quietfeed-in-window-fill'),null);
  assert.deepEqual(p.messages.filter(m=>m.type==='videoFullscreen').map(m=>m.active),[true,false]);
});

test('autoplay replaces video and wrappers in place without flashing the feed', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  const old = api.info(true);
  const wrapper = p.doc.createElement('section');
  const next = wrapper.appendChild(p.doc.createElement('video'));
  Object.defineProperties(next,{
    currentSrc:{value:'blob:two'},duration:{value:180},seekable:{value:p.video.seekable},
    videoWidth:{value:720},videoHeight:{value:1280}
  });
  next.currentTime = 15;
  p.movie.replaceWith(wrapper);
  await Promise.resolve();
  assert.equal(p.doc.fullscreenElement === next,true);
  assert.equal(wrapper.classList.contains('quietfeed-in-window-fill'),true);
  assert.equal(p.movie.classList.contains('quietfeed-in-window-fill'),false);
  assert.equal(p.messages.filter(m=>m.type==='fullscreenVideoSize').at(-1).height,1280);
  assert.equal(api.precisionSeek({id:old.timeline.id,page:old.page,time:90}),false);
  assert.deepEqual(p.messages.filter(m=>m.type==='videoFullscreen').map(m=>m.active),[true]);
  await next.webkitExitFullscreen();
  assert.equal(p.doc.fullscreenElement,null);
  assert.equal(wrapper.classList.contains('quietfeed-in-window-fill'),false);
});

test('a brief autoplay gap keeps fullscreen but a missing replacement releases the feed', async t => {
  const p = await watch(t), parent = p.video.parentNode;
  p.video.remove();
  await Promise.resolve();
  p.tick(400);
  assert.ok(p.doc.fullscreenElement);
  parent.append(p.video);
  await Promise.resolve();
  p.tick(2000);
  assert.ok(p.video.webkitDisplayingFullscreen);
  p.video.remove();
  await Promise.resolve();
  p.tick(2000);
  assert.equal(p.doc.fullscreenElement === null,true);
});

test('a replacement cancels a hold and restores the original player rate', async t => {
  const p = await watch(t);
  Object.defineProperty(p.video,'paused',{value:false});
  p.window.__quietfeedInWindowFullscreen.configure({skip:10,hold:true});
  p.pointer('pointerdown',400); p.tick(600);
  assert.equal(p.video.playbackRate,2);
  p.video.replaceWith(p.doc.createElement('video'));
  await Promise.resolve();
  assert.equal(p.video.playbackRate,1);
  assert.doesNotMatch(p.player.textContent,/2×/);
});

test('a delayed exit cannot close a different fullscreen presentation', async t => {
  const p = await watch(t);
  p.video.remove(); await Promise.resolve();
  await p.doc.exitFullscreen();
  const other = p.doc.createElement('section');
  other.appendChild(p.doc.createElement('video'));
  p.doc.body.appendChild(other);
  await other.requestFullscreen();
  p.tick(2000);
  assert.equal(p.doc.fullscreenElement === other,true);
});

test('reparenting the player preserves fullscreen and follows the new ancestor', async t => {
  const p = await watch(t), container = p.doc.createElement('div');
  p.doc.body.appendChild(container); container.appendChild(p.player);
  await Promise.resolve();
  assert.ok(p.video.webkitDisplayingFullscreen);
  container.remove();
  await Promise.resolve();
  assert.equal(p.doc.fullscreenElement === null,true);
});

test('multiple autoplay candidates do not receive transport until ownership is clear', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  const first = p.doc.createElement('video'), second = p.doc.createElement('video');
  p.video.replaceWith(first,second);
  await Promise.resolve();
  p.tick(1600);
  assert.equal(api.state(),null);
  assert.equal(api.pause(),false);
  assert.ok(p.player.classList.contains('quietfeed-in-window-fullscreen'));
  first.remove();
  await Promise.resolve();
  assert.equal(p.doc.fullscreenElement === second,true);
  await second.webkitExitFullscreen();
  assert.equal(p.doc.fullscreenElement,null);
});

test('moving the same video to a new wrapper cleans old styles without a false exit', async t => {
  const p = await watch(t), old = p.video.parentNode;
  const wrapper = p.doc.createElement('section');
  p.player.append(wrapper);
  wrapper.append(p.video);
  await Promise.resolve();
  assert.ok(wrapper.classList.contains('quietfeed-in-window-fill'));
  assert.ok(!old.classList.contains('quietfeed-in-window-fill'));
  assert.equal(p.doc.fullscreenElement === p.video,true);
  assert.deepEqual(p.messages.filter(m=>m.type==='videoFullscreen').map(m=>m.active),[true]);
});

test('unrelated page mutations leave a pending double tap alone', async t => {
  const p = await watch(t);
  p.tap(650); p.tap(650);
  p.doc.querySelector('p').remove();
  p.player.append(p.doc.createElement('aside'));
  await Promise.resolve();
  p.tick(400);
  assert.equal(p.video.currentTime,60);
});

test('an explicitly busy player can replace the video after the short grace period', async t => {
  const p = await watch(t);
  p.player.setAttribute('aria-busy','true');
  const parent = p.video.parentNode;
  p.video.remove();
  await Promise.resolve();
  p.tick(2300);
  assert.ok(p.doc.fullscreenElement);
  const replacement = parent.appendChild(p.doc.createElement('video'));
  replacement.setAttribute('src','blob:ready');
  p.player.removeAttribute('aria-busy');
  await Promise.resolve();
  p.tick(6000);
  assert.equal(p.doc.fullscreenElement === replacement,true);
  assert.deepEqual(p.messages.filter(m=>m.type==='videoFullscreen').map(m=>m.active),[true]);
});

for (const reason of ['ambiguous','busy','churn']) {
  test('unresolved autoplay releases fullscreen by the hard deadline: '+reason, async t => {
    const p = await watch(t);
    if (reason === 'busy') {
      p.player.setAttribute('aria-busy','true');
      p.video.remove();
    } else {
      p.video.replaceWith(p.doc.createElement('video'),p.doc.createElement('video'));
    }
    await Promise.resolve();
    p.tick(1600);
    assert.ok(p.doc.fullscreenElement);
    assert.equal(p.window.__quietfeedInWindowFullscreen.state(),null);
    if (reason === 'churn') {
      for (let i=0; i<3; i++) {
        p.player.append(p.doc.createElement('aside'));
        await Promise.resolve();
        p.tick(1000);
      }
    }
    p.tick(reason === 'churn' ? 400 : 3400);
    assert.equal(p.doc.fullscreenElement === null,true);
    assert.equal(p.doc.documentElement.classList.contains('quietfeed-fullscreen'),false);
    assert.equal(p.player.querySelector('.quietfeed-in-window-fill'),null);
    assert.deepEqual(p.messages.filter(m=>m.type==='videoFullscreen').map(m=>m.active),[true,false]);
  });
}

test('an empty player with no loading signal retains the 1500 ms deadline', async t => {
  const p = await watch(t);
  p.video.remove(); await Promise.resolve();
  p.tick(1499); assert.ok(p.doc.fullscreenElement);
  p.tick(1); assert.equal(p.doc.fullscreenElement === null,true);
});

test('an old ambiguous replacement deadline cannot close a newer presentation', async t => {
  const p = await watch(t);
  p.video.replaceWith(p.doc.createElement('video'),p.doc.createElement('video'));
  await Promise.resolve();
  p.tick(1800);
  await p.doc.exitFullscreen();
  p.movie.replaceChildren(p.video);
  await p.video.webkitEnterFullscreen();
  p.tick(6000);
  assert.ok(p.video.webkitDisplayingFullscreen);
});

test('redundant fullscreen signals cannot disarm the empty-player timeout', async t => {
  const p = await watch(t);
  p.video.remove(); await Promise.resolve();
  p.tick(1000);
  p.doc.dispatchEvent(new p.window.Event('fullscreenchange'));
  p.tick(500);
  assert.equal(p.doc.fullscreenElement === null,true);
});

test('a fullscreen notification cannot arbitrarily select a duplicate video', async t => {
  const p = await watch(t);
  p.video.replaceWith(p.doc.createElement('video'),p.doc.createElement('video'));
  await Promise.resolve();
  p.tick(2500);
  p.doc.dispatchEvent(new p.window.Event('fullscreenchange'));
  p.tick(2500);
  assert.equal(p.doc.fullscreenElement === null,true);
});

for (const event of ['emptied','loadstart']) {
  test('background media '+event+' preserves the active precision panel and undo', async t => {
    const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
    const background = p.doc.body.appendChild(p.doc.createElement('video'));
    p.video.currentTime = 10; p.pointer('timeupdate',400);
    p.video.currentTime = 95; p.pointer('seeked',400);
    const before = api.info(true).timeline;
    background.dispatchEvent(new p.window.Event(event));
    assert.equal(api.info(true).timeline.id,before.id);
    assert.equal(api.undoSeek(10),true);
  });
}

test('an abandoned video element releases fullscreen after the recovery deadline', async t => {
  const p = await watch(t);
  p.video.currentSrc = '';
  p.pointer('emptied',400);
  p.tick(3000);
  p.pointer('emptied',400);
  p.tick(1999);
  assert.ok(p.doc.fullscreenElement);
  p.tick(1);
  assert.equal(p.doc.fullscreenElement === null,true);
  assert.equal(p.doc.documentElement.classList.contains('quietfeed-fullscreen'),false);
});

test('same-element source replacement keeps fullscreen and rejects the old timeline', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  const {page,timeline} = api.info(true);
  p.video.currentSrc = '';
  p.pointer('emptied',400);
  assert.equal(api.info(true).timeline,null);
  p.tick(4100);
  p.video.currentSrc = 'blob:second';
  p.pointer('loadedmetadata',400);
  p.tick(5000);
  assert.ok(p.video.webkitDisplayingFullscreen);
  assert.equal(api.precisionSeek({page,id:timeline.id,time:70}),false);
  assert.equal(api.precisionSeek({page,id:api.info(true).timeline.id,time:70}),true);
});

for (const kind of ['src','source','srcObject']) {
  test('slow '+kind+' selection is not an abandoned player', async t => {
    const p = await watch(t);
    p.video.currentSrc = '';
    p.pointer('emptied',400);
    p.tick(2000);
    if (kind === 'src') p.video.setAttribute('src','blob:pending');
    if (kind === 'source') p.video.appendChild(p.doc.createElement('source')).setAttribute('src','blob:pending');
    if (kind === 'srcObject') Object.defineProperty(p.video,'srcObject',{value:{}});
    p.tick(4000);
    assert.ok(p.video.webkitDisplayingFullscreen);
  });
}

test('a video without a source cannot take transport commands during autoplay', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  p.video.currentSrc = '';
  p.pointer('emptied',400);
  assert.equal(api.seekBy(15),false);
  assert.equal(p.video.currentTime,50);
  assert.equal(api.pause(),false);
  assert.equal(api.play(),false);
  assert.equal(api.state(),null);
});

test('the old empty source deadline cannot close a replacement player', async t => {
  const p = await watch(t);
  p.video.currentSrc = '';
  p.pointer('emptied',400);
  p.tick(4000);
  const next = p.doc.createElement('video');
  Object.defineProperty(next,'currentSrc',{value:'blob:next'});
  p.video.replaceWith(next);
  await Promise.resolve();
  p.tick(2000);
  assert.ok(next.webkitDisplayingFullscreen);
});

test('buffering and stalled events alone never trigger source abandonment', async t => {
  const p = await watch(t);
  p.video.currentSrc = '';
  p.pointer('waiting',400); p.pointer('stalled',400);
  p.tick(15000);
  assert.ok(p.video.webkitDisplayingFullscreen);
});

test('a second source gap gets its own deadline after successful recovery', async t => {
  const p = await watch(t);
  p.video.currentSrc = ''; p.pointer('emptied',400);
  p.tick(4000);
  p.video.currentSrc = 'blob:second'; p.pointer('loadedmetadata',400);
  p.video.currentSrc = ''; p.pointer('emptied',400);
  p.tick(4999);
  assert.ok(p.video.webkitDisplayingFullscreen);
  p.tick(1);
  assert.equal(p.doc.fullscreenElement === null,true);
});

test('leaving and re-entering on the same element cancels its old source deadline', async t => {
  const p = await watch(t);
  p.video.currentSrc = ''; p.pointer('emptied',400);
  p.tick(3500);
  await p.doc.exitFullscreen();
  await p.video.webkitEnterFullscreen();
  p.tick(2000);
  assert.ok(p.video.webkitDisplayingFullscreen);
});

for (const transition of ['empty replacement','repeated placeholders','late placeholder','source then removal','source then duplicate']) {
  test('autoplay keeps the original deadline across ' + transition, async t => {
    const p = await watch(t);
    const parent = p.video.parentElement;
    if (transition.startsWith('source')) {
      p.video.currentSrc = '';
      p.pointer('emptied',400);
    } else if (transition === 'late placeholder') {
      p.player.setAttribute('aria-busy','true');
      p.video.remove();
    } else {
      p.video.replaceWith(p.doc.createElement('video'));
    }
    await Promise.resolve();
    p.tick(4200);
    if (transition === 'repeated placeholders') parent.replaceChildren(p.doc.createElement('video'));
    if (transition === 'late placeholder') parent.append(p.doc.createElement('video'));
    if (transition === 'source then removal') p.video.remove();
    if (transition === 'source then duplicate') parent.append(p.doc.createElement('video'));
    await Promise.resolve();
    p.tick(799);
    assert.ok(p.doc.fullscreenElement);
    p.tick(1);
    assert.equal(p.doc.fullscreenElement === null,true);
    assert.deepEqual(p.messages.filter(m=>m.type==='videoFullscreen').map(m=>m.active),[true,false]);
  });
}

test('a placeholder assigned media just before timeout keeps the same presentation', async t => {
  const p = await watch(t);
  const next = p.doc.createElement('video');
  p.video.replaceWith(next);
  await Promise.resolve();
  p.tick(4999);
  next.setAttribute('src','blob:arrived');
  p.tick(2000);
  assert.equal(p.doc.fullscreenElement === next,true);
});

test('a resolved replacement receives a fresh recovery period for the next transition', async t => {
  const p = await watch(t);
  const next = p.doc.createElement('video');
  p.video.replaceWith(next);
  await Promise.resolve();
  p.tick(4500);
  Object.defineProperty(next,'currentSrc',{value:'blob:ready',writable:true});
  p.pointer('loadedmetadata',400,next);
  next.currentSrc = '';
  p.pointer('emptied',400,next);
  p.tick(4999);
  assert.ok(p.doc.fullscreenElement);
  p.tick(1);
  assert.equal(p.doc.fullscreenElement === null,true);
});

test('landscape top row respects the first visible provider control and ignores the timeline', async t => {
  const p = await watch(t), api = p.window.__quietfeedInWindowFullscreen;
  Object.defineProperties(p.window,{innerWidth:{value:880},innerHeight:{value:405}});
  const button = p.doc.querySelector('.fullscreen-icon'), bar = p.doc.querySelector('.ytm-progress-bar');
  const left = p.player.appendChild(p.doc.createElement('button'));
  button.getClientRects = bar.getClientRects = left.getClientRects = () => [{}];
  button.getBoundingClientRect = () => ({left:710,top:4,bottom:44,width:44,height:40});
  bar.getBoundingClientRect = () => ({left:20,top:375,bottom:390,width:830,height:15});
  left.getBoundingClientRect = () => ({left:12,top:4,bottom:44,width:44,height:40});
  assert.equal(api.info().topControlLeft,12);
  assert.equal(api.info().margin,12);
  left.style.opacity='0';
  assert.equal(api.info().topControlLeft,710);
  assert.equal(api.info().topControlY,24);
  assert.equal(api.info().margin,20,'the margin follows the leftmost visible control');
  assert.equal(api.info().viewportWidth,880);
  assert.equal(api.info().bottomBand,375);
  // YouTube's screen-reader-only "Hide player controls" button (12 pt at the top left, seen in Simulator).
  const hidden = p.player.appendChild(p.doc.createElement('button'));
  hidden.getClientRects = () => [{}];
  hidden.getBoundingClientRect = () => ({left:0,top:0,bottom:12,width:12,height:12});
  assert.equal(api.info().topControlLeft,710,'a screen-reader-only button is not the row edge');
  assert.equal(api.info().margin,20,'nor the margin');
  hidden.remove();
  button.style.display='none';
  assert.equal(api.info().topControlLeft,null);
  assert.equal(api.info().topControlY,null);
});

// YouTube's fullscreen action row, as seen in Simulator: two toggle renderers (like, dislike), then
// share and save as plain buttons, then More videos.
function actionMenu(p, labels = ['Share', 'Save to playlist']) {
  const menu = p.player.appendChild(p.doc.createElement('div'));
  menu.className = 'fullscreen-action-menu';
  for (const label of ['I like this', 'Dislike this video']) {
    const host = menu.appendChild(p.doc.createElement('ytm-slim-metadata-toggle-button-renderer'));
    const button = host.appendChild(p.doc.createElement('button'));
    button.setAttribute('aria-label', label);
    button.setAttribute('aria-pressed', 'false');
  }
  for (const label of labels) {
    const host = menu.appendChild(p.doc.createElement('ytm-slim-metadata-button-renderer'));
    host.appendChild(p.doc.createElement('button')).setAttribute('aria-label', label);
  }
  return menu;
}

test('the action bar offers like, dislike and save only with a signed-in YouTube page', async t => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const api = p.window.__quietfeedInWindowFullscreen;
  await p.video.webkitEnterFullscreen();
  Object.defineProperty(p.window, 'innerHeight', {value: 400});
  const button = p.doc.querySelector('button.fullscreen-icon');
  button.getBoundingClientRect = () => ({top:10, bottom:54, left:620, width:44, height:44});
  button.getClientRects = () => [{}];
  assert.equal(api.info().actions, null, 'no action row, no actions');
  actionMenu(p);
  p.window.ytcfg = { get: key => key === 'LOGGED_IN' ? false : undefined };
  assert.deepEqual({...api.info().actions}, {signedIn:false, like:false, dislike:false, save:true});
  p.window.ytcfg = { get: key => key === 'LOGGED_IN' ? true : undefined };
  p.doc.querySelector('ytm-slim-metadata-toggle-button-renderer button').setAttribute('aria-pressed', 'true');
  assert.deepEqual({...api.info().actions}, {signedIn:true, like:true, dislike:false, save:true});
});

test('save is found by label or as the second of share and save, in any language', () => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const api = p.window.__quietfeedInWindowFullscreen;
  actionMenu(p, ['Teilen', 'Speichern']);
  assert.equal(api.pageActions().save.getAttribute('aria-label'), 'Speichern');
  const other = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  actionMenu(other, ['Share', 'Remix', 'Download']);
  assert.equal(other.window.__quietfeedInWindowFullscreen.pageActions().save, null, 'no guess among three');
});

test('pressing like waits for the page to confirm the new state; unknown kinds are refused', async () => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const api = p.window.__quietfeedInWindowFullscreen;
  const menu = actionMenu(p);
  const like = menu.querySelector('ytm-slim-metadata-toggle-button-renderer button');
  like.addEventListener('click', () => setTimeout(() => like.setAttribute('aria-pressed', 'true'), 50));
  assert.equal(await api.pressAction('like'), true);
  assert.equal(api.pressAction('share'), false, 'share uses the system sheet, never the page');
  assert.equal(api.pressAction('subscribe'), false);
  let saved = 0;
  menu.querySelectorAll('ytm-slim-metadata-button-renderer button')[1].addEventListener('click', () => saved++);
  assert.equal(api.pressAction('save'), true);
  assert.equal(saved, 1);
});

test('zoom transforms only the presented video inside its 16:9 frame and restores it on reset and exit', async () => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const api = p.window.__quietfeedInWindowFullscreen;
  const frame = {x: 100, y: 0, width: 700, height: 400};
  assert.equal(api.setZoom({scale: 2, x: 0, y: 0, frame}), false, 'nothing presented');
  await p.video.webkitEnterFullscreen();
  Object.defineProperty(p.video, 'clientWidth', {value: 900});
  Object.defineProperty(p.video, 'clientHeight', {value: 400});
  p.video.style.setProperty('transform', 'rotate(90deg)');
  assert.equal(api.setZoom({scale: 2, x: -600, y: -100, frame}), true);
  assert.equal(p.video.style.getPropertyValue('transform'), 'translate(-600px, -100px) scale(2)');
  assert.equal(p.video.style.getPropertyPriority('transform'), 'important');
  assert.equal(p.video.style.getPropertyValue('transform-origin'), '0 0');
  // Screen x 100 to 800 shows element x 350 to 700; screen y 0 to 400 shows element y 50 to 250.
  assert.equal(p.video.style.getPropertyValue('clip-path'), 'inset(50px 200px 150px 350px)');
  assert.equal(p.video.style.getPropertyValue('object-fit'), 'contain');
  assert.equal(p.movie.style.getPropertyValue('transform'), '', 'the player and its controls stay put');
  assert.equal(api.setZoom({scale: 9, x: 0, y: 0, frame}), false, 'past 8×');
  assert.equal(api.setZoom({scale: 2, x: NaN, y: 0, frame}), false);
  assert.equal(api.setZoom({scale: 2, x: 0, y: 0}), false, 'a zoom needs its frame');
  assert.equal(api.setZoom({scale: 2, x: 0, y: 0, frame: {x: 0, y: 0, width: 0, height: 400}}), false);
  assert.equal(api.setZoom({scale: 1, x: 0, y: 0}), true);
  assert.equal(p.video.style.getPropertyValue('transform'), 'rotate(90deg)', 'its own transform returns');
  assert.equal(p.video.style.getPropertyValue('clip-path'), '');
  assert.equal(p.video.style.getPropertyValue('object-fit'), '');
  api.setZoom({scale: 3, x: -10, y: -10, frame});
  api.exit();
  assert.equal(p.video.style.getPropertyValue('transform'), 'rotate(90deg)', 'exit clears the zoom');
  assert.equal(p.video.style.getPropertyValue('transform-origin'), '');
  assert.equal(p.video.style.getPropertyValue('clip-path'), '');
});

test('a zoom survives the page rewriting the video style and is reported in info', async () => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const api = p.window.__quietfeedInWindowFullscreen;
  await p.video.webkitEnterFullscreen();
  api.setZoom({scale: 2.5, x: -100, y: -50, frame: {x: 80, y: 0, width: 714, height: 402}});
  // YouTube resizes its player by replacing the style attribute.
  p.video.setAttribute('style', 'width: 874px; height: 402px; left: 0px; top: 0px;');
  await new Promise(resolve => setTimeout(resolve, 0));
  assert.equal(p.video.style.getPropertyValue('transform'), 'translate(-100px, -50px) scale(2.5)');
  assert.match(p.video.style.getPropertyValue('clip-path'), /^inset\(/, 'the 16:9 clip comes back too');
  assert.equal(p.video.style.getPropertyValue('width'), '874px', 'the page keeps its own sizing');
  Object.defineProperty(p.window, 'innerHeight', {value: 400});
  const button = p.doc.querySelector('button.fullscreen-icon');
  button.getBoundingClientRect = () => ({top:10, bottom:54, left:620, width:44, height:44});
  button.getClientRects = () => [{}];
  assert.equal(api.info().zoom, 2.5);
  api.setZoom({scale: 1, x: 0, y: 0});
  assert.equal(api.info().zoom, 1);
});

test('caption clearance follows actual controls, rotation, fade, replacement and exit without drift', async () => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const w = p.window;
  w.Element.prototype.getClientRects = () => [{}];
  let poll;
  w.setInterval = (fn, ms) => { if (ms === 200) poll = fn; return 1; };
  const exit = p.player.querySelector('.fullscreen-icon');
  const track = p.player.querySelector('.ytm-progress-bar');
  let top = 700;
  exit.getBoundingClientRect = () => ({top, height:44});
  track.getBoundingClientRect = () => ({top:top+44, height:24});
  function caption(bottom) {
    const node = p.movie.appendChild(p.doc.createElement('div'));
    node.className = 'caption-window';
    node.style.transform = 'translateX(-50%)';
    node.getBoundingClientRect = () => {
      const y = bottom + (parseFloat(node.style.translate.split(' ')[1]) || 0);
      return {top:y-40, bottom:y, height:40};
    };
    return node;
  }
  w.innerWidth = 390; w.innerHeight = 844;
  const low = caption(810), high = caption(140);
  await p.video.webkitEnterFullscreen();
  poll(); poll();
  assert.equal(low.getBoundingClientRect().bottom, 692);
  assert.equal(high.style.translate, '');
  assert.equal(low.style.transform, 'translateX(-50%)');
  exit.style.opacity = '0';
  poll();
  assert.equal(low.style.translate, '');
  exit.style.opacity = '1';
  poll();
  low.remove();
  w.innerWidth = 844; w.innerHeight = 390; top = 255;
  const wide = caption(348);
  const owned = caption(348);
  owned.style.translate = '5px 6px';
  w.dispatchEvent(new w.Event('orientationchange'));
  poll();
  assert.equal(low.style.translate, '');
  assert.equal(wide.getBoundingClientRect().bottom, 247);
  assert.equal(owned.style.translate, '5px 6px');
  await p.video.webkitExitFullscreen();
  assert.equal(wide.style.translate, '');
});

test('a zoomed player can scrub again after rotation without panning the video', async () => {
  const p = page({iPhone:true, url:'https://m.youtube.com/watch?v=xyz'});
  const w = p.window;
  w.PointerEvent = w.Event;
  // The isolated presentation world only sees the shared DOM marker, not page API overrides.
  for (const key of ["fullscreenElement", "webkitFullscreenElement"])
    Object.defineProperty(p.doc, key, {value:null});
  w.eval(bundledScript('FullscreenPresentation'));
  await p.video.webkitEnterFullscreen();
  const track = p.player.querySelector('.ytm-progress-bar');
  const drag = name => track.dispatchEvent(new w.Event(name, {bubbles:true}));
  drag('pointerdown');
  assert.equal(w.__qfReadPresentation().seeking, true);
  w.dispatchEvent(new w.Event('orientationchange'));
  assert.equal(w.__qfReadPresentation().seeking, false);
  w.innerWidth = 900; w.innerHeight = 400;
  Object.defineProperty(p.video, 'clientWidth', {value:900});
  Object.defineProperty(p.video, 'clientHeight', {value:400});
  assert.equal(w.__quietfeedInWindowFullscreen.setZoom({
    scale:2, x:-300, y:-100, frame:{x:100, y:0, width:700, height:400}
  }), true);
  const transform = p.video.style.transform;
  drag('pointerdown'); drag('pointermove');
  assert.equal(w.__qfReadPresentation().seeking, true);
  drag('pointerup');
  assert.equal(w.__qfReadPresentation().seeking, false);
  assert.equal(p.video.style.transform, transform);
  await p.video.webkitExitFullscreen();
});

test('portrait and landscape keep the fixed picture and transport centered after insets and rotation', async () => {
  const p=page({iPhone:true,url:'https://m.youtube.com/watch?v=xyz'});
  const w=p.window;
  let poll;
  w.setInterval=(fn,ms)=>{ if(ms===200) poll=fn; return 1; };
  const row=p.player.appendChild(p.doc.createElement('div'));
  row.className='player-controls-middle';
  const play=row.appendChild(p.doc.createElement('button'));
  play.className='player-control-play-pause-icon';
  const value=name=>parseFloat(p.player.style.getPropertyValue('--qf-'+name)) || 0;
  function landscape(){ return w.innerWidth>w.innerHeight; }
  p.video.getBoundingClientRect=()=>({
    width:w.innerWidth,height:w.innerHeight,
    top:(landscape()?0:50)+value('picture-y'),left:(landscape()?44:0)+value('picture-x')
  });
  play.getBoundingClientRect=()=>({height:50,width:50,left:w.innerWidth/2-25,
    top:w.innerHeight/2-25-(landscape()?34:14)+value('transport-y')});
  w.innerWidth=390; w.innerHeight=844;
  await p.video.webkitEnterFullscreen();
  for (const [width,height] of [[390,844],[844,390],[390,844]]) {
    w.innerWidth=width; w.innerHeight=height;
    w.dispatchEvent(new w.Event('resize'));
    poll(); poll();
    assert.equal(play.getBoundingClientRect().top+25,height/2);
    assert.ok(row.classList.contains('qf-transport-row'));
    assert.equal(p.video.getBoundingClientRect().top,0);
    assert.equal(p.video.getBoundingClientRect().left,0);
    assert.equal(p.video.style.transform,'');
  }
  await p.video.webkitExitFullscreen();
  assert.equal(row.className,'player-controls-middle');
  assert.equal(p.player.style.getPropertyValue('--qf-picture-y'),'');
  assert.equal(p.player.style.getPropertyValue('--qf-transport-y'),'');
});

test('fullscreen drawer styling is scoped to the player and keeps the original menu accessible on exit',async()=>{
  const p=page({iPhone:true,url:'https://m.youtube.com/watch?v=xyz'});
  const drawer=p.player.appendChild(p.doc.createElement('div'));
  drawer.className='fullscreen-controls';
  drawer.innerHTML='<ytm-media-item><a href="/watch?v=other">Next</a></ytm-media-item>';
  const outside=p.doc.body.appendChild(drawer.cloneNode(true));
  await p.video.webkitEnterFullscreen();
  const css=p.doc.getElementById('quietfeed-fullscreen-style').textContent;
  assert.match(css,/\.quietfeed-in-window-column :is\(\.fullscreen-controls,[^{}]*:not\(:has\([^{}]*\.ytPlayerProgressBarHost[^{}]*[{]\s*display: none !important/);
  assert.equal(p.window.getComputedStyle(drawer.querySelector('a')).display,'none');
  assert.notEqual(p.window.getComputedStyle(outside.querySelector('a')).display,'none');
  await p.video.webkitExitFullscreen();
  assert.notEqual(p.window.getComputedStyle(drawer.querySelector('a')).display,'none');
});

test('header uses a real owner handle and falls back to the display name',async t=>{
  const p=await watch(t), api=p.window.__quietfeedInWindowFullscreen;
  const owner=p.doc.body.appendChild(p.doc.createElement('ytm-slim-owner-renderer'));
  owner.innerHTML='<span class="slim-owner-channel-name">Channel Name</span><a href="/@real.handle?si=private"></a>';
  assert.equal(api.info().channel,'@real.handle');
  owner.querySelector('a').href='/@wrong/videos';
  assert.equal(api.info().channel,'Channel Name');
  owner.querySelector('a').href='/@%FF';
  assert.equal(api.info().channel,'Channel Name');
});
