const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { adapterSource, declaredProperties, layoutViolations } = require('./skin-rules');

const { source: SOURCE, version: VERSION } = adapterSource('youTubeMusicStyleSource', 'youTubeMusicStyleVersion');

function open(url) {
  const dom = new JSDOM('<!doctype html><html><head></head><body><main>home</main></body></html>', {
    url, runScripts: 'outside-only'
  });
  dom.window.eval(SOURCE);
  return dom;
}
const styles = dom => dom.window.document.querySelectorAll('#qf-youtube-music-style');
const css = dom => styles(dom)[0].textContent;

test('every YouTube Music page gets one versioned skin', () => {
  for (const url of ['https://music.youtube.com/', 'https://music.youtube.com/explore', 'https://music.youtube.com/library',
    'https://music.youtube.com/watch?v=abc', 'https://music.youtube.com/search?q=x', 'https://music.youtube.com/playlist?list=PL1']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 1, url);
    assert.equal(styles(dom)[0].getAttribute('data-version'), VERSION);
    dom.window.close();
  }
});

test('sign-in and other hosts are left untouched', () => {
  for (const url of ['https://accounts.google.com/ServiceLogin', 'https://m.youtube.com/', 'https://example.com/']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

// Keep the mini player's inset, and only while collapsed. The same bar hosts the
// expanded Now Playing controls (marked player-page-open); insetting it there blanked that page.
const ALLOWED_LAYOUT = {
  'ytmusic-two-row-item-renderer:active': ['scale'],
  'ytmusic-two-row-item-renderer #details': ['padding'],
  'ytmusic-player-bar:not([player-page-open])': ['left', 'right', 'width', 'bottom', 'overflow'],
  // QF-UNIFIED-HEADER-010: QuietFeed's capsule is the only header row; the bar and its background layer go.
  'ytmusic-nav-bar, ytmusic-app-layout > #nav-bar-background': ['display'],
  'ytmusic-item-section-renderer ytmusic-responsive-list-item-renderer': ['margin', 'max-width']
};

test('only reviewed layout rules affect Music', () => {
  const dom = open('https://music.youtube.com/');
  assert.deepEqual(layoutViolations(css(dom), ALLOWED_LAYOUT), []);
  dom.window.close();
});

test('the provider nav bar gives way to QuietFeed\'s capsule; the guide keeps its own header row', () => {
  const dom = open('https://music.youtube.com/');
  const sheet = css(dom);
  // The guide, ⋮, and profile controls are pressed from the capsule; search uses QuietFeed's search.
  assert.match(sheet, /ytmusic-nav-bar, ytmusic-app-layout > #nav-bar-background \{ display: none !important; \}/);
  assert.match(sheet, /ytmusic-app-layout \{ --ytmusic-nav-bar-height: 0px !important; \}/);
  // Without this the guide's items slide over its close button and logo (seen on the simulator).
  assert.match(sheet, /tp-yt-app-drawer#guide \{ --ytmusic-nav-bar-height: 64px !important; \}/);
  // The drawer itself is never hidden.
  assert.doesNotMatch(sheet, /(#guide|#mini-guide|tp-yt-app-drawer)[^{]*\{[^}]*display: none/);
  dom.window.close();
});

test('the collapsed mini player is an inset rounded card; the expanded player keeps its geometry', () => {
  const dom = open('https://music.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytmusic-player-bar:not\(\[player-page-open\]\) \{ left: 12px !important; right: 12px !important; width: auto !important; bottom: 8px !important;[^}]*border-radius: 20px/);
  assert.match(sheet, /#progress-bar[^{]*\{ --paper-slider-active-color: var\(--qf-feed-accent\) !important/);
  // Every other player bar rule applies in both states, so it may not move or clip the bar.
  const always = sheet.split('\n').filter(line => line.startsWith('ytmusic-player-bar') && !line.startsWith('ytmusic-player-bar:not([player-page-open])'));
  const properties = new Set(always.flatMap(rule => declaredProperties(rule)));
  for (const name of ['display', 'visibility', 'top', 'bottom', 'left', 'right', 'width', 'height', 'position', 'transform', 'opacity', 'overflow']) {
    assert.equal(properties.has(name), false, `player bar must not set ${name} in both states`);
  }
  assert.doesNotMatch(sheet, /object-fit/, 'artwork fitting is never overridden');
  dom.window.close();
});

test('the inset never applies to the expanded player', () => {
  const dom = open('https://music.youtube.com/');
  const style = dom.window.document.createElement('div');
  style.innerHTML = '<ytmusic-player-bar player-page-open></ytmusic-player-bar><ytmusic-player-bar></ytmusic-player-bar>';
  dom.window.document.body.appendChild(style);
  const [expandedBar, collapsedBar] = style.querySelectorAll('ytmusic-player-bar');
  assert.notEqual(dom.window.getComputedStyle(expandedBar).bottom, '8px', 'expanded: no inset');
  assert.equal(dom.window.getComputedStyle(collapsedBar).bottom, '8px', 'collapsed: inset');
  dom.window.close();
});

test('chips are glass pills with a white selected state; rows are glass cards', () => {
  const dom = open('https://music.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytmusic-chip-cloud-chip-renderer \.gradient-box \{ background: var\(--qf-chip\)/);
  assert.match(sheet, /ytmusic-chip-cloud-chip-renderer\[is-selected\] \.gradient-box[^{]*\{ background: linear-gradient\(165deg, #245eff, #1039df\)/);
  assert.match(sheet, /ytmusic-responsive-list-item-renderer[^{]*\{ background: var\(--qf-surface\)/);
  dom.window.close();
});

test('YouTube Music\'s theme variables map to the shared tokens; no colours are invented', () => {
  const dom = open('https://music.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /--ytmusic-general-background-a: var\(--qf-bg\) !important/);
  assert.match(sheet, /--paper-slider-active-color: var\(--qf-cyan\)/);
  assert.doesNotMatch(sheet, /#[0-9a-f]{3,8}\b/i);
  dom.window.close();
});

test('in-app navigation keeps the skin across pages', () => {
  const dom = open('https://music.youtube.com/');
  dom.window.history.pushState({}, '', '/watch?v=abc');
  assert.equal(styles(dom).length, 1);
  dom.window.history.pushState({}, '', '/library');
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

test('evaluating the skin again does not duplicate the style or listeners', () => {
  const dom = open('https://music.youtube.com/');
  dom.window.eval(SOURCE);
  dom.window.eval(SOURCE);
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

// Hiding the landscape rail (#mini-guide) stopped the ☰ drawer from opening in portrait (simulator,
// 2026-12-07), so the rail stays even though it repeats QuietFeed's tabs in landscape.
test('the guide rail and the ☰ drawer are never hidden', () => {
  const dom = open('https://music.youtube.com/');
  assert.doesNotMatch(css(dom), /(#mini-guide|tp-yt-app-drawer|#guide)[^{]*\{[^}]*display/);
  dom.window.close();
});

test('Explore tiles are glass without overriding a genre tile\'s coloured border', () => {
  const dom = open('https://music.youtube.com/explore');
  const rule = css(dom).split('\n').find(line => line.startsWith('ytmusic-navigation-button-renderer button'));
  assert.ok(rule, 'tile rule present');
  assert.match(rule, /background: var\(--qf-surface\)/);
  assert.doesNotMatch(rule, /(^|[^-])border(-left)?(-color)?:/, 'no border declaration, so the genre colour stays');
  dom.window.close();
});

test('new album and queue rows use a single graphite surface without changing playback', t => {
  const dom = open('https://music.youtube.com/');
  t.after(() => dom.window.close());
  const w = dom.window;
  w.document.querySelector('main').innerHTML =
    '<ytmusic-two-row-item-renderer><ytmusic-thumbnail-renderer></ytmusic-thumbnail-renderer></ytmusic-two-row-item-renderer><ytmusic-player-queue-item></ytmusic-player-queue-item><audio></audio>';
  for (const tag of ['ytmusic-two-row-item-renderer','ytmusic-player-queue-item']) {
    assert.equal(w.getComputedStyle(w.document.querySelector(tag)).borderRadius, '18px');
  }
  assert.equal(w.getComputedStyle(w.document.querySelector('ytmusic-thumbnail-renderer')).boxShadow, 'none');
  assert.equal(w.document.querySelector('audio').getAttribute('style'), null);
});

test('album artwork joins its details while queue artwork remains rounded', t => {
  const dom = open('https://music.youtube.com/library');
  t.after(() => dom.window.close());
  const w = dom.window;
  w.document.querySelector('main').innerHTML = '<ytmusic-two-row-item-renderer><img><div id="details"></div></ytmusic-two-row-item-renderer><ytmusic-player-queue-item><img></ytmusic-player-queue-item>';
  const style = selector => w.getComputedStyle(w.document.querySelector(selector));
  assert.equal(style('ytmusic-two-row-item-renderer img').borderRadius, '18px 18px 0 0');
  assert.equal(style('#details').padding, '8px 12px 10px');
  assert.equal(style('ytmusic-player-queue-item img').borderRadius, '12px');
});
