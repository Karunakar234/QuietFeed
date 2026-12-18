const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');

// FacebookChrome.js: QuietFeed's Facebook header and footer replace Facebook's own top bar and tab strip.
// The page reports only destination IDs, Facebook's own unread counts and whether its composer exists.
const SOURCE = '(function () {\n' + ['ClosedDialog', 'PageDraft', 'FacebookChrome'].map(bundledScript).join('\n') + '\n})();';
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const DESTINATIONS = [
  { id: 'home', title: 'Home', symbol: 'house', paths: ['/', '/home.php'] },
  { id: 'reels', title: 'Reels', symbol: 'x', paths: ['/reel', '/reels'] },
  { id: 'watch', title: 'Video', symbol: 'x', paths: ['/watch'] },
  { id: 'friends', title: 'Friends', symbol: 'x', paths: ['/friends', '/friends/requests'] },
  { id: 'groups', title: 'Groups', symbol: 'x', paths: ['/groups', '/groups/feed'] },
  { id: 'marketplace', title: 'Marketplace', symbol: 'x', paths: ['/marketplace'] },
  { id: 'notifications', title: 'Notifications', symbol: 'x', paths: ['/notifications', '/notifications.php'] },
  { id: 'messages', title: 'Messages', symbol: 'x', paths: ['/messages', '/messages/t'] },
  { id: 'profile', title: 'Profile', symbol: 'x', paths: ['/me', '/profile.php'] },
  { id: 'saved', title: 'Saved', symbol: 'bookmark', paths: ['/saved'] },
  { id: 'pages', title: 'Pages', symbol: 'flag', paths: ['/pages'] },
  { id: 'events', title: 'Events', symbol: 'calendar', paths: ['/events'] },
  { id: 'menu', title: 'Menu', symbol: 'x', paths: ['/bookmarks', '/menu'] }
];

const TABS = `
  <a href="/" aria-label="Home feed, 1,800 new">H</a>
  <a href="/friends/" aria-label="Friends, 2 new">F</a>
  <a href="/messages/" aria-label="Messages">M</a>
  <a href="/reel/" aria-label="Reels">R</a>
  <a href="/notifications/" aria-label="Notifications, 5 new">N</a>
  <a href="/marketplace/" aria-label="Marketplace">K</a>`;

function page({ tabs = TABS, url = 'https://m.facebook.com/', options = {} } = {}) {
  const body = `<div id="bar"><a id="search" href="/search/" aria-label="Search">S</a></div>
    <div id="tabs" role="navigation">${tabs}</div>
    <div id="composer"><img src="https://scontent.xx.fbcdn.net/v/p.jpg">
      <div role="button" id="mind">What's on your mind?</div><div role="button" id="photo">Photo</div></div>
    <main><article><a href="/friends/" aria-label="Friends">in a post</a></article></main>`;
  const dom = new JSDOM(`<!doctype html><html><head></head><body>${body}</body></html>`,
    { url, runScripts: 'outside-only', pretendToBeVisual: true });
  const w = dom.window;
  w.Element.prototype.getBoundingClientRect = function () {
    return { top: 0, bottom: 40, height: 40, width: w.innerWidth, left: 0, right: w.innerWidth };
  };
  w.Element.prototype.getClientRects = function () { return this.hasAttribute('hidden') ? [] : [{}]; };
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => messages.push(JSON.parse(JSON.stringify(m))) } } };
  w.__quietfeedFacebookOptions = { destinations: DESTINATIONS, replaceHeader: true, footer: true, promotion: true, ...options };
  w.eval(SOURCE);
  const $ = (id) => w.document.getElementById(id);
  const last = (type) => messages.filter((m) => m.type === type).at(-1);
  return { w, $, messages, last };
}

test('reports Facebook\'s tab destinations, Reels separate from Video, and hides its bars', async () => {
  const { w, $, last } = page();
  await wait(60);
  assert.equal(w.__quietfeedFacebookOptions, undefined, 'options are consumed, not left on the page');
  assert.deepEqual(last('facebookNavigation').ids, ['friends', 'home', 'marketplace', 'messages', 'notifications', 'reels']);
  assert.ok($('tabs').hasAttribute('data-quietfeed-facebook-tabs') || $('tabs').hasAttribute('data-quietfeed-facebook-navigation'));
  assert.ok($('bar').hasAttribute('data-quietfeed-facebook-header'), 'Facebook\'s top bar is replaced');
});

test('reads unread counts only from Facebook\'s own tab labels', async () => {
  const { last } = page();
  await wait(60);
  assert.deepEqual(last('facebookNavigation').badges, { home: 999, friends: 2, notifications: 5 });
});

test('a count change is reported again; an unchanged page is not', async () => {
  const { $, messages, last } = page();
  await wait(60);
  const before = messages.filter((m) => m.type === 'facebookNavigation').length;
  $('tabs').querySelector('[href="/notifications/"]').setAttribute('aria-label', 'Notifications');
  await wait(60);
  assert.deepEqual(last('facebookNavigation').badges, { home: 999, friends: 2 });
  const after = messages.filter((m) => m.type === 'facebookNavigation').length;
  $('tabs').setAttribute('class', 'x');
  await wait(60);
  assert.equal(messages.filter((m) => m.type === 'facebookNavigation').length, after);
  assert.equal(after, before + 1);
});

test('label-only tabs: "Video" is Video and "Reels" is Reels', async () => {
  const tabs = `<a href="/" aria-label="Home">H</a><button aria-label="Video">V</button><button aria-label="Reels">R</button>
    <a href="/friends/" aria-label="Friends">F</a><a href="/groups/" aria-label="Groups">G</a>`;
  const { last } = page({ tabs });
  await wait(60);
  assert.deepEqual(last('facebookNavigation').ids, ['friends', 'groups', 'home', 'reels', 'watch']);
});

test('the composer stays in the feed; Create presses it and the avatar comes only from Facebook\'s CDN', async () => {
  const { w, $, last } = page();
  await wait(60);
  assert.equal($('composer').hasAttribute('data-quietfeed-facebook-composer'), false);
  assert.deepEqual(last('facebookComposer'),
    { type: 'facebookComposer', available: true, avatar: 'https://scontent.xx.fbcdn.net/v/p.jpg', photos: true });
  let pressed = 0;
  $('mind').addEventListener('click', () => { pressed += 1; });
  w.__quietfeedFacebook.compose(false);
  assert.equal(pressed, 1);
});

test('a non-CDN avatar is never reported', async () => {
  const { $, last, w } = page();
  await wait(60);
  $('composer').querySelector('img').src = 'https://tracker.example.com/p.jpg';
  w.__quietfeedFacebook.refresh();
  await wait(60);
  assert.equal(last('facebookComposer').avatar, '');
});

test('press() follows Facebook\'s own link for that destination only', async () => {
  const { w, $ } = page();
  await wait(60);
  const clicks = [];
  for (const a of $('tabs').querySelectorAll('a')) a.addEventListener('click', (e) => { e.preventDefault(); clicks.push(a.getAttribute('href')); });
  w.__quietfeedFacebook.press('reels');
  w.__quietfeedFacebook.press('groups');
  assert.deepEqual(clicks, ['/reel/']);
});

test('the footer can be turned off, restoring Facebook\'s row', async () => {
  const { w, $, last } = page();
  await wait(60);
  w.__quietfeedFacebook.configure(false, true);
  await wait(60);
  assert.deepEqual(last('facebookNavigation').ids, []);
  assert.equal($('tabs').hasAttribute('data-quietfeed-facebook-navigation'), false);
});

test('installs once per document and not on other hosts', () => {
  const other = new JSDOM('<!doctype html><html><head></head><body></body></html>',
    { url: 'https://example.com/', runScripts: 'outside-only', pretendToBeVisual: true });
  other.window.webkit = { messageHandlers: { stillfeed: { postMessage() {} } } };
  other.window.__quietfeedFacebookOptions = { destinations: DESTINATIONS };
  other.window.eval(SOURCE);
  assert.equal(other.window.__quietfeedFacebook, undefined);
  const { w } = page();
  const first = w.__quietfeedFacebook;
  w.__quietfeedFacebookOptions = { destinations: DESTINATIONS };
  w.eval(SOURCE);
  assert.equal(w.__quietfeedFacebook, first);
});

test('Create rechecks the live photo action and rejects a repurposed row', async () => {
  const { w, $, last } = page();
  await wait(70);
  let clicks = 0;
  $('photo').onclick = () => { clicks++; };
  w.__quietfeedFacebook.compose(true);
  assert.equal(clicks, 1);
  $('photo').textContent = 'Delete photo';
  w.__quietfeedFacebook.compose(true);
  assert.equal(clicks, 1);
  await wait(60);
  assert.equal(last('facebookComposer').photos, false);
  $('mind').textContent = 'Share now';
  $('mind').onclick = () => { clicks++; };
  w.__quietfeedFacebook.compose(false);
  assert.equal(clicks, 1);
  await wait(60);
  assert.equal(last('facebookComposer').available, false);
});

test('Create protects active drafts and dialogs, then recovers', async () => {
  const { w, $, last } = page();
  await wait(70);
  let clicks = 0;
  $('mind').onclick = () => { clicks++; };
  const draft = w.document.createElement('textarea');
  w.document.body.append(draft);
  draft.focus();
  w.__quietfeedFacebook.compose(false);
  draft.blur();
  draft.setAttribute('role', 'dialog');
  w.__quietfeedFacebook.compose(false);
  await wait(60);
  assert.equal(last('facebookComposer').available, false);
  assert.equal(clicks, 0);
  draft.remove();
  await wait(60);
  w.__quietfeedFacebook.compose(false);
  assert.equal(clicks, 1);
});

test('feed treatment follows in-page navigation and layout changes', async () => {
  const { w } = page();
  const mode = () => w.document.documentElement.getAttribute('data-quietfeed-social-surface');
  await wait(70);
  assert.equal(mode(), 'feed');
  for (const [path, expected] of [['/reel/41', null], ['/groups/', 'groups'], ['/friends/', 'section'], ['/login/', null], ['/', 'feed']]) {
    w.history.replaceState({}, '', path);
    w.__quietfeedFacebook.refresh();
    await wait(60);
    assert.equal(mode(), expected);
  }
  w.__quietfeedFacebook.setHeaderReplaced(false);
  await wait(60);
  assert.equal(mode(), null);
});

