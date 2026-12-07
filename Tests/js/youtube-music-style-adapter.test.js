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

// No layout changes on YouTube Music. Insetting the mini player (left, right, bottom, overflow) blanked
// the expanded Now Playing page on the simulator, because the same bar hosts its controls.
const ALLOWED_LAYOUT = {};

test('the skin makes no layout changes', () => {
  const dom = open('https://music.youtube.com/');
  assert.deepEqual(layoutViolations(css(dom), ALLOWED_LAYOUT), []);
  dom.window.close();
});

test('the provider search box is back: it is restyled, not hidden', () => {
  const dom = open('https://music.youtube.com/');
  const sheet = css(dom);
  assert.doesNotMatch(sheet, /display/);
  assert.match(sheet, /ytmusic-search-box \.search-box \{ background: var\(--qf-panel\)/);
  assert.match(sheet, /ytmusic-nav-bar \{ background: var\(--qf-bar\)/);
  dom.window.close();
});

test('the provider mini player gets a glass surface and cyan progress, and keeps its geometry', () => {
  const dom = open('https://music.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytmusic-player-bar \{ background: var\(--qf-bar\) !important; border-top: 1px solid var\(--qf-border\)/);
  assert.match(sheet, /#progress-bar[^{]*\{ --paper-slider-active-color: var\(--qf-cyan\) !important/);
  const rules = sheet.split('\n').filter(line => line.startsWith('ytmusic-player-bar'));
  const properties = new Set(rules.flatMap(rule => declaredProperties(rule)));
  for (const name of ['display', 'visibility', 'top', 'bottom', 'left', 'right', 'width', 'height', 'position', 'transform', 'opacity', 'overflow']) {
    assert.equal(properties.has(name), false, `mini player must not set ${name}`);
  }
  assert.doesNotMatch(sheet, /object-fit/, 'artwork fitting is never overridden');
  dom.window.close();
});

test('chips are glass pills with a cyan selected state; rows are glass cards', () => {
  const dom = open('https://music.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytmusic-chip-cloud-chip-renderer \.gradient-box \{ background: var\(--qf-chip\)/);
  assert.match(sheet, /ytmusic-chip-cloud-chip-renderer\[is-selected\] \.gradient-box[^{]*\{ background: var\(--qf-cyan\)/);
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
