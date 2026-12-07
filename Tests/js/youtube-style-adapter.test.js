const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { adapterSource, LAYOUT, declaredProperties } = require('./skin-rules');

// The YouTube skin lives in WebModel.swift as a Swift multi-line string; the test reads the shipped script.
const { source: SOURCE, version: VERSION } = adapterSource('youTubeStyleSource', 'youTubeStyleVersion');

function open(url) {
  const dom = new JSDOM('<!doctype html><html><head></head><body><main>page</main></body></html>', {
    url, runScripts: 'outside-only'
  });
  dom.window.eval(SOURCE);
  return dom;
}
const styles = dom => dom.window.document.querySelectorAll('#qf-youtube-style');
const css = dom => styles(dom)[0].textContent;

test('every YouTube page gets one versioned skin, not only feed and watch', () => {
  for (const url of ['https://m.youtube.com/', 'https://m.youtube.com/watch?v=abc', 'https://www.youtube.com/results?search_query=x',
    'https://m.youtube.com/feed/subscriptions', 'https://m.youtube.com/channel/UC123', 'https://m.youtube.com/shorts/abc',
    'https://m.youtube.com/playlist?list=WL', 'https://m.youtube.com/feed/library']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 1, url);
    assert.equal(styles(dom)[0].getAttribute('data-version'), VERSION);
    dom.window.close();
  }
});

test('sign-in, account, and consent pages keep YouTube\'s own appearance', () => {
  for (const url of ['https://accounts.google.com/ServiceLogin', 'https://m.youtube.com/signin?next=/',
    'https://consent.youtube.com/m?continue=x', 'https://m.youtube.com/accounts/logout']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

test('other hosts never receive the YouTube skin', () => {
  for (const url of ['https://music.youtube.com/', 'https://example.com/watch', 'https://youtube.example.org/']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

test('the skin is visual only: nothing is hidden, moved, or resized', () => {
  const dom = open('https://m.youtube.com/');
  const offending = declaredProperties(css(dom)).filter(name => LAYOUT.test(name));
  assert.deepEqual(offending, []);
  dom.window.close();
});

test('the original header and bottom navigation are restyled in place, never hidden', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytm-mobile-topbar-renderer[^{]*\{ background: var\(--qf-bar\)/);
  assert.match(sheet, /ytm-pivot-bar-renderer \{ background: var\(--qf-bar\)/);
  assert.match(sheet, /ytm-pivot-bar-item-renderer \[aria-selected="true"\] \{ color: var\(--qf-cyan\)/);
  dom.window.close();
});

test('YouTube\'s theme variables map to the shared Obsidian Glass tokens; no colours are invented', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /--yt-spec-base-background: var\(--qf-bg\) !important/);
  assert.match(sheet, /--yt-spec-text-primary: var\(--qf-text\) !important/);
  assert.match(sheet, /--yt-spec-call-to-action: var\(--qf-cyan\) !important/);
  assert.doesNotMatch(sheet, /#[0-9a-f]{3,8}\b/i, 'colours come from --qf-* tokens');
  dom.window.close();
});

test('the player keeps its video untouched; only progress and popovers are restyled', () => {
  const dom = open('https://m.youtube.com/watch?v=abc');
  const sheet = css(dom);
  assert.match(sheet, /\.ytp-play-progress[^{]*\{ background: var\(--qf-cyan\)/);
  assert.doesNotMatch(sheet, /(^|[\s,])video[\s,{]/m, 'the video element is never styled');
  assert.doesNotMatch(sheet, /#player-container/, 'the player container keeps its layout');
  dom.window.close();
});

test('in-app navigation removes the skin on sign-in and restores it on return', () => {
  const dom = open('https://m.youtube.com/watch?v=abc');
  dom.window.history.pushState({}, '', '/signin');
  assert.equal(styles(dom).length, 0);
  dom.window.history.pushState({}, '', '/feed/subscriptions');
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

test('evaluating the skin again does not duplicate the style or the listeners', () => {
  const dom = open('https://m.youtube.com/');
  dom.window.eval(SOURCE);
  dom.window.eval(SOURCE);
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

test('an older style version is replaced in place', () => {
  const dom = new JSDOM('<!doctype html><html><head><style id="qf-youtube-style" data-version="3">old</style></head><body></body></html>', {
    url: 'https://m.youtube.com/', runScripts: 'outside-only'
  });
  dom.window.eval(SOURCE);
  assert.equal(styles(dom).length, 1);
  assert.equal(styles(dom)[0].getAttribute('data-version'), VERSION);
  assert.notEqual(css(dom), 'old');
  dom.window.close();
});