test('translated video labels and unread counts keep their distinct destinations', async () => {
  const tabs = '<a href="/">Home</a><button aria-label="Vídeos">V</button><button aria-label="రీల్స్">R</button>' +
    '<a href="/friends/" aria-label="Amigos, 2 nuevos">F</a><a href="/notifications/" aria-label="Notifications, 7 non lues">N</a>';
  const { last } = page({ tabs });
  await wait(70);
  assert.deepEqual(last('facebookNavigation').ids, ['friends', 'home', 'notifications', 'reels', 'watch']);
  assert.deepEqual(last('facebookNavigation').badges, { friends: 2, notifications: 7 });
});

test('an open sheet blocks live links, missing routes, Search and Create even before the next frame', async () => {
  const { w, $ } = page();
  await wait(60);
  const bridge = w.__quietfeedFacebook;
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.href); };
  $('mind').onclick = () => clicks.push('composer');
  const panel = w.document.createElement('div');
  panel.setAttribute('role', 'dialog');
  w.document.body.append(panel);
  assert.equal(bridge.press('friends'), 'sheet');
  assert.equal(bridge.search(), 'sheet');
  assert.equal(bridge.compose(false), 'sheet');
  await wait(60);
  assert.equal(bridge.press('groups'), 'sheet');
  assert.deepEqual(clicks, []);
  panel.style.cssText = 'opacity:0;pointer-events:none';
  assert.equal(bridge.press('friends'), 'pressed');
  assert.equal(bridge.press('groups'), 'missing');
  assert.deepEqual(clicks, ['https://m.facebook.com/friends/']);
});

test('a blurred comment protects the page until cleared without leaking text to native reports', async () => {
  const { w, messages } = page();
  await wait(60);
  const bridge = w.__quietfeedFacebook;
  const field = w.document.createElement('input');
  field.setAttribute('aria-label', 'Write a comment');
  field.value = 'private draft fixture';
  w.document.body.append(field);
  field.focus();
  field.blur();
  assert.equal(bridge.press('saved'), 'draft');
  assert.equal(bridge.compose(true), 'draft');
  assert.equal(bridge.search(), 'draft');
  assert.equal(JSON.stringify(messages).includes(field.value), false);
  field.value = '';
  field.focus();
  assert.equal(bridge.press('groups'), 'editing');
  field.blur();
  assert.equal(bridge.press('groups'), 'missing');
});

test('a replacement tab is resolved once, and stale links cannot masquerade as Facebook routes', async () => {
  const { w, $ } = page();
  await wait(60);
  const bridge = w.__quietfeedFacebook;
  const original = $('tabs').querySelector('[href="/friends/"]');
  const replacement = original.cloneNode(true);
  const hits = [];
  original.onclick = e => { e.preventDefault(); hits.push('old'); };
  replacement.onclick = e => { e.preventDefault(); hits.push('new'); };
  original.replaceWith(replacement);
  assert.equal(bridge.press('friends'), 'pressed');
  for (const href of ['https://example.org/friends/', '/friends/someone/', '/watch/?v=42', '/profile.php?id=4']) {
    replacement.href = href;
    assert.equal(bridge.press('friends'), 'missing');
  }
  replacement.href = '/friends/';
  replacement.setAttribute('aria-disabled', 'true');
  assert.equal(bridge.press('friends'), 'missing');
  assert.deepEqual(hits, ['new']);
});

test('Search releases a repurposed header and ignores unrelated links', async () => {
  const { w, $ } = page();
  await wait(60);
  const bridge = w.__quietfeedFacebook;
  $('search').href = 'https://example.org/search/';
  assert.equal(bridge.search(), 'missing');
  assert.equal($('bar').hasAttribute('data-quietfeed-facebook-header'), false);
  $('bar').innerHTML = '<button aria-label="Search Facebook" id="find"></button>';
  let hits = 0;
  $('find').onclick = () => { hits++; };
  assert.equal(bridge.search(), 'pressed');
  $('find').setAttribute('aria-label', 'Search settings');
  assert.equal(bridge.search(), 'missing');
  assert.equal(hits, 1);
});

test('a non-editable composer prompt is not a draft, but typed text in the same control is protected', async () => {
  const { w, $ } = page();
  $('mind').setAttribute('role', 'textbox');
  $('mind').setAttribute('aria-label', "What's on your mind?");
  await wait(60);
  const bridge = w.__quietfeedFacebook;
  assert.equal(bridge.press('groups'), 'missing');
  $('mind').textContent = 'An unfinished post';
  assert.equal(bridge.press('groups'), 'draft');
  $('mind').setAttribute('contenteditable', 'true');
  $('mind').textContent = "What's on your mind?";
  assert.equal(bridge.press('groups'), 'draft');
});

test('reselect scrolls only at a section root and still protects comments and dialogs', async () => {
  const { w, $ } = page();
  await wait(60);
  const bridge = w.__quietfeedFacebook;
  let clicks = 0;
  $('tabs').onclick = e => { e.preventDefault(); clicks++; };
  for (const [path, id] of [['/', 'home'], ['/home.php?ref=bookmarks', 'home'],
    ['/marketplace/', 'marketplace'], ['/notifications.php', 'notifications'],
    ['/groups/feed/', 'groups'], ['/friends/', 'friends']]) {
    w.history.replaceState({}, '', path);
    assert.equal(bridge.press(id, true), 'scroll', path);
  }
  const draft = w.document.createElement('textarea');
  draft.value = 'comment';
  w.document.body.append(draft);
  assert.equal(bridge.press('friends', true), 'draft');
  draft.remove();
  w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog"></div>');
  assert.equal(bridge.press('friends', true), 'sheet');
  assert.equal(clicks, 0);
});

test('nested pages and shared item queries open the section instead of scrolling the item', async () => {
  const { w, $ } = page({ tabs: TABS + '<a href="/groups/">G</a><a href="/profile.php">P</a>' });
  await wait(60);
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.pathname); };
  for (const [path, id, expected] of [
    ['/marketplace/item/7/', 'marketplace', '/marketplace/'],
    ['/marketplace/?item_id=7', 'marketplace', '/marketplace/'],
    ['/friends/requests/', 'friends', '/friends/'],
    ['/groups/7/posts/3/', 'groups', '/groups/'],
    ['/profile.php?id=42', 'profile', '/profile.php'],
    ['/?story_fbid=8&id=9', 'home', '/'],
    ['/reel/5/', 'reels', '/reel/'],
    ['/share/p/123/', 'home', '/']
  ]) {
    w.history.replaceState({}, '', path);
    assert.equal(w.__quietfeedFacebook.press(id, true), 'pressed', path);
    assert.deepEqual(clicks.splice(0), [expected], path);
  }
  w.history.replaceState({}, '', '/');
  assert.equal(w.__quietfeedFacebook.press('home', false), 'pressed', 'locked item cannot reselect');
});

test('a tab reused for an item must not be pressed as a section shortcut', async () => {
  const { w, $ } = page();
  await wait(60);
  const item = $('tabs').querySelector('[href="/marketplace/"]');
  let clicks = 0;
  item.onclick = e => { e.preventDefault(); clicks++; };
  item.href = '/marketplace/?item_id=82';
  assert.equal(w.__quietfeedFacebook.press('marketplace', true), 'missing');
  assert.equal(clicks, 0);
});

function inlineSearch() {
  const ctx = page();
  const bar = ctx.$('bar');
  bar.innerHTML = '<button id="launch" aria-label="Search Facebook"></button>';
  let taps = 0;
  ctx.$('launch').onclick = () => { taps++; };
  const add = () => {
    bar.insertAdjacentHTML('beforeend', '<input type="search" aria-label="Search Facebook" id="query">');
    return ctx.$('query');
  };
  return { ...ctx, bar, add, taps: () => taps, search: () => ctx.w.__quietfeedFacebook.search() };
}

test('Facebook Search focuses a delayed field once, preserves its query and releases a removed field', async () => {
  const { w, bar, add, search, taps, messages } = inlineSearch();
  await wait(60);
  assert.equal(search(), 'pressed');
  assert.equal(search(), 'pressed');
  assert.equal(taps(), 1);
  const field = add();
  await wait(70);
  assert.equal(w.document.activeElement, field);
  field.value = 'private search fixture';
  field.setSelectionRange(2, 6);
  assert.equal(search(), 'pressed');
  assert.equal(field.value, 'private search fixture');
  assert.equal(field.selectionStart, 2);
  assert.equal(taps(), 1);
  assert.equal(JSON.stringify(messages).includes(field.value), false);
  field.remove();
  await wait(70);
  assert.ok(bar.hasAttribute('data-quietfeed-facebook-header'));
});

test('Facebook Search restores the header on blur and can reopen without an old timer hiding it', async () => {
  const { w, bar, add, search } = inlineSearch();
  await wait(60);
  search();
  const field = add();
  await wait(60);
  field.blur();
  await wait(60);
  assert.equal(search(), 'pressed');
  await wait(330);
  assert.equal(w.document.activeElement, field);
  assert.equal(bar.hasAttribute('data-quietfeed-facebook-header'), false);
  field.blur();
  await wait(370);
  assert.ok(bar.hasAttribute('data-quietfeed-facebook-header'));
});

test('Facebook Back cancels pending search focus even if the old field arrives later', async () => {
  const { w, bar, add, search } = inlineSearch();
  await wait(60);
  search();
  w.dispatchEvent(new w.PopStateEvent('popstate'));
  const field = add();
  await wait(70);
  assert.notEqual(w.document.activeElement, field);
  assert.ok(bar.hasAttribute('data-quietfeed-facebook-header'));
});

test('Facebook search results reuse their own query field and leave an unrelated reply alone', async () => {
  const { w, $ } = page({ url: 'https://m.facebook.com/search/top/?q=old' });
  $('bar').innerHTML = '<input role="searchbox" aria-label="Write a reply"><form role="search"><input type="search" id="results" value="old"></form>';
  await wait(60);
  assert.equal(w.__quietfeedFacebook.search(), 'pressed');
  assert.equal(w.document.activeElement, $('results'));
  assert.equal($('results').value, 'old');
  $('results').blur();
  $('results').disabled = true;
  assert.equal(w.__quietfeedFacebook.search(), 'unavailable');
  assert.equal(w.location.search, '?q=old');
});

