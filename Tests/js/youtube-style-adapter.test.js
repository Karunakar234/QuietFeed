const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// The adapter lives in WebModel.swift as a Swift multi-line string (the same pattern as the other
// WKUserScript sources). Read it from there so the test checks the shipped script.
function adapterSource() {
  const swift = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');
  const marker = 'static let youTubeStyleSource = """\n';
  const start = swift.indexOf(marker);
  assert.notEqual(start, -1, 'youTubeStyleSource not found');
  const bodyStart = start + marker.length;
  const end = swift.indexOf('\n    """', bodyStart);
  return swift.slice(bodyStart, end)
    .split('\n').map(line => line.replace(/^    /, '')).join('\n')
    .replace(/\\\(youTubeStyleVersion\)/g, '3')
    .replace(/\\\\/g, '\\');
}

const SOURCE = adapterSource();

function open(url) {
  const dom = new JSDOM('<!doctype html><html><head></head><body><main>page</main></body></html>', {
    url, runScripts: 'outside-only'
  });
  dom.window.eval(SOURCE);
  return dom;
}
const styles = dom => dom.window.document.querySelectorAll('#qf-youtube-style');

test('feed and watch pages get one versioned style element', () => {
  for (const url of ['https://m.youtube.com/', 'https://m.youtube.com/watch?v=abc', 'https://www.youtube.com/results?search_query=x']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 1, url);
    assert.equal(styles(dom)[0].getAttribute('data-version'), '3');
    assert.match(styles(dom)[0].textContent, /border-radius/);
    dom.window.close();
  }
});

test('feed cards use the tighter 14pt gap and sections use a 4pt gap', () => {
  const dom = open('https://m.youtube.com/');
  const css = styles(dom)[0].textContent;
  assert.match(css, /ytm-rich-item-renderer[^}]*margin: 0 12px 14px/);
  assert.match(css, /ytm-rich-section-renderer \{ margin: 0 0 4px; \}/);
  dom.window.close();
});

test('sign-in, account, and consent pages are left untouched', () => {
  for (const url of [
    'https://accounts.google.com/ServiceLogin',
    'https://m.youtube.com/signin?next=/',
    'https://consent.youtube.com/m?continue=x',
    'https://m.youtube.com/accounts/logout',
    'https://m.youtube.com/channel/UC123'
  ]) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

test('other hosts never receive the YouTube style', () => {
  for (const url of ['https://music.youtube.com/', 'https://example.com/watch', 'https://youtube.example.org/']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

test('in-app navigation removes the style outside scope and restores it on return', () => {
  const dom = open('https://m.youtube.com/watch?v=abc');
  assert.equal(styles(dom).length, 1);
  dom.window.history.pushState({}, '', '/signin');
  assert.equal(styles(dom).length, 0, 'sign-in page must not keep the style');
  dom.window.history.pushState({}, '', '/watch?v=def');
  assert.equal(styles(dom).length, 1, 'returning to watch restores the style');
  dom.window.close();
});

test('evaluating the adapter again does not duplicate the style or the listeners', () => {
  const dom = open('https://m.youtube.com/');
  dom.window.eval(SOURCE);
  dom.window.eval(SOURCE);
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

// QF-NATIVE-UI-001B2: the player rule targets the container measured on a watch page
// (#player-container-id, 402x226 at full width). It must never change how the video is fitted,
// so the original aspect ratio is preserved.
test('the watch-page player rule targets the measured container and keeps the video fit', () => {
  const dom = open('https://m.youtube.com/watch?v=abc');
  const style = dom.window.document.getElementById('qf-youtube-style').textContent;
  const playerRule = style.split('\n').find(line => line.indexOf('#player-container-id') !== -1);
  assert.ok(playerRule, 'player rule present');
  assert.match(playerRule, /margin: 0 12px/);
  assert.match(playerRule, /border-radius: 16px/);
  assert.doesNotMatch(style, /object-fit/, 'the video fit must not be overridden');
  assert.doesNotMatch(style, /#player-container[,\s{]/, 'only the measured container is targeted');
  dom.window.close();
});
