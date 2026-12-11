// QF-012: the autohide_top/bottom scroll handler retries finding the site's bars while none exist
// (pages often build their navigation late). Each retry forces layout reads (elementFromPoint,
// getComputedStyle, getBoundingClientRect), so the retry must not run on every scroll event.
const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

const URL = 'https://www.netflix.com/browse';

function scrollPage(html = '') {
  const counts = { scans: 0 };
  let y = 0;
  const page = load({
    url: URL, html, rules: defaultRules('netflix'),
    beforeBoot: w => {
      // jsdom has no layout; count each bar scan by its first probe and report the body.
      Object.defineProperty(w, 'scrollY', { get: () => y, configurable: true });
      w.document.elementFromPoint = (x, py) => {
        if (x === w.innerWidth * 0.15) counts.scans++;
        return w.document.body;
      };
    }
  });
  page.counts = counts;
  page.scrollTo = value => { y = value; page.document.dispatchEvent(new page.window.Event('scroll')); };
  return page;
}

test('QF-012: with no pinned bar, a long downward scroll does not rescan on every event', async () => {
  const page = scrollPage();
  try {
    for (let i = 1; i <= 40; i++) page.scrollTo(100 + i * 20); // continuous downward scroll
    // Before the fix this was one scan per event past the 30 pt threshold (~39).
    assert.ok(page.counts.scans <= 2, `scans: ${page.counts.scans}`);
  } finally { page.close(); }
});

test('QF-012: a bar created later is still found once the retry interval passes', async () => {
  const page = scrollPage();
  try {
    for (let i = 1; i <= 5; i++) page.scrollTo(100 + i * 20);
    const header = page.document.createElement('header');
    header.getBoundingClientRect = () => ({ top: 0, bottom: 50, height: 50, left: 0, right: 400, width: 400 });
    page.document.body.append(header);
    await tick(600);
    page.scrollTo(400);
    assert.equal(header.style.getPropertyValue('translate'), '0 -110%');
  } finally { page.close(); }
});

test('QF-012: scrolling back up to the top shows the bar again', async () => {
  const page = scrollPage();
  try {
    const header = page.document.createElement('header');
    header.getBoundingClientRect = () => ({ top: 0, bottom: 50, height: 50, left: 0, right: 400, width: 400 });
    page.document.body.append(header);
    for (let i = 1; i <= 5; i++) page.scrollTo(100 + i * 20);
    assert.equal(header.style.getPropertyValue('translate'), '0 -110%');
    page.scrollTo(10);
    assert.equal(header.style.getPropertyValue('translate'), '');
  } finally { page.close(); }
});