test('Facebook pending Search yields to a new editor and does not recapture focus', async () => {
  const { w, search, add } = inlineSearch();
  await wait(60);
  search();
  const draft = w.document.createElement('textarea');
  w.document.body.append(draft);
  draft.focus();
  add();
  await wait(60);
  assert.equal(w.document.activeElement, draft);
  draft.blur();
  await wait(60);
  assert.equal(w.document.activeElement, w.document.body);
});

test('Facebook search results ignore stale search semantics and keep the original URL', async () => {
  const { w, $ } = page({ url: 'https://m.facebook.com/search/top/?q=old' });
  $('bar').insertAdjacentHTML('beforeend', '<span id="label">Write a comment</span><input type="search" aria-labelledby="label" id="reply">');
  await wait(60);
  assert.equal(w.__quietfeedFacebook.search(), 'unavailable');
  assert.notEqual(w.document.activeElement, $('reply'));
  assert.equal(w.location.search, '?q=old');
});

test('Facebook Search expires a launcher without a field and ignores late insertions', async () => {
  const { w, bar, add, search } = inlineSearch();
  await wait(60);
  search();
  await wait(1300);
  assert.ok(bar.hasAttribute('data-quietfeed-facebook-header'));
  const field = add();
  await wait(60);
  assert.notEqual(w.document.activeElement, field);
});

test('Facebook Search does not focus a delayed field behind a dialog or after pagehide', async () => {
  for (const event of ['dialog', 'pagehide']) {
    const { w, add, search } = inlineSearch();
    await wait(60);
    search();
    if (event === 'dialog') w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog"></div>');
    else w.dispatchEvent(new w.Event('pagehide'));
    const field = add();
    await wait(60);
    assert.notEqual(w.document.activeElement, field);
  }
});

for (const photos of [false,true]) {
  for (const change of ['lost role','disabled by style','submit button']) {
    test((photos?'Photo':'Create')+' rechecks its control after discovery: '+change,async t=>{
      const {w,$}=page();
      t.after(()=>w.close());
      const id=photos?'photo':'mind';
      if (change==='submit button') {
        const button=w.document.createElement('button');
        button.id=id;
        button.textContent=$(id).textContent;
        $(id).replaceWith(button);
      }
      await wait(80);
      const control=$(id);
      let clicks=0;
      control.onclick=e=>{e.preventDefault();clicks++;};
      if (change==='lost role') control.removeAttribute('role');
      if (change==='disabled by style') control.style.pointerEvents='none';
      if (change==='submit button') {
        const form=w.document.createElement('form');
        form.id='post';
        w.document.body.append(form);
        control.setAttribute('form','post');
      }
      assert.equal(w.__quietfeedFacebook.compose(photos),'missing');
      assert.equal(clicks,0);
    });
  }
}

test('Photo waits for a replacement label and checks its current file input',async t=>{
  const {w,$}=page();
  t.after(()=>w.close());
  await wait(80);
  const bridge=w.__quietfeedFacebook;
  $('photo').outerHTML='<label id="photo" for="upload">Photo</label><input id="upload" type="file">';
  let hits=0;
  $('upload').onclick=e=>{e.preventDefault();hits++;};
  assert.equal(bridge.compose(true),'missing');
  await wait(100);
  assert.equal(bridge.compose(true),'pressed');
  assert.equal(hits,1);
  $('upload').disabled=true;
  assert.equal(bridge.compose(true),'missing');
  assert.equal(hits,1);
});

for (const change of ['checkbox', 'detached input', 'different label target', 'non-media picker', 'disabled wrapper']) {
  test('Photo declines a changed file picker: ' + change, async t => {
    const { w, $, last } = page();
    t.after(() => w.close());
    $('photo').outerHTML = '<label id="photo" for="upload">Photo</label><div id="holder">' +
      '<input hidden id="upload" type="file" accept="image/*,video/*"></div>';
    await wait(80);
    assert.equal(last('facebookComposer').photos, true);
    let hits = 0;
    $('photo').onclick = () => { hits++; };
    if (change === 'checkbox') $('upload').type = 'checkbox';
    if (change === 'detached input') $('upload').remove();
    if (change === 'different label target') $('photo').htmlFor = 'other';
    if (change === 'non-media picker') $('upload').accept = 'application/pdf';
    if (change === 'disabled wrapper') $('holder').setAttribute('aria-disabled', 'true');
    assert.equal(w.__quietfeedFacebook.compose(true), 'missing');
    assert.equal(hits, 0);
    await wait(70);
    assert.equal(last('facebookComposer').photos, false);
  });
}

test('Photo recovers when a hidden media input is reconnected and only opens once per rapid tap pair', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  $('photo').outerHTML = '<label id="photo" for="media">Photo/video</label><input hidden id="other" type="file" accept=".heic,.jpg">';
  await wait(80);
  assert.equal(last('facebookComposer').photos, false);
  $('other').id = 'media';
  await wait(80);
  assert.equal(last('facebookComposer').photos, true);
  let hits = 0;
  $('media').onclick = e => { e.preventDefault(); hits++; };
  const bridge = w.__quietfeedFacebook;
  assert.equal(bridge.compose(true), 'pressed');
  bridge.compose(true);
  assert.equal(hits, 1);
});

test('Create and Photo ignore a retained home row on a group page and recover on Back', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  await wait(80);
  let hits = 0;
  $('composer').onclick = () => { hits++; };
  w.history.pushState({}, '', '/groups/42/');
  const bridge = w.__quietfeedFacebook;
  assert.equal(bridge.compose(false), 'missing');
  assert.equal(bridge.compose(true), 'missing');
  await wait(70);
  assert.equal(last('facebookComposer').available, false);
  assert.equal(hits, 0);
  w.history.replaceState({}, '', '/home.php?ref=bookmarks');
  w.dispatchEvent(new w.PopStateEvent('popstate'));
  await wait(80);
  assert.equal(bridge.compose(false), 'pressed');
  assert.equal(hits, 1);
});

test('Create rejects a row moved into a form editor and uses the new feed row after replacement', async t => {
  const { w, $ } = page();
  t.after(() => w.close());
  await wait(80);
  const old = $('composer');
  const fresh = old.cloneNode(true);
  const hits = [];
  old.onclick = () => hits.push('old');
  fresh.onclick = () => hits.push('new');
  old.setAttribute('contenteditable', 'true');
  assert.notEqual(w.__quietfeedFacebook.compose(false), 'pressed');
  old.replaceWith(fresh);
  await wait(80);
  assert.equal(w.__quietfeedFacebook.compose(false), 'pressed');
  assert.deepEqual(hits, ['new']);
});

test('Photo does not follow a replacement external link or click a nested composer child', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  $('photo').outerHTML = '<a id="photo" href="https://example.org/upload">Photo</a>';
  await wait(80);
  assert.equal(last('facebookComposer').photos, false);
  $('mind').append($('photo'));
  $('photo').href = '/photos/';
  await wait(80);
  assert.equal(last('facebookComposer').photos, false);
});

test('Photo ignores nested controls inside a label for a checkbox', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  $('photo').outerHTML = '<label for="toggle"><span role="button">Photo</span></label><input id="toggle" type="checkbox">';
  await wait(80);
  assert.equal(last('facebookComposer').photos, false);
  assert.equal(w.__quietfeedFacebook.compose(true), 'missing');
  assert.equal($('toggle').checked, false);
});

test('a shared post query cannot reuse a cached feed composer', async t => {
  const { w } = page();
  t.after(() => w.close());
  await wait(80);
  w.history.replaceState({}, '', '/?story_fbid=42&id=10');
  assert.equal(w.__quietfeedFacebook.compose(false), 'missing');
});

for (const overlay of ['dialog', 'editor']) {
  test('unread counts survive a temporary ' + overlay + ' and refresh on dismissal', async t => {
    const { w, $, last, messages } = page();
    t.after(() => w.close());
    await wait(80);
    const initial = last('facebookNavigation');
    const count = () => messages.filter(m => m.type === 'facebookNavigation').length;
    const before = count();
    const panel = w.document.createElement(overlay === 'dialog' ? 'div' : 'textarea');
    if (overlay === 'dialog') panel.setAttribute('role', 'dialog');
    w.document.body.append(panel);
    if (overlay === 'editor') panel.focus();
    await wait(80);
    assert.equal(count(), before);
    assert.equal(last('facebookNavigation'), initial);
    assert.equal(w.__quietfeedFacebook.press('notifications'), overlay === 'dialog' ? 'sheet' : 'editing');
    $('tabs').querySelector('[href="/notifications/"]').setAttribute('aria-label', 'Notifications, 8 unread');
    panel.remove();
    await wait(80);
    assert.equal(last('facebookNavigation').badges.notifications, 8);
    assert.equal(count(), before + 1);
  });
}

test('a replacement row behind a dialog cannot inherit the old unread counts', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  await wait(80);
  w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog" id="sheet"></div>');
  await wait(70);
  assert.equal(last('facebookNavigation').badges.notifications, 5);
  $('tabs').outerHTML = '<nav id="fresh">' + TABS.replace('5 new', '12 new') + '</nav>';
  await wait(70);
  assert.deepEqual(last('facebookNavigation').badges, {});
  $('sheet').remove();
  await wait(70);
  assert.equal(last('facebookNavigation').badges.notifications, 12);
});

test('title-only badge updates and removal reach the native bar', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  const tab = $('tabs').querySelector('[href="/notifications/"]');
  tab.removeAttribute('aria-label');
  tab.title = 'Notifications, 6 new';
  await wait(80);
  assert.equal(last('facebookNavigation').badges.notifications, 6);
  tab.title = 'Notifications, 11 unread';
  await wait(80);
  assert.equal(last('facebookNavigation').badges.notifications, 11);
  tab.removeAttribute('title');
  await wait(80);
  assert.equal(last('facebookNavigation').badges.notifications, undefined);
});

