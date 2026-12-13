const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// WebModel.pageToneSource: reports only whether the page under the status bar is light, so QuietFeed can draw
// a scrim behind its white clock (QF-SOCIAL-075).
const swift = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');
const open = 'pageToneSource = #"""';
const start = swift.indexOf(open) + open.length;
const SOURCE = swift.slice(start, swift.indexOf('"""#', start));

function load(bodyStyle, url = 'https://m.facebook.com/') {
  const dom = new JSDOM(`<!doctype html><html><body style="${bodyStyle}"><div id="top">x</div></body></html>`,
    { url, runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  w.document.elementFromPoint = () => w.document.getElementById('top');
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => messages.push(m) } } };
  w.eval(SOURCE);
  return { w, messages };
}

function shut(w) {
  w.setTimeout = () => 0;
  w.setInterval = () => 0;
  w.close();
}

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

test('a white page is reported as light, once', async () => {
  const { w, messages } = load('background: rgb(255, 255, 255)');
  await wait(50);
  assert.equal(JSON.stringify(messages), JSON.stringify([{ type: 'pageTone', light: true }]));
  shut(w);
});

test('a dark page is reported as not light', async () => {
  const { w, messages } = load('background: rgb(18, 18, 18)');
  await wait(50);
  assert.equal(JSON.stringify(messages), JSON.stringify([{ type: 'pageTone', light: false }]));
  shut(w);
});

test('a page with no background shows the white canvas, so it is light; nothing about content is posted', async () => {
  const { w, messages } = load('');
  await wait(50);
  assert.equal(messages.length, 1);
  assert.deepEqual(Object.keys(messages[0]).sort(), ['light', 'type']);
  assert.equal(messages[0].light, true);
  shut(w);
});

test('a page with no background that opts into a dark color scheme is not light', async () => {
  const { w, messages } = load('');
  w.document.documentElement.style.colorScheme = 'dark';
  messages.length = 0;
  w.dispatchEvent(new w.Event('pageshow'));
  await wait(600);
  assert.equal(messages.at(-1)?.light ?? false, false);
  shut(w);
});

test('insecure pages report nothing', async () => {
  const { w, messages } = load('background: #fff', 'http://example.com/');
  await wait(50);
  assert.equal(messages.length, 0);
  shut(w);
});
