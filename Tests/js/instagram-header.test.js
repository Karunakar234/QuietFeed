const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// WebModel.instagramUnifiedHeaderSource: Instagram's chevron, + and heart move into QuietFeed's capsule,
// and Instagram's own top row is hidden only once all three are found in one compact row.
const swift = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');
const start = swift.indexOf('instagramUnifiedHeaderSource = #"""') + 'instagramUnifiedHeaderSource = #"""'.length;
const SOURCE = swift.slice(start, swift.indexOf('"""#', start));

// Closing jsdom removes the DOM, which wakes the script's observer after the window is gone; stop its timers first.
function shut(w) {
  w.requestAnimationFrame = () => 0;
  w.setTimeout = () => 0;
  w.close();
}

function load(bar, footer = '') {
  const dom = new JSDOM(`<!doctype html><html><head></head><body>${bar}${footer}
    <main><button id="like"><svg aria-label="Like"></svg></button></main></body></html>`,
  { url: 'https://www.instagram.com/', runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  w.Element.prototype.getClientRects = function () { return [{}]; };
  w.Element.prototype.getBoundingClientRect = function () {
    if (this.id === 'bar') return { top: 0, height: 60, width: w.innerWidth };
    if (this.id === 'tabs' || this.id === 'tabs-row') return { top: w.innerHeight - 50, bottom: w.innerHeight, height: 50, width: w.innerWidth };
    if (this.id === 'suggested') return { top: w.innerHeight - 100, bottom: w.innerHeight - 60, height: 40, width: 40 };
    if (this.closest('#tabs')) return { top: w.innerHeight - 45, bottom: w.innerHeight - 5, height: 40, width: 40 };
    if (this.closest('main')) return { top: 400, height: 40, width: 40 };
    return { top: 10, height: 40, width: 40 };
  };
  const clicked = [];
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => messages.push(m) } } };
  for (const el of w.document.querySelectorAll('a[id], [role="button"][id], button[id]')) {
    el.addEventListener('click', (e) => { e.preventDefault(); clicked.push(el.id); });
  }
  w.eval(SOURCE);
  return { w, clicked, messages, bar: w.document.getElementById('bar'), tabs: w.document.getElementById('tabs') };
}

const chevron = '<div><a href="/" id="logo"><svg aria-label="Instagram"></svg></a>'
  + '<div role="button" id="chev"><svg aria-label="Down chevron icon"></svg></div></div>';
const actions = '<div><a href="/create/select/" id="plus"><svg aria-label="New post"></svg></a>'
  + '<a href="/notifications/" id="heart"><svg aria-label="Notifications"></svg></a></div>';

test('Instagram: the top row is hidden; chevron and heart press the page controls', () => {
  const { w, clicked, bar } = load(`<div id="bar">${chevron}${actions}</div>`);
  assert.ok(bar.hasAttribute('data-quietfeed-instagram-header'));
  for (const kind of ['accountMenu', 'activity']) assert.equal(w.__quietfeedInstagramHeader.press(kind), true);
  assert.equal(clicked.join(','), 'chev,heart');
  shut(w);
});

test('Instagram: + presses Instagram\'s own + (touch-style) so its Post / Reel / Story menu opens', async () => {
  const { w, bar } = load(`<div id="bar">${chevron}${actions}</div>`);
  const events = [];
  for (const name of ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click']) {
    w.document.getElementById('plus').addEventListener(name, () => events.push(name));
  }
  // Instagram's menu renders outside the row.
  w.document.getElementById('plus').addEventListener('click', () => {
    w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog" id="menu">Post Reel Story</div>');
  });
  assert.equal(w.__quietfeedInstagramHeader.press('create'), true);
  await new Promise(r => setTimeout(r, 500));
  assert.equal(events.join(','), 'pointerdown,mousedown,pointerup,mouseup,click');
  // The menu opened, so Instagram's row stays hidden.
  assert.ok(bar.hasAttribute('data-quietfeed-instagram-header'));
  shut(w);
});

test('Instagram: if no menu opens, + shows Instagram\'s own row for a real tap', async () => {
  const { w, bar } = load(`<div id="bar">${chevron}${actions}</div>`);
  assert.equal(w.__quietfeedInstagramHeader.press('create'), true);
  await new Promise(r => setTimeout(r, 500));
  assert.ok(!bar.hasAttribute('data-quietfeed-instagram-header'));
  shut(w);
});

test('Instagram: with one account (no chevron) Create and Activity still replace the row', () => {
  const { w, bar, messages } = load(`<div id="bar"><div><svg aria-label="Instagram"></svg></div>${actions}</div>`);
  assert.ok(bar.hasAttribute('data-quietfeed-instagram-header'));
  assert.equal(JSON.stringify(messages.pop().header), JSON.stringify(['activity', 'create']));
  assert.equal(w.__quietfeedInstagramHeader.press('accountMenu'), false);
  shut(w);
});

test('Instagram: a missing control leaves the website row visible', () => {
  const { w, bar } = load(`<div id="bar">${chevron}</div>`);
  assert.ok(!bar.hasAttribute('data-quietfeed-instagram-header'));
  assert.equal(w.__quietfeedInstagramHeader.press('create'), false);
  shut(w);
});