test('a faded navigation row yields its badge and tap to the live row immediately', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  await wait(80);
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push('old'); };
  $('tabs').style.cssText = 'opacity: 0; pointer-events: none';
  $('tabs').insertAdjacentHTML('afterend', '<nav id="fresh">' + TABS.replace('5 new', '18 new') + '</nav>');
  $('fresh').onclick = e => { e.preventDefault(); clicks.push('new'); };
  assert.equal(w.__quietfeedFacebook.press('notifications'), 'pressed');
  assert.deepEqual(clicks, ['new']);
  await wait(80);
  assert.equal(last('facebookNavigation').badges.notifications, 18);
});

test('an explicit refresh or disabled footer clears suspended badges', async t => {
  const { w, last } = page();
  t.after(() => w.close());
  await wait(80);
  const panel = w.document.createElement('dialog');
  panel.setAttribute('open', '');
  w.document.body.append(panel);
  await wait(70);
  assert.equal(last('facebookNavigation').badges.friends, 2);
  w.__quietfeedFacebook.refresh();
  await wait(70);
  assert.deepEqual(last('facebookNavigation').badges, {});
  panel.remove();
  await wait(70);
  assert.equal(last('facebookNavigation').badges.friends, 2);
  w.document.body.append(panel);
  await wait(70);
  w.__quietfeedFacebook.configure(false, false);
  await wait(70);
  assert.deepEqual(last('facebookNavigation').badges, {});
});

test('changing pages during editing invalidates the previous route badges', async t => {
  const { w, last } = page();
  t.after(() => w.close());
  await wait(80);
  const field = w.document.createElement('textarea');
  w.document.body.append(field);
  field.focus();
  await wait(80);
  assert.equal(last('facebookNavigation').badges.notifications, 5);
  w.history.pushState({}, '', '/friends/');
  field.className = 'new-page';
  await wait(80);
  assert.deepEqual(last('facebookNavigation').badges, {});
});

test('notification details and settings cannot shadow the list or contribute badges', async t => {
  const extras = '<a href="/notifications.php?notif_id=71" aria-label="Notifications, 91 new">Item</a>' +
    '<button aria-label="Notification settings, 8 new">Settings</button>';
  const { w, $, last } = page({ tabs: extras + TABS });
  t.after(() => w.close());
  await wait(80);
  assert.equal(last('facebookNavigation').badges.notifications, 5);
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  assert.equal(w.__quietfeedFacebook.press('notifications'), 'pressed');
  assert.deepEqual(clicks, ['N']);
  $('tabs').querySelector('[href="/notifications/"]').remove();
  await wait(80);
  assert.equal(last('facebookNavigation').ids.includes('notifications'), false);
  assert.equal(w.__quietfeedFacebook.press('notifications'), 'missing');
  assert.deepEqual(clicks, ['N']);
});

test('an item replacing the cached Notifications link yields immediately to the live tab', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  await wait(80);
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  $('tabs').querySelector('[href="/notifications/"]').href = '/notifications/#item-77';
  $('tabs').insertAdjacentHTML('beforeend', '<button role="tab" aria-label="Notifications, 3 unread">List</button>');
  assert.equal(w.__quietfeedFacebook.press('notifications'), 'pressed');
  assert.deepEqual(clicks, ['List']);
  assert.equal(last('facebookNavigation').badges.notifications, 3);
});

for (const path of ['/notifications.php?ref=bookmarks', '/notifications/']) {
  test('Back restores the Notifications list and fresh badge for ' + path, async t => {
    const { w, $, last } = page({ url: 'https://m.facebook.com' + path });
    t.after(() => w.close());
    await wait(80);
    const main = w.document.querySelector('main');
    main.innerHTML = '<a href="/notifications.php?notif_id=42" id="item">View update</a>';
    $('item').onclick = e => { e.preventDefault(); w.history.pushState({}, '', e.currentTarget.href); };
    $('item').click();
    assert.equal(w.location.search, '?notif_id=42');
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.pathname); };
    assert.equal(w.__quietfeedFacebook.press('notifications', true), 'pressed');
    assert.deepEqual(clicks, ['/notifications/']);
    const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
    w.history.back();
    await back;
    $('tabs').innerHTML = TABS.replace('5 new', '4 new');
    await wait(80);
    assert.equal(w.location.pathname + w.location.search, path);
    assert.equal(w.document.documentElement.getAttribute('data-quietfeed-social-surface'), 'section');
    assert.equal(last('facebookNavigation').badges.notifications, 4);
    assert.equal(w.__quietfeedFacebook.press('notifications', true), 'scroll');
    assert.deepEqual(clicks, ['/notifications/']);
  });
}

for (const extra of [
  '<a href="/messages/t/" aria-label="Messages, 8 new">Thread</a>',
  '<a href="/messages/?tid=42" aria-label="Messages, 8 new">Thread</a>',
  '<button aria-label="Message requests, 8 new">Requests</button>',
  '<button aria-label="Messenger settings">Settings</button>'
]) {
  test('only the inbox supplies Messages navigation and badges before ' + extra, async t => {
    const { w, $, last } = page({ url: 'https://m.facebook.com/messages/t/42/',
      tabs: extra + TABS.replace('aria-label="Messages"', 'aria-label="Messages, 2 unread"') });
    t.after(() => w.close());
    await wait(80);
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
    assert.equal(last('facebookNavigation').badges.messages, 2);
    assert.equal(w.__quietfeedFacebook.press('messages', true), 'pressed');
    assert.deepEqual(clicks, ['M']);
    w.history.replaceState({}, '', '/messages/?ref=bookmarks');
    assert.equal(w.__quietfeedFacebook.press('messages', true), 'scroll');
  });
}

for (const attrs of ['placeholder="Aa"', 'name="body"', 'aria-label="Type a message"']) {
  test('a blurred conversation reply blocks navigation until cleared for ' + attrs, async t => {
    const { w, $, messages } = page({ url: 'https://m.facebook.com/messages/t/42/' });
    t.after(() => w.close());
    await wait(80);
    const bridge = w.__quietfeedFacebook;
    $('tabs').onclick = e => e.preventDefault();
    w.document.body.insertAdjacentHTML('beforeend', '<input id="reply" ' + attrs + '>');
    const field = $('reply');
    field.focus();
    field.value = 'private unsent reply';
    field.blur();
    assert.equal(bridge.press('messages', true), 'draft');
    assert.equal(bridge.press('friends'), 'draft');
    assert.equal(bridge.search(), 'draft');
    assert.equal(bridge.compose(false), 'draft');
    assert.equal(JSON.stringify(messages).includes(field.value), false);
    field.value = '';
    assert.equal(bridge.press('messages', true), 'pressed');
  });
}

test('Messenger tab works alongside conversation search and outside a thread', async t => {
  const { w, $ } = page({ url: 'https://m.facebook.com/messages/t/42/',
    tabs: TABS.replace('<a href="/messages/" aria-label="Messages">M</a>', '<button aria-label="Messenger, 4 new messages">Inbox</button>') });
  t.after(() => w.close());
  await wait(80);
  let clicks = 0;
  $('tabs').onclick = e => { e.preventDefault(); clicks++; };
  w.document.body.insertAdjacentHTML('beforeend', '<form role="search"><input placeholder="Aa" value="search"></form>');
  assert.equal(w.__quietfeedFacebook.press('messages'), 'pressed');
  w.history.replaceState({}, '', '/');
  w.document.body.insertAdjacentHTML('beforeend', '<input name="body" value="unrelated">');
  assert.equal(w.__quietfeedFacebook.press('messages'), 'pressed');
  assert.equal(clicks, 2);
});

for (const extra of [
  '<a href="/friends/requests/" aria-label="Friend requests, 8 new">Requests</a>',
  '<a href="/friends/?filter=suggestions" aria-label="Friends, 9 new">Suggestions</a>',
  '<button aria-label="Friend requests, 8 new">Requests</button>',
  '<button aria-label="Friends except acquaintances">Audience</button>'
]) {
  test('Friends tab ignores secondary controls including ' + extra, async t => {
    const { w, $, last } = page({ tabs: extra + TABS, url: 'https://m.facebook.com/friends/requests/' });
    t.after(() => w.close());
    await wait(80);
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
    assert.equal(last('facebookNavigation').badges.friends, 2);
    assert.equal(w.__quietfeedFacebook.press('friends', true), 'pressed');
    assert.deepEqual(clicks, ['F']);
    $('tabs').querySelector('[href="/friends/"]').remove();
    assert.equal(w.__quietfeedFacebook.press('friends'), 'missing');
    assert.equal(last('facebookNavigation').ids.includes('friends'), false);
    assert.deepEqual(clicks, ['F']);
  });
}

test('Friends reports explicit pending counts and clears them without counting suggestions', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  const tab = $('tabs').querySelector('[href="/friends/"]');
  for (const [label, count] of [['Friends, 3 friend requests', 3], ['Friends, 1 pending request', 1],
    ['Friends, 0 friend requests', undefined], ['Friends, 12 new suggestions', undefined],
    ['Friends, 4 new friend requests', 4], ['Friends', undefined]]) {
    tab.setAttribute('aria-label', label);
    await wait(80);
    assert.equal(last('facebookNavigation').badges.friends, count, label);
  }
});

test('a reused Friends link yields to the new tab before the next frame', async t => {
  const { w, $, last } = page();
  t.after(() => w.close());
  await wait(80);
  $('tabs').querySelector('[href="/friends/"]').href = '/friends/requests/';
  $('tabs').insertAdjacentHTML('beforeend', '<button role="tab" aria-label="Friends, 6 friend requests">Friends</button>');
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  assert.equal(w.__quietfeedFacebook.press('friends'), 'pressed');
  assert.deepEqual(clicks, ['Friends']);
  assert.equal(last('facebookNavigation').badges.friends, 6);
});

test('Back from a friend profile restores the requests page and rechecks the profile shortcut', async t => {
  const { w, $, last } = page({ url: 'https://m.facebook.com/friends/requests/',
    tabs: TABS + '<a href="/profile.php?sk=photos">Photos</a><a href="/me/">Me</a>' });
  t.after(() => w.close());
  await wait(80);
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  w.history.pushState({}, '', '/profile.php?id=77');
  assert.equal(w.__quietfeedFacebook.press('profile', true), 'pressed');
  assert.deepEqual(clicks, ['Me']);
  const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
  w.history.back();
  await back;
  $('tabs').innerHTML = TABS.replace('2 new', '1 new');
  await wait(80);
  assert.equal(w.location.pathname, '/friends/requests/');
  assert.equal(last('facebookNavigation').badges.friends, 1);
  assert.equal(w.__quietfeedFacebook.press('friends', true), 'pressed');
  assert.deepEqual(clicks, ['Me', 'F']);
});

