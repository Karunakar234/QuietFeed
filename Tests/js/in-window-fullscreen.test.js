const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');

// jsdom has no WebKit video fullscreen, so give the prototype WebKit's methods first;
// they must stay untouched unless the iPhone flag is set.
function page({ iPhone }) {
  const dom = new JSDOM(`<!doctype html><body>
    <div id="player-container-id"><div id="player" class="player-size">
      <div id="movie_player" class="html5-video-player" style="height:200px"><div class="html5-video-container">
      <video></video></div></div></div><div class="ytm-progress-bar"></div>
      <button class="icon-button fullscreen-icon"><span>icon</span></button></div><p>feed</p></body>`,
    { runScripts: 'outside-only', pretendToBeVisual: true });
  const { window } = dom;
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
  assert.doesNotMatch(css, /translate:/);
  assert.match(css, /\.quietfeed-in-window-column \.ytPlayerProgressBarHost \{\s*z-index/);
  // Landscape fills edge to edge; portrait keeps the whole picture.
  assert.match(css, /@media \(orientation: landscape\) \{\s*\.quietfeed-in-window-column video \{ object-fit: cover !important; \}/);
  // The picture fills the screen; only the controls keep the bottom padding.
  assert.match(css, /\.quietfeed-in-window-column video \{[^}]*position: fixed !important[^}]*height: 100vh !important/);
  assert.match(css, /\.quietfeed-in-window-column \{[^}]*padding-bottom: max\(env\(safe-area-inset-bottom, 0px\), 24px\)/);
  await p.video.webkitExitFullscreen();
  assert.ok(!p.player.classList.contains('quietfeed-in-window-column'));
  assert.equal(p.doc.querySelectorAll('.quietfeed-in-window-fill').length, 0);
  assert.equal(resized, 2);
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
