const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// The YouTube Music adapter lives in WebModel.swift as a Swift multi-line string. Read it from
// there so the test checks the shipped script (QF-NATIVE-UI-001C).
function adapterSource() {
  const swift = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');
  const marker = 'static let youTubeMusicStyleSource = """\n';
  const start = swift.indexOf(marker);
  assert.notEqual(start, -1, 'youTubeMusicStyleSource not found');
  const bodyStart = start + marker.length;
  const end = swift.indexOf('\n    """', bodyStart);
  return swift.slice(bodyStart, end)
    .split('\n').map(line => line.replace(/^    /, '')).join('\n')
    .replace(/\\\(youTubeMusicStyleVersion\)/g, '2')
    .replace(/\\\\/g, '\\');
}

const SOURCE = adapterSource();

function open(url) {
  const dom = new JSDOM('<!doctype html><html><head></head><body><main>home</main></body></html>', {
    url, runScripts: 'outside-only'
  });
  dom.window.eval(SOURCE);
  return dom;
}
const styles = dom => dom.window.document.querySelectorAll('#qf-youtube-music-style');

test('the home page gets one versioned style element', () => {
  const dom = open('https://music.youtube.com/');
  assert.equal(styles(dom).length, 1);
  assert.equal(styles(dom)[0].getAttribute('data-version'), '2');
  assert.match(styles(dom)[0].textContent, /ytmusic-two-row-item-renderer/);
  dom.window.close();
});

test('the duplicate provider search is hidden on home; the guide menu and sign-in link are not', () => {
  const dom = open('https://music.youtube.com/');
  const css = styles(dom)[0].textContent;
  assert.match(css, /ytmusic-nav-bar ytmusic-search-box \{ display: none !important; \}/);
  // Rules must never hide the guide, the sign-in link, or the playback bar.
  assert.doesNotMatch(css, /guide-button|ServiceLogin|player-bar|ytmusic-player/);
  dom.window.close();
});

test('login, search, playback, and other pages are untouched', () => {
  for (const url of [
    'https://music.youtube.com/watch?v=abc',
    'https://music.youtube.com/search?q=x',
    'https://music.youtube.com/playlist?list=PL1',
    'https://accounts.google.com/ServiceLogin',
    'https://m.youtube.com/'
  ]) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

test('in-app navigation removes the style off home and restores it on return', () => {
  const dom = open('https://music.youtube.com/');
  dom.window.history.pushState({}, '', '/watch?v=abc');
  assert.equal(styles(dom).length, 0);
  dom.window.history.pushState({}, '', '/');
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

test('evaluating the adapter again does not duplicate the style or listeners', () => {
  const dom = open('https://music.youtube.com/');
  dom.window.eval(SOURCE);
  dom.window.eval(SOURCE);
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

test('the style never overrides artwork fitting or styles the mini player', () => {
  const dom = open('https://music.youtube.com/');
  const css = styles(dom)[0].textContent;
  assert.doesNotMatch(css, /object-fit/);
  assert.doesNotMatch(css, /ytmusic-player-bar/);
  dom.window.close();
});