const GROUPS_FEED = '<a href="/groups/feed/?ref=bookmarks" aria-label="Groups, 3 new posts">Feed</a>';
for (const secondary of [
  '<a href="/groups/?group_id=9" aria-label="Groups, 7 new">Group</a>',
  '<a href="/groups/feed/?story_fbid=12" aria-label="Groups, 8 new">Post</a>',
  '<button aria-label="Group settings">Settings</button>',
  '<button aria-label="Groups you may like">Discover</button>'
]) {
  test('Groups opens the feed even after ' + secondary, async t => {
    const { w, $, last } = page({ tabs: secondary + TABS + GROUPS_FEED,
      url: 'https://m.facebook.com/groups/9/posts/12/' });
    t.after(() => w.close());
    await wait(80);
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
    assert.equal(last('facebookNavigation').badges.groups, 3);
    assert.equal(w.__quietfeedFacebook.press('groups', true), 'pressed');
    assert.deepEqual(clicks, ['Feed']);
    $('tabs').lastElementChild.remove();
    assert.equal(w.__quietfeedFacebook.press('groups'), 'missing');
    assert.equal(last('facebookNavigation').ids.includes('groups'), false);
    assert.deepEqual(clicks, ['Feed']);
  });
}

test('Groups switches immediately when its cached link becomes a filtered feed', async t => {
  const { w, $, last } = page({ tabs: TABS + GROUPS_FEED });
  t.after(() => w.close());
  await wait(80);
  $('tabs').lastElementChild.href = '/groups/feed/?sorting_setting=CHRONOLOGICAL';
  $('tabs').insertAdjacentHTML('beforeend', '<button role="tab" aria-label="Groups feed, 5 unread posts">New feed</button>');
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  assert.equal(w.__quietfeedFacebook.press('groups'), 'pressed');
  assert.deepEqual(clicks, ['New feed']);
  assert.equal(last('facebookNavigation').badges.groups, 5);
});

for (const path of ['/groups/', '/groups/feed/?ref=bookmarks']) {
  test('Back from a group post restores tab reselect and badge on ' + path, async t => {
    const { w, $, last } = page({ tabs: TABS + GROUPS_FEED, url: 'https://m.facebook.com' + path });
    t.after(() => w.close());
    await wait(80);
    const bridge = w.__quietfeedFacebook;
    const article = w.document.querySelector('article');
    article.innerHTML = '<a id="post" href="/groups/9/posts/12/">Open post</a><textarea id="reply"></textarea>';
    $('post').onclick = e => { e.preventDefault(); w.history.pushState({}, '', e.currentTarget.href); };
    $('post').click();
    assert.equal(w.location.pathname, '/groups/9/posts/12/');
    $('reply').value = 'unfinished comment';
    assert.equal(bridge.press('groups', true), 'draft');
    $('reply').value = '';
    const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
    w.history.back();
    await back;
    $('tabs').innerHTML = TABS + GROUPS_FEED.replace('3 new', '1 new');
    await wait(80);
    assert.equal(w.location.pathname + w.location.search, path);
    assert.equal(last('facebookNavigation').badges.groups, 1);
    assert.equal(bridge.press('groups', true), 'scroll');
  });
}

function feedFixture(t) {
  const ctx = page();
  const { w } = ctx;
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = `
    <section aria-label="Stories">
      <a id="story" href="/stories/12/"><img id="storyPhoto" alt="Story"></a>
      <div id="createStory" role="button" aria-label="Create story"></div>
    </section>
    <div role="feed"><div role="article" id="post">
      <video id="media"></video>
      <button id="like" aria-label="Like" aria-pressed="false"></button>
      <div id="comment" role="button" aria-label="Comment"></div>
      <button id="share" aria-label="Share"></button>
      <button id="other" aria-label="Like this Page"></button>
      <div role="menu"><button id="menuShare" aria-label="Share"></button></div>
      <div role="listitem"><button id="commentLike" aria-label="Like"></button></div>
      <a href="/stories/34/" id="sharedStory">Shared link</a>
      <article id="nested"><button id="replyLike" aria-label="Like"></button></article>
    </div></div>
    <div role="dialog"><article id="modal"><button id="modalLike" aria-label="Like"></button></article></div>`;
  return { ...ctx, css: id => w.getComputedStyle(ctx.$(id)) };
}

test('feed cards separate top-level posts without clipping video or styling dialogs', async t => {
  const { w, css } = feedFixture(t);
  await wait(80);
  assert.equal(css('post').marginBlock, '12px');
  assert.equal(css('post').borderRadius, '18px');
  assert.notEqual(css('post').overflow, 'hidden');
  assert.notEqual(css('media').objectFit, 'cover');
  for (const id of ['nested', 'modal']) assert.notEqual(css(id).marginBlock, '12px');
  w.document.querySelector('[role="feed"]').insertAdjacentHTML('beforeend', '<article id="later"></article>');
  assert.equal(css('later').marginBlock, '12px');
});

test('Stories styling follows the feed and preserves original story taps', async t => {
  const { w, $, css } = feedFixture(t);
  await wait(80);
  for (const id of ['story', 'createStory']) assert.equal(css(id).borderRadius, '16px');
  assert.equal(css('storyPhoto').borderRadius, 'inherit');
  assert.notEqual(css('sharedStory').borderRadius, '16px');
  let taps = 0;
  $('story').onclick = event => { event.preventDefault(); taps++; };
  $('storyPhoto').click();
  assert.equal(taps, 1);
  w.history.replaceState({}, '', '/reel/7/');
  w.__quietfeedFacebook.refresh();
  await wait(80);
  assert.notEqual(css('story').borderRadius, '16px');
  assert.notEqual(css('post').marginBlock, '12px');
});

test('reaction pills keep provider handlers, selected state and unrelated controls intact', async t => {
  const { w, $, css } = feedFixture(t);
  await wait(80);
  for (const id of ['like', 'comment', 'share']) assert.equal(css(id).minHeight, '44px');
  for (const id of ['other', 'replyLike', 'modalLike', 'menuShare', 'commentLike']) assert.notEqual(css(id).minHeight, '44px');
  const before = css('like').boxShadow;
  $('like').onclick = () => $('like').setAttribute('aria-pressed', 'true');
  $('like').click();
  assert.notEqual(css('like').boxShadow, before);
  w.__quietfeedFacebook.setHeaderReplaced(false);
  await wait(80);
  assert.notEqual(css('like').minHeight, '44px');
  assert.equal($('like').getAttribute('aria-pressed'), 'true');
});

const marketResults = 'https://m.facebook.com/marketplace/search/?query=chair&maxPrice=80';
for (const secondary of [
  '<a href="/marketplace/?item_id=9" aria-label="Marketplace, 8 new">Item</a>',
  '<a href="/marketplace/?category=home">Category</a>',
  '<button aria-label="Marketplace filters">Filters</button>',
  '<button aria-label="Marketplace settings">Settings</button>'
]) {
  test('Marketplace tab skips secondary controls before the root ' + secondary, async t => {
    const { w, $, last } = page({ url: marketResults, tabs: secondary + TABS });
    t.after(() => w.close());
    await wait(80);
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
    assert.equal(last('facebookNavigation').badges.marketplace, undefined);
    assert.equal(w.__quietfeedFacebook.press('marketplace', true), 'pressed');
    assert.deepEqual(clicks, ['K']);
    $('tabs').lastElementChild.remove();
    assert.equal(w.__quietfeedFacebook.press('marketplace'), 'missing');
    assert.deepEqual(clicks, ['K']);
  });
}

test('Marketplace search focuses the local field without submitting or losing filters', async t => {
  const { w, $, messages } = page({ url: marketResults });
  t.after(() => w.close());
  $('search').remove();
  w.document.querySelector('main').innerHTML = `
    <input type="search" aria-label="Search Facebook">
    <form action="/marketplace/search/"><input id="query" aria-label="Search Marketplace" value="chair">
    <input name="maxPrice" value="80"></form>`;
  await wait(80);
  let submits = 0;
  $('query').form.onsubmit = e => { e.preventDefault(); submits++; };
  $('query').setSelectionRange(1, 3);
  const bridge = w.__quietfeedFacebook;
  assert.equal(bridge.search(), 'pressed');
  assert.equal(w.document.activeElement, $('query'));
  assert.equal(bridge.search(), 'pressed');
  assert.equal($('query').selectionStart, 1);
  assert.equal($('query').selectionEnd, 3);
  assert.equal($('query').value, 'chair');
  assert.equal(submits, 0);
  assert.equal(w.location.href, marketResults);
  assert.equal(JSON.stringify(messages).includes('chair'), false);
});

test('Marketplace results protect seller drafts and reject a field reused for replies', async t => {
  const { w, $ } = page({ url: marketResults });
  t.after(() => w.close());
  $('search').remove();
  w.document.querySelector('main').innerHTML =
    '<form action="/marketplace/search/"><input id="reply" type="search" aria-label="Send a message" value="unsent"></form>';
  await wait(80);
  assert.equal(w.__quietfeedFacebook.search(), 'draft');
  $('reply').value = '';
  assert.equal(w.__quietfeedFacebook.search(), 'unavailable');
  assert.notEqual(w.document.activeElement, $('reply'));
});