// Instagram's mobile bottom bar (shape as on instagram.com): Home, Explore, Reels, New post, Messages, Profile.
const tabs = (reels = true) => `<a href="/suggested.person/" id="suggested"><img alt="suggested.person's profile picture"></a>
<div id="tabs"><div id="tabs-row">
  <a href="/" id="t-home"><svg aria-label="Home"></svg></a>
  <a href="/explore/" id="t-explore"><svg aria-label="Search &amp; Explore"></svg></a>
  ${reels ? '<a href="/reels/" id="t-reels"><svg aria-label="Reels"></svg></a>' : ''}
  <a href="/direct/inbox/" id="t-direct"><svg aria-label="Direct"></svg></a>
  <a href="/some.person/" id="t-profile"><img alt="some.person's profile picture" src="https://scontent.cdninstagram.com/v/p.jpg"></a>
</div></div>`;

test('Instagram: the bottom bar is hidden, its tabs are reported by id and pressed in place', () => {
  const { w, clicked, messages, tabs: row } = load(`<div id="bar">${chevron}${actions}</div>`, tabs());
  // The outer fixed box is hidden, not only the inner row, so no empty strip is left.
  assert.ok(row.hasAttribute('data-quietfeed-instagram-nav'));
  const nav = messages.filter(m => m.type === 'instagramNavigation').pop();
  assert.equal(JSON.stringify(nav.ids), JSON.stringify(['direct', 'explore', 'home', 'profile', 'reels']));
  // Only ids leave the page: no usernames, routes or labels.
  assert.ok(!JSON.stringify(messages).includes('some.person'));
  // Profile comes from the tab bar, never from a feed suggestion near the bottom.
  for (const id of ['home', 'explore', 'reels', 'direct', 'profile']) assert.equal(w.__quietfeedInstagramHeader.press(id), true);
  assert.deepEqual(clicked, ['t-home', 't-explore', 't-reels', 't-direct', 't-profile']);
  shut(w);
});

test('Instagram: tabs inside the hidden bar stay recognised (no re-show loop)', async () => {
  const { w, messages, tabs: row } = load(`<div id="bar">${chevron}${actions}</div>`, tabs());
  // Hidden rows have no client rects; the bridge must keep its marker anyway.
  w.Element.prototype.getClientRects = function () { return this.closest('[data-quietfeed-instagram-nav]') ? [] : [{}]; };
  w.document.getElementById('t-home').setAttribute('aria-label', 'Home feed');
  await new Promise(r => setTimeout(r, 400));
  assert.ok(row.hasAttribute('data-quietfeed-instagram-nav'));
  assert.equal(messages.filter(m => m.type === 'instagramNavigation').length, 1);
  shut(w);
});

test('Instagram: without Home and two other tabs the site bar stays', () => {
  const { w, messages } = load(`<div id="bar">${chevron}${actions}</div>`,
    '<div id="tabs"><a href="/" id="t-home"><svg aria-label="Home"></svg></a></div>');
  assert.ok(!w.document.getElementById('tabs').hasAttribute('data-quietfeed-instagram-nav'));
  assert.equal(messages.filter(m => m.type === 'instagramNavigation').pop().ids.length, 0);
  shut(w);
});

test('Instagram: the profile picture is reported for the footer', () => {
  const { w, messages } = load(`<div id="bar">${chevron}${actions}</div>`, tabs());
  assert.equal(messages.filter(m => m.type === 'instagramNavigation').pop().avatar, 'https://scontent.cdninstagram.com/v/p.jpg');
  shut(w);
});

test('Instagram: a second copy of the top row or tab bar is hidden too', async () => {
  const { w } = load(`<div id="bar">${chevron}${actions}</div>`, tabs());
  const d = w.document;
  // Instagram re-draws both rows while the hidden originals stay connected.
  d.body.insertAdjacentHTML('beforeend', `<div id="bar2"><div><a href="#" id="plus2"><svg aria-label="New post"></svg></a>
    <a href="/notifications/" id="heart2"><svg aria-label="Notifications"></svg></a></div></div>
    <div id="tabs2"><a href="/" id="h2"></a><a href="/explore/" id="e2"></a><a href="/direct/inbox/" id="d2"></a></div>`);
  const rect = w.Element.prototype.getBoundingClientRect;
  w.Element.prototype.getBoundingClientRect = function () {
    if (this.id === 'bar2') return { top: 0, bottom: 60, height: 60, width: w.innerWidth };
    if (this.closest('#bar2')) return { top: 10, bottom: 34, height: 24, width: 24 };
    if (this.id === 'tabs2') return { top: w.innerHeight - 50, bottom: w.innerHeight, height: 50, width: w.innerWidth };
    if (this.closest('#tabs2')) return { top: w.innerHeight - 45, bottom: w.innerHeight - 5, height: 40, width: 40 };
    return rect.call(this);
  };
  await new Promise(r => setTimeout(r, 400));
  assert.ok(d.getElementById('bar2').hasAttribute('data-quietfeed-instagram-header'));
  assert.ok(d.getElementById('tabs2').hasAttribute('data-quietfeed-instagram-nav'));
  shut(w);
});
