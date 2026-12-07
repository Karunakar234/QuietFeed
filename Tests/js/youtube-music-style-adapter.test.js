const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { adapterSource, LAYOUT, declaredProperties } = require('./skin-rules');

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

test('the skin is visual only: nothing is hidden, moved, or resized', () => {
  const dom = open('https://music.youtube.com/');
  const offending = declaredProperties(css(dom)).filter(name => LAYOUT.test(name));
  assert.deepEqual(offending, []);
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

test('the original mini player keeps its place; only its surface, text, icons, and artwork corners change', () => {
  const dom = open('https://music.youtube.com/');
  const rules = css(dom).split('\n').filter(line => line.startsWith('ytmusic-player-bar'));
  assert.ok(rules.length >= 3, 'mini player rules present');
  const properties = new Set(rules.flatMap(rule => declaredProperties(rule)));
  for (const name of properties) {
    assert.ok(['background', 'border-top', 'box-shadow', 'color', 'border-radius'].includes(name), `unexpected ${name}`);
  }
  assert.doesNotMatch(css(dom), /object-fit/, 'artwork fitting is never overridden');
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