test('Marketplace cards and filter pills follow Back without touching seller controls', async t => {
  const { w, $ } = page({ url: marketResults });
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = `
    <div role="group" aria-label="Filters"><button id="price" aria-pressed="false">Under $80</button></div>
    <a id="listing" href="/marketplace/item/9/"><img alt="Chair">$55</a>
    <button id="seller" aria-pressed="false">Contact seller</button>
    <div role="dialog"><a id="modalItem" href="/marketplace/item/7/">Other item</a></div>`;
  const css = id => w.getComputedStyle($(id));
  await wait(80);
  assert.equal(css('listing').borderRadius, '16px');
  assert.notEqual(css('modalItem').borderRadius, '16px');
  assert.notEqual(css('seller').minHeight, '44px');
  assert.equal(css('price').minHeight, '44px');
  const before = css('price').boxShadow;
  $('price').onclick = () => $('price').setAttribute('aria-pressed', 'true');
  $('price').click();
  assert.notEqual(css('price').boxShadow, before);
  $('listing').onclick = e => { e.preventDefault(); w.history.pushState({}, '', e.currentTarget.href); };
  $('listing').click();
  w.__quietfeedFacebook.refresh();
  await wait(80);
  assert.equal(w.location.pathname, '/marketplace/item/9/');
  assert.notEqual(css('listing').borderRadius, '16px');
  const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
  w.history.back();
  await back;
  await wait(80);
  assert.equal(w.location.href, marketResults);
  assert.equal(css('listing').borderRadius, '16px');
  assert.equal($('price').getAttribute('aria-pressed'), 'true');
});

test('Marketplace Search uses a local launcher and never submits a filter form', async t => {
  const { w, $ } = page({ url: marketResults });
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = `
    <form><button aria-label="Search Marketplace">Apply</button></form>
    <button id="launch" aria-label="Search Marketplace">Search</button>`;
  let opens = 0;
  $('launch').onclick = () => opens++;
  await wait(80);
  assert.equal(w.__quietfeedFacebook.search(), 'pressed');
  assert.equal(opens, 1);
  $('launch').disabled = true;
  assert.equal(w.__quietfeedFacebook.search(), 'unavailable');
  assert.equal(w.location.href, marketResults);
});

const WATCH_TAB = '<a href="/watch/?ref=bookmarks" aria-label="Video, 3 new">Watch feed</a>';
for (const secondary of [
  '<a href="/watch/?video_id=22" aria-label="Video, 8 new">Clip</a>',
  '<button aria-label="Video settings">Settings</button>',
  '<button aria-label="Watch later">Save</button>',
  '<button aria-label="Video quality">HD</button>'
]) {
  test('Watch feed skips player actions and individual videos before ' + secondary, async t => {
    const { w, $, last } = page({ url: 'https://m.facebook.com/watch/?v=42', tabs: secondary + TABS + WATCH_TAB });
    t.after(() => w.close());
    await wait(80);
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
    assert.equal(last('facebookNavigation').badges.watch, 3);
    assert.equal(w.__quietfeedFacebook.press('watch', true), 'pressed');
    assert.deepEqual(clicks, ['Watch feed']);
    $('tabs').lastElementChild.remove();
    assert.equal(w.__quietfeedFacebook.press('watch'), 'missing');
    assert.deepEqual(clicks, ['Watch feed']);
  });
}

test('native iPhone video fullscreen blocks navigation and restores the live Watch tab on exit', async t => {
  const { w, $, last } = page({ url: 'https://m.facebook.com/watch/', tabs: TABS + WATCH_TAB });
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = '<video id="player"></video>';
  await wait(80);
  const bridge = w.__quietfeedFacebook;
  $('player').dispatchEvent(new w.Event('webkitbeginfullscreen'));
  assert.equal(bridge.press('watch', true), 'sheet');
  assert.equal(bridge.search(), 'sheet');
  assert.equal(bridge.compose(false), 'sheet');
  $('tabs').innerHTML = TABS + WATCH_TAB.replace('3 new', '4 new');
  await wait(80);
  assert.deepEqual(last('facebookNavigation').ids, []);
  $('player').dispatchEvent(new w.Event('webkitendfullscreen'));
  await wait(80);
  assert.equal(last('facebookNavigation').badges.watch, 4);
  assert.equal(bridge.press('watch', true), 'scroll');
});

test('Back from an individual Watch video restores feed reselect without opening Reels', async t => {
  const { w, $ } = page({ url: 'https://m.facebook.com/watch/?ref=bookmarks', tabs: TABS + WATCH_TAB });
  t.after(() => w.close());
  await wait(80);
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  w.history.pushState({}, '', '/watch/?v=49');
  assert.equal(w.__quietfeedFacebook.press('watch', true), 'pressed');
  const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
  w.history.back();
  await back;
  await wait(80);
  assert.equal(w.__quietfeedFacebook.press('watch', true), 'scroll');
  assert.deepEqual(clicks, ['Watch feed']);
});

for (const [id, shortcut, secondary] of [
  ['menu', '/bookmarks/', '<button aria-label="Menu settings">Settings</button>'],
  ['menu', '/menu/', '<a href="/bookmarks/?section=privacy">Privacy</a>'],
  ['saved', '/saved/?ref=bookmarks', '<a href="/saved/?collection_id=8">Collection</a>'],
  ['saved', '/saved/', '<a href="/saved/#posts">Posts</a>']
]) {
  test(id + ' shortcut skips ' + secondary, async t => {
    const { w, $, last } = page({ tabs: secondary + TABS + '<a href="' + shortcut + '">Root</a>' });
    t.after(() => w.close());
    await wait(80);
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
    assert.equal(w.__quietfeedFacebook.press(id), 'pressed');
    assert.deepEqual(clicks, ['Root']);
    $('tabs').lastElementChild.remove();
    assert.equal(w.__quietfeedFacebook.press(id), 'missing');
    assert.equal(last('facebookNavigation').ids.includes(id), false);
  });
}

test('Saved collection cards keep their own links and Back returns to the Saved root', async t => {
  const { w, $, messages } = page({ url: 'https://m.facebook.com/saved/', tabs: TABS + '<a href="/saved/">Saved</a>' });
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = `
    <a id="collection" href="/saved/?collection_id=87">Private collection</a>
    <div role="dialog"><a id="inside" href="/saved/collection/87/">Choose collection</a></div>`;
  await wait(80);
  assert.equal(w.getComputedStyle($('collection')).borderRadius, '16px');
  assert.notEqual(w.getComputedStyle($('inside')).borderRadius, '16px');
  $('inside').parentElement.remove();
  $('collection').onclick = e => { e.preventDefault(); w.history.pushState({}, '', e.currentTarget.href); };
  $('collection').click();
  assert.equal(w.location.search, '?collection_id=87');
  let taps = 0;
  $('tabs').onclick = e => { e.preventDefault(); taps++; };
  assert.equal(w.__quietfeedFacebook.press('saved', true), 'pressed');
  assert.equal(taps, 1);
  const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
  w.history.back();
  await back;
  await wait(80);
  assert.equal(w.__quietfeedFacebook.press('saved', true), 'scroll');
  assert.equal(taps, 1);
  assert.equal(JSON.stringify(messages).includes('Private collection'), false);
});

test('Menu highlights Saved shortcuts without styling account actions or leaving styles on Home', async t => {
  const { w, $ } = page({ url: 'https://m.facebook.com/bookmarks/' });
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = '<a id="saved" href="/saved/">Saved</a><a id="account" href="/settings/">Settings</a>';
  await wait(80);
  assert.equal(w.getComputedStyle($('saved')).borderRadius, '16px');
  assert.notEqual(w.getComputedStyle($('account')).borderRadius, '16px');
  w.history.replaceState({}, '', '/');
  w.__quietfeedFacebook.refresh();
  await wait(80);
  assert.notEqual(w.getComputedStyle($('saved')).borderRadius, '16px');
});

// Phase 17: Pages and Events. Individual pages, events and filtered lists never stand in for the shortcut.
const PAGES_ROOT = '<a href="/pages/?ref=bookmarks" aria-label="Pages">P</a>';
const EVENTS_ROOT = '<a href="/events/" aria-label="Events, 2 new invitations">E</a>';
for (const [id, root, secondary] of [
  ['pages', PAGES_ROOT, '<a href="/pages/?category=invites" aria-label="Pages, 4 new">Invites</a>'],
  ['pages', PAGES_ROOT, '<a href="/pages/Shop/123/" aria-label="Pages">Shop</a>'],
  ['pages', PAGES_ROOT, '<button aria-label="Pages you may like">Suggested</button>'],
  ['pages', PAGES_ROOT, '<button aria-label="Create Page">New</button>'],
  ['events', EVENTS_ROOT, '<a href="/events/123456/" aria-label="Events, 3 new">Event</a>'],
  ['events', EVENTS_ROOT, '<a href="/events/?event_id=5" aria-label="Events">Detail</a>'],
  ['events', EVENTS_ROOT, '<a href="/events/calendar/" aria-label="Events">Calendar</a>'],
  ['events', EVENTS_ROOT, '<button aria-label="Create event">New</button>'],
  ['events', EVENTS_ROOT, '<button aria-label="Events near you">Nearby</button>'],
  ['events', EVENTS_ROOT, '<div role="button" aria-label="Going">Going</div>']
]) {
  test(`${id} shortcut skips ${secondary}`, async t => {
    const { w, $, last } = page({ tabs: secondary + TABS + root, url: 'https://m.facebook.com/events/123456/' });
    t.after(() => w.close());
    await wait(80);
    const clicks = [];
    $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
    const report = last('facebookNavigation');
    assert.equal(report.ids.includes(id), true);
    assert.equal(report.badges.pages, undefined);
    assert.equal(report.badges.events, id === 'events' ? 2 : undefined);
    assert.equal(w.__quietfeedFacebook.press(id, true), 'pressed');
    assert.deepEqual(clicks, [id === 'pages' ? 'P' : 'E']);
    $('tabs').lastElementChild.remove();
    assert.equal(w.__quietfeedFacebook.press(id), 'missing');
    assert.equal(last('facebookNavigation').ids.includes(id), false);
    assert.deepEqual(clicks, [id === 'pages' ? 'P' : 'E']);
  });
}

test('labelled Pages and Events buttons report their own counts only', async t => {
  const { w, $, last } = page({ tabs: TABS +
    '<button role="tab" aria-label="Pages, 3 new notifications">P</button><button role="tab" aria-label="Events, 1 new invite">E</button>' });
  t.after(() => w.close());
  await wait(80);
  const report = last('facebookNavigation');
  assert.equal(report.badges.pages, 3);
  assert.equal(report.badges.events, 1);
  const clicks = [];
  $('tabs').onclick = e => clicks.push(e.target.textContent);
  assert.equal(w.__quietfeedFacebook.press('events'), 'pressed');
  assert.equal(w.__quietfeedFacebook.press('pages'), 'pressed');
  assert.deepEqual(clicks, ['E', 'P']);
});

