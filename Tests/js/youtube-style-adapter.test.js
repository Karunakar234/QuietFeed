const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { adapterSource, layoutViolations } = require('./skin-rules');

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

// QF-OBSIDIAN-SKIN-003 allows exactly these layout changes; everything else stays YouTube's.
const ALLOWED_LAYOUT = {
  'ytm-pivot-bar-renderer': ['display'],
  // QF-OBSIDIAN-SKIN-005: symbol-only logo; the signed-out pill (sign-in moves to the account panel).
  'ytm-mobile-topbar-renderer ytm-home-logo': ['width', 'overflow'],
  '.mobile-topbar-header-sign-in-button': ['display'],
  // Search results and related videos (media-item cards) get the same inset as the feed.
  'ytm-media-item': ['margin', 'max-width'],
  'ytm-media-item .media-item-thumbnail-container': ['overflow'],
  'ytm-rich-item-renderer': ['margin', 'max-width'],
  'ytm-rich-item-renderer yt-lockup-view-model, ytm-rich-item-renderer .ytLockupViewModelHost, ytm-rich-item-renderer yt-thumbnail-view-model': ['max-width'],
  'ytm-rich-item-renderer yt-thumbnail-view-model, ytm-rich-item-renderer .ytLockupViewModelContentImage': ['overflow']
};

test('layout changes are limited to the allowlist', () => {
  const dom = open('https://m.youtube.com/');
  assert.deepEqual(layoutViolations(css(dom), ALLOWED_LAYOUT), []);
  dom.window.close();
});

test('the header is restyled in place; the provider bottom bar gives way to QuietFeed\'s navigation', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytm-pivot-bar-renderer \{ display: none !important; \}/);
  // The signed-out pill is hidden only because the account panel's Sign In opens YouTube's sign-in route.
  assert.match(sheet, /\.mobile-topbar-header-sign-in-button \{ display: none !important; \}/);
  assert.match(sheet, /ytm-mobile-topbar-renderer ytm-home-logo \{ width: 42px !important; overflow: hidden !important; \}/);
  assert.match(sheet, /ytm-mobile-topbar-renderer, header\.mobile-topbar-header \{ background: var\(--qf-bg\)/, 'one continuous background');
  dom.window.close();
});

test('chips are glass pills and the selected chip uses the QuietFeed cyan', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /\.ytChipShapeChip \{ background: var\(--qf-chip\)[^}]*border: 1px solid var\(--qf-border\)[^}]*border-radius: var\(--qf-radius-pill\)/);
  assert.match(sheet, /\.ytChipShapeChip\.ytChipShapeActive \{ background: var\(--qf-cyan\) !important; color: var\(--qf-bg\)/);
  dom.window.close();
});

test('feed cards are inset 12pt with rounded, bordered thumbnails; video fit is untouched', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytm-rich-item-renderer \{ margin: 0 12px 18px !important; max-width: calc\(100% - 24px\) !important; \}/);
  assert.match(sheet, /yt-thumbnail-view-model[^{]*\{ border-radius: var\(--qf-radius\)/);
  assert.doesNotMatch(sheet, /object-fit|aspect-ratio/);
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

// ytm-bottom-sheet-renderer also wraps each result's ⋮ button (captured on the simulator), so the skin
// styles only the open sheet's container; styling the wrapper drew a bubble behind every ⋮.
test('the inline ⋮ wrapper is never styled as a sheet', () => {
  const dom = open('https://m.youtube.com/results?search_query=x');
  assert.doesNotMatch(css(dom), /ytm-bottom-sheet-renderer[^{]*\{/);
  assert.match(css(dom), /\.ytSpecBottomSheetLayoutContainer \{ background: var\(--qf-sheet\)/);
  dom.window.close();
});