test('Events yields immediately when its cached link becomes an individual event or is replaced', async t => {
  const { w, $ } = page({ tabs: TABS + EVENTS_ROOT });
  t.after(() => w.close());
  await wait(80);
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  const cached = $('tabs').lastElementChild;
  cached.href = '/events/987/';
  assert.equal(w.__quietfeedFacebook.press('events'), 'missing');
  $('tabs').insertAdjacentHTML('beforeend', '<button role="tab" aria-label="Events">Fresh</button>');
  assert.equal(w.__quietfeedFacebook.press('events'), 'pressed');
  cached.remove();
  $('tabs').lastElementChild.replaceWith(Object.assign(w.document.createElement('a'),
    { href: '/events/?ref=bookmarks', textContent: 'Replaced' }));
  assert.equal(w.__quietfeedFacebook.press('events'), 'pressed');
  assert.deepEqual(clicks, ['Fresh', 'Replaced']);
});

test('event cards keep RSVP and calendar controls, protect discussion drafts and restore on Back', async t => {
  const list = 'https://m.facebook.com/events/?ref=bookmarks';
  const { w, $ } = page({ tabs: TABS + EVENTS_ROOT, url: list });
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = `
    <a id="card" href="/events/123456/"><img alt="">Concert</a>
    <a id="abs" href="https://m.facebook.com/events/42/">Meetup</a>
    <a id="calendar" href="/events/calendar/">Calendar</a>
    <div role="button" id="going" aria-label="Going" aria-pressed="false">Going</div>
    <div role="dialog"><a id="modalEvent" href="/events/7/">Other</a></div>`;
  const css = id => w.getComputedStyle($(id));
  await wait(80);
  const bridge = w.__quietfeedFacebook;
  assert.equal(w.document.documentElement.getAttribute('data-quietfeed-social-surface'), 'events');
  assert.equal(css('card').borderRadius, '16px');
  assert.equal(css('abs').borderRadius, '16px');
  assert.notEqual(css('calendar').borderRadius, '16px');
  assert.notEqual(css('going').borderRadius, '16px');
  assert.notEqual(css('modalEvent').borderRadius, '16px');
  assert.equal(bridge.press('events', true), 'sheet');
  $('modalEvent').parentElement.remove();
  assert.equal(bridge.press('events', true), 'scroll');
  let rsvp = 0;
  $('going').onclick = () => { rsvp++; $('going').setAttribute('aria-pressed', 'true'); };
  $('card').onclick = e => { e.preventDefault(); w.history.pushState({}, '', e.currentTarget.href); };
  $('card').click();
  bridge.refresh();
  await wait(80);
  assert.equal(w.location.pathname, '/events/123456/');
  assert.equal(w.document.documentElement.getAttribute('data-quietfeed-social-surface'), 'section');
  assert.notEqual(css('card').borderRadius, '16px');
  $('going').click();
  assert.equal(rsvp, 1);
  w.document.querySelector('main').insertAdjacentHTML('beforeend', '<textarea id="post"></textarea>');
  $('post').value = 'see you there';
  assert.equal(bridge.press('events', true), 'draft');
  $('post').remove();
  // An individual event never counts as the Events root: the shortcut opens the list instead of scrolling.
  const clicks = [];
  $('tabs').onclick = e => { e.preventDefault(); clicks.push(e.target.textContent); };
  assert.equal(bridge.press('events', true), 'pressed');
  assert.deepEqual(clicks, ['E']);
  const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
  w.history.back();
  await back;
  await wait(80);
  assert.equal(w.location.href, list);
  assert.equal(css('card').borderRadius, '16px');
  assert.equal($('going').getAttribute('aria-pressed'), 'true');
  assert.equal(bridge.press('events', true), 'scroll');
});

test('Pages cards space top-level items, keep Follow controls and ignore individual pages', async t => {
  const { w, $ } = page({ tabs: TABS + PAGES_ROOT, url: 'https://m.facebook.com/pages/' });
  t.after(() => w.close());
  w.document.querySelector('main').innerHTML = `
    <div role="list"><div role="listitem" id="item"><a id="open" href="/Shop/">Shop</a>
      <div role="listitem" id="nested">Inner</div>
      <button id="follow" aria-pressed="false">Follow</button></div></div>
    <div role="dialog"><div role="listitem" id="modalItem">Invite</div></div>`;
  const css = id => w.getComputedStyle($(id));
  await wait(80);
  const bridge = w.__quietfeedFacebook;
  assert.equal(w.document.documentElement.getAttribute('data-quietfeed-social-surface'), 'pages');
  assert.equal(css('item').borderRadius, '16px');
  assert.match(css('item').getPropertyValue('margin-block'), /^8px/);
  assert.notEqual(css('nested').borderRadius, '16px');
  assert.notEqual(css('follow').borderRadius, '16px');
  assert.notEqual(css('modalItem').borderRadius, '16px');
  $('modalItem').parentElement.remove();
  assert.equal(bridge.press('pages', true), 'scroll');
  let follows = 0;
  $('follow').onclick = () => { follows++; $('follow').setAttribute('aria-pressed', 'true'); };
  $('follow').click();
  assert.equal(follows, 1);
  // A filtered management view or an individual page is styled as a section and never scrolls as the root.
  for (const path of ['/pages/?category=your_pages', '/pages/Shop/123/']) {
    w.history.pushState({}, '', path);
    bridge.refresh();
    await wait(80);
    assert.equal(w.document.documentElement.getAttribute('data-quietfeed-social-surface'), path.includes('?') ? 'pages' : 'section');
    $('tabs').onclick = e => e.preventDefault();
    assert.equal(bridge.press('pages', true), 'pressed');
  }
  assert.notEqual(css('item').borderRadius, '16px');
  const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
  w.history.go(-2);
  await back;
  await wait(80);
  assert.equal(w.location.pathname + w.location.search, '/pages/');
  assert.equal(css('item').borderRadius, '16px');
  assert.equal($('follow').getAttribute('aria-pressed'), 'true');
  assert.equal(bridge.press('pages', true), 'scroll');
});

// Reference design: dark tokens only under Facebook's own Dark mode, compact actions, Groups cards and chips.
test('dark card tokens follow Facebook\'s own Dark mode and never apply to its light theme', async t => {
  const { w, css } = feedFixture(t);
  const html = w.document.documentElement;
  w.document.body.style.color = 'rgb(228, 230, 235)';
  w.__quietfeedFacebook.refresh();
  await wait(80);
  assert.equal(html.getAttribute('data-quietfeed-facebook-tone'), 'dark');
  assert.equal(css('post').backgroundColor, 'rgb(23, 30, 39)');
  assert.equal(w.getComputedStyle(html).backgroundColor, 'rgb(9, 15, 22)');
  assert.notEqual(css('modal').backgroundColor, 'rgb(23, 30, 39)');
  assert.notEqual(css('nested').backgroundColor, 'rgb(23, 30, 39)');
  // Facebook switched back to its light theme: its dark text must never sit on a dark card.
  w.document.body.style.color = 'rgb(5, 5, 5)';
  w.__quietfeedFacebook.refresh();
  await wait(80);
  assert.equal(html.getAttribute('data-quietfeed-facebook-tone'), 'light');
  assert.notEqual(css('post').backgroundColor, 'rgb(23, 30, 39)');
  assert.equal(css('post').borderRadius, '18px');
  w.document.body.style.color = 'rgb(228, 230, 235)';
  w.__quietfeedFacebook.setHeaderReplaced(false);
  await wait(80);
  assert.equal(html.hasAttribute('data-quietfeed-facebook-tone'), false);
  assert.notEqual(css('post').backgroundColor, 'rgb(23, 30, 39)');
});

test('post actions are compact text buttons with 44 pt targets and a cyan selected state', async t => {
  const { $, css } = feedFixture(t);
  await wait(80);
  for (const id of ['like', 'comment', 'share']) {
    assert.equal(css(id).minHeight, '44px');
    assert.match(css(id).backgroundColor, /^(?:transparent|rgba\(0, 0, 0, 0\))$/);
    assert.equal(css(id).borderRadius, '12px');
  }
  $('like').setAttribute('aria-pressed', 'true');
  assert.match(css('like').boxShadow, /rgba\(10, ?186, ?204/);
  assert.notEqual(css('replyLike').borderRadius, '12px');
});

function groupsPage(t, url = 'https://m.facebook.com/groups/feed/') {
  const ctx = page({ url });
  t.after(() => ctx.w.close());
  ctx.w.document.querySelector('main').innerHTML = `
    <div role="tablist" id="filters">
      <a id="feedLink" href="/groups/feed/?ref=bookmarks">Feed</a>
      <a id="joinsLink" href="/groups/joins/?ref=bookmarks">Your groups</a>
      <a id="filtered" href="/groups/discover/?category=sports">Sports</a>
      <div role="button" id="discoverPeople">Discover people</div>
      <div role="button" id="discover">Discover</div>
    </div>
    <article id="groupPost"><a href="/groups/joins/">In a post</a><div role="button">Discover</div>
      <button id="groupLike" aria-label="Like"></button></article>`;
  const clicks = [];
  ctx.w.document.addEventListener('click', e => {
    if (e.target.closest('a')) e.preventDefault();
    clicks.push(e.target.id);
  });
  return { ...ctx, clicks, css: id => ctx.w.getComputedStyle(ctx.$(id)) };
}

test('Groups pages use the feed card design without touching group controls', async t => {
  const { w, css } = groupsPage(t);
  await wait(80);
  assert.equal(w.document.documentElement.getAttribute('data-quietfeed-social-surface'), 'groups');
  assert.equal(css('groupPost').borderRadius, '18px');
  assert.equal(css('groupLike').minHeight, '44px');
  assert.notEqual(css('discover').borderRadius, '18px');
});

test('Groups chips press Facebook\'s own exact controls and scroll on the current view', async t => {
  const { w, $, clicks } = groupsPage(t);
  await wait(80);
  const bridge = w.__quietfeedFacebook;
  assert.equal(bridge.groupsFilter('feed'), 'scroll');
  assert.equal(bridge.groupsFilter('joins'), 'pressed');
  assert.equal(bridge.groupsFilter('discover'), 'pressed');
  assert.deepEqual(clicks, ['joinsLink', 'discover']);
  assert.equal(bridge.groupsFilter('bogus'), 'unavailable');
  // A replaced control is found again; a filtered or post link never stands in for the chip.
  $('discover').replaceWith(Object.assign(w.document.createElement('button'), { id: 'fresh', textContent: 'Discover groups' }));
  assert.equal(bridge.groupsFilter('discover'), 'pressed');
  $('fresh').remove();
  $('joinsLink').remove();
  assert.equal(bridge.groupsFilter('discover'), 'missing');
  assert.equal(bridge.groupsFilter('joins'), 'missing');
  assert.deepEqual(clicks, ['joinsLink', 'discover', 'fresh']);
});

test('Groups chips protect drafts and panels, and Back restores the Feed chip', async t => {
  const { w, $, clicks } = groupsPage(t, 'https://m.facebook.com/groups/');
  await wait(80);
  const bridge = w.__quietfeedFacebook;
  assert.equal(bridge.groupsFilter('feed'), 'scroll');
  w.document.querySelector('main').insertAdjacentHTML('beforeend', '<textarea id="draft"></textarea>');
  $('draft').value = 'unsent group post';
  assert.equal(bridge.groupsFilter('joins'), 'draft');
  $('draft').remove();
  w.document.body.insertAdjacentHTML('beforeend', '<div role="dialog" id="sheet">Members</div>');
  assert.equal(bridge.groupsFilter('joins'), 'sheet');
  $('sheet').remove();
  assert.deepEqual(clicks, []);
  $('joinsLink').addEventListener('click', e => w.history.pushState({}, '', e.currentTarget.href));
  assert.equal(bridge.groupsFilter('joins'), 'pressed');
  assert.equal(w.location.pathname, '/groups/joins/');
  assert.equal(bridge.groupsFilter('joins'), 'scroll');
  const back = new Promise(resolve => w.addEventListener('popstate', resolve, { once: true }));
  w.history.back();
  await back;
  await wait(80);
  assert.equal(w.location.pathname, '/groups/');
  assert.equal(bridge.groupsFilter('feed'), 'scroll');
  // Outside Groups the bridge never presses a look-alike "Feed" control.
  w.history.pushState({}, '', '/friends/');
  assert.equal(bridge.groupsFilter('feed'), 'missing');
});

// Live m.facebook.com markup (iPhone 17 simulator, 2026-12-18): role="tab" items with position suffixes,
// a data-theme-color screen, [data-tracking-duration-id] post units in a vscroller and labelled story tiles.
const LIVE_TABS = `<div role="tablist" id="strip">
  <div role="tab" id="tHome" aria-label="Home feed, 1,800 new, 1 of 6">H</div>
  <div role="tab" id="tFriends" aria-label="Friends, 2 of 6">F</div>
  <div role="tab" id="tMessages" aria-label="Messages, 3 of 6">M</div>
  <div role="tab" id="tReels" aria-label="Reels, 100 new, 4 of 6">R</div>
  <div role="tab" id="tAlerts" aria-label="Notifications, 1 new, 5 of 6">N</div>
  <div role="tab" id="tMarket" aria-label="Marketplace, 88 new, 6 of 6">K</div></div>`;

function livePage(t, theme = '#242526') {
  const ctx = page({ tabs: '' });
  t.after(() => ctx.w.close());
  ctx.w.document.body.innerHTML = `<div data-type="container" data-mcomponent="MScreen" data-theme-color="${theme}">
    <div data-type="vscroller" data-mcomponent="MContainer" id="list">
      ${LIVE_TABS}
      <div id="composerRow"><div role="button" id="mind" aria-label="What's on your mind? Create a post on Facebook">What's on your mind?</div>
        <div role="button" id="photo" aria-label="Photo">Photo</div></div>
      <div id="stories"><div><div role="button" id="create">Create story</div></div>
        <div><div role="button" id="s1" aria-label="View Test Person's story. 1 unseen story"></div></div>
        <div><div role="button" id="s2" aria-label="View Other Person's story"></div></div></div>
      <div data-tracking-duration-id="1" id="post1"><div role="button" id="like" aria-label="Like"></div>
        <div data-tracking-duration-id="2" id="inner"></div></div>
      <div data-tracking-duration-id="3" id="post2"></div>
    </div></div>
    <div role="button" id="outsideStory" aria-label="View Test Person's story"></div>`;
  // As measured live: the screen and list are page-tall; everything else keeps the harness's 40 pt rows.
  const rect = ctx.w.Element.prototype.getBoundingClientRect;
  ctx.w.Element.prototype.getBoundingClientRect = function () {
    const r = rect.call(this);
    return this.hasAttribute('data-type') ? { ...r, height: 6579, bottom: 6579 } : r;
  };
  return { ...ctx, css: id => ctx.w.getComputedStyle(ctx.$(id)) };
}

test('live tab strip with position suffixes is hidden and reports Facebook\'s own badges', async t => {
  const { w, $, last } = livePage(t);
  await wait(80);
  const report = last('facebookNavigation');
  assert.deepEqual(report.ids, ['friends', 'home', 'marketplace', 'messages', 'notifications', 'reels']);
  assert.deepEqual(report.badges, { home: 999, marketplace: 88, notifications: 1, reels: 100 });
  assert.equal($('strip').hasAttribute('data-quietfeed-facebook-tabs'), true);
  assert.equal(w.getComputedStyle($('strip')).display, 'none');
  const clicks = [];
  $('strip').onclick = e => clicks.push(e.target.id);
  assert.equal(w.__quietfeedFacebook.press('friends'), 'pressed');
  assert.equal(w.__quietfeedFacebook.press('notifications'), 'pressed');
  assert.deepEqual(clicks, ['tFriends', 'tAlerts']);
  // Position suffixes are removed only from the end: secondary controls stay unrecognized.
  $('strip').insertAdjacentHTML('afterbegin', '<div role="tab" aria-label="Groups you may like, 1 of 6">G</div>');
  await wait(80);
  assert.equal(last('facebookNavigation').ids.includes('groups'), false);
});

test('live posts become full-width dark cards only under Facebook Dark mode', async t => {
  const { w, $, css } = livePage(t);
  await wait(80);
  const html = w.document.documentElement;
  assert.equal(html.getAttribute('data-quietfeed-facebook-tone'), 'dark');
  for (const id of ['post1', 'post2']) {
    assert.equal(css(id).backgroundColor, 'rgb(23, 30, 39)');
    assert.equal(css(id).borderRadius, '18px');
    assert.match(css(id).getPropertyValue('margin-block'), /^6px/);
    assert.notEqual(css(id).overflow, 'hidden');
  }
  assert.notEqual(css('inner').borderRadius, '18px');
  assert.equal(css('like').minHeight, '44px');
  assert.equal(css('mind').borderRadius, '999px');
  // Facebook's light theme: corners stay, the dark surface does not.
  w.document.querySelector('[data-theme-color]').setAttribute('data-theme-color', '#FFFFFF');
  await wait(80);
  assert.equal(html.getAttribute('data-quietfeed-facebook-tone'), 'light');
  assert.notEqual(css('post1').backgroundColor, 'rgb(23, 30, 39)');
  assert.equal(css('post1').borderRadius, '18px');
  assert.equal(css('mind').borderRadius, '999px');
});

test('story tiles get rounded cards and a cyan ring only for Facebook\'s unseen stories', async t => {
  const { w, $, css, messages } = livePage(t);
  await wait(80);
  assert.equal($('s1').getAttribute('data-quietfeed-story'), 'unseen');
  assert.equal($('s2').getAttribute('data-quietfeed-story'), '');
  assert.equal($('create').getAttribute('data-quietfeed-story'), '');
  assert.equal($('outsideStory').hasAttribute('data-quietfeed-story'), false, 'only inside the feed list row');
  for (const id of ['s1', 's2', 'create']) assert.equal(css(id).borderRadius, '16px');
  assert.match(css('s1').outline, /2px/);
  assert.doesNotMatch(css('s2').outline, /2px/);
  assert.equal($('s1').hasAttribute('data-quietfeed-story-positioned'), false, 'a static tile keeps its layout');
  $('s1').style.position = 'relative';
  await wait(80);
  assert.equal($('s1').hasAttribute('data-quietfeed-story-positioned'), true);
  let taps = 0;
  $('s1').onclick = () => taps++;
  $('s1').click();
  assert.equal(taps, 1);
  assert.equal(JSON.stringify(messages).includes('Test Person'), false);
  // Leaving the feed removes every marker.
  w.history.pushState({}, '', '/reel/7/');
  w.__quietfeedFacebook.refresh();
  await wait(80);
  assert.equal(w.document.querySelectorAll('[data-quietfeed-story],[data-quietfeed-story-positioned]').length, 0);
});

test('rounded feed rows align with posts and preserve Stories scrolling and search', async t => {
  const { w, $, css } = livePage(t);
  Object.defineProperty(w, 'innerWidth', {value: 393, configurable: true});
  $('stories').style.cssText = 'width:393px; overflow-x:auto';
  w.document.body.insertAdjacentHTML('afterbegin', '<header><input type="search" id="query"></header>');
  w.eval('(function(options){' + bundledScript('RoundedContent') + '})')({id:'facebook',host:'m.facebook.com'});
  await wait(100);
  await new Promise(resolve => w.requestAnimationFrame(resolve));
  assert.equal(css('query').borderRadius, '999px');
  assert.equal(css('composerRow').borderRadius, '22px');
  assert.equal(css('composerRow').marginInline, '12px');
  assert.equal(css('stories').clipPath, 'inset(0 round 22px)');
  assert.equal(css('stories').overflowX, 'auto');
  assert.equal($('stories').style.getPropertyValue('--qf-post-scale'), String(369/393));
  assert.equal(w.document.querySelectorAll('[data-qf-feed-row]').length, 2);
  for (const id of ['create','s1','photo','mind']) {
    let taps = 0;
    $(id).onclick = () => taps++;
    $(id).click();
    assert.equal(taps, 1);
  }
  $('stories').replaceChildren();
  await wait(100);
  await new Promise(resolve => w.requestAnimationFrame(resolve));
  assert.equal($('stories').hasAttribute('data-qf-feed-row'), false);
  assert.equal($('stories').hasAttribute('data-qf-fixed-post'), false);
});
