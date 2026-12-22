// QF-244: live suggestions read from the provider's own search box, using the shipped script.
// Fixtures mirror markup captured from the live sites on 2026-12-21 (headless Chrome, iPhone UA, signed out).
const test = require('node:test');
const assert = require('node:assert/strict');
const {JSDOM} = require('jsdom');
const {bundledScript} = require('./bundled-script');

const script = bundledScript('ClosedDialog') + '\n' + bundledScript('PageDraft') + '\n' + bundledScript('ProviderSuggestions');
function page(html, url) {
  const {window} = new JSDOM(html, {runScripts: 'outside-only', url});
  window.HTMLElement.prototype.getBoundingClientRect = () => ({width: 200, height: 40, left: 0, right: 200, top: 0, bottom: 40});
  return window;
}
const suggest = (w, host, q, id = 'r1') =>
  w.eval('(async function(expectedHost,query,requestID){' + script + '})')(host, q, id).then(r => JSON.parse(JSON.stringify(r)));

// YouTube Music: the box fetches only once "Initiate search" has set [opened].
function musicPage(rows) {
  const w = page('<ytmusic-nav-bar><ytmusic-search-box role="search"><button aria-label="Initiate search"></button>' +
    '<input id="input" role="combobox" aria-controls="suggestion-list"><div id="suggestion-list" role="listbox"></div>' +
    '</ytmusic-search-box></ytmusic-nav-bar>', 'https://music.youtube.com/');
  const box = w.document.querySelector('ytmusic-search-box'), field = box.querySelector('input');
  let opens = 0;
  box.querySelector('button').onclick = () => { opens++; box.setAttribute('opened', ''); };
  field.addEventListener('input', () => setTimeout(() => {
    if (!box.hasAttribute('opened')) return;
    box.querySelector('[role="listbox"]').innerHTML = '<ytmusic-search-suggestions-section>' + rows(field.value).map(([raw, extra = '']) => [raw.replaceAll('&', '&amp;').replaceAll('"', '&quot;'), extra]).map(([text, extra]) =>
      `<ytmusic-search-suggestion><div role="option" aria-label="${text}"><yt-formatted-string title="${text}"><span class="bold">${field.value}</span></yt-formatted-string></div>${extra}</ytmusic-search-suggestion>`).join('') +
      '</ytmusic-search-suggestions-section>';
  }, 20));
  return {w, field, opens: () => opens};
}

test('YouTube Music returns provider rows in order, marking account history, without submitting', async () => {
  const {w, field, opens} = musicPage(q => [[`${q} songs`, '<button aria-label="Remove suggestion"></button>'],
    [`${q} hits 2026`], [`${q.toUpperCase()} SONGS`]]);
  const reply = await suggest(w, 'music.youtube.com', 'telugu');
  assert.equal(opens(), 1);
  assert.equal(field.value, 'telugu');
  // An already open box is not toggled again.
  await suggest(w, 'music.youtube.com', 'telugu s', 'r2');
  assert.equal(opens(), 1);
  assert.equal(reply.status, 'live');
  assert.deepEqual(reply.items, [{text: 'telugu songs', history: true}, {text: 'telugu hits 2026', history: false}]);
});

test('Unicode queries in Telugu and Hindi pass through unchanged', async () => {
  const {w, field} = musicPage(q => [[`${q} పాటలు`]]);
  const reply = await suggest(w, 'music.youtube.com', 'తెలుగు & "हिंदी"');
  assert.equal(field.value, 'తెలుగు & "हिंदी"');
  assert.deepEqual(reply.items.map(i => i.text), ['తెలుగు & "हिंदी" పాటలు']);
});

test('a newer request makes the older one stale', async () => {
  const {w} = musicPage(q => [[`${q}!`]]);
  const first = suggest(w, 'music.youtube.com', 'tel', 'a');
  const second = suggest(w, 'music.youtube.com', 'telugu', 'b');
  assert.equal((await first).status, 'stale');
  assert.deepEqual((await second).items.map(i => i.text), ['telugu!']);
});

test('m.youtube.com opens its yt-searchbox header once, then reads listbox options', async () => {
  const w = page('<ytm-mobile-topbar-renderer><header class="mobile-topbar-header">' +
    '<button class="icon-button topbar-button-search-button" aria-label="Search YouTube"></button>' +
    '<yt-searchbox role="search"><form action="/results"><input name="search_query" role="combobox" type="text"></form>' +
    '<button aria-label="Search" title="Search YouTube"></button><div role="listbox"></div></yt-searchbox></header></ytm-mobile-topbar-renderer>',
    'https://m.youtube.com/');
  const header = w.document.querySelector('header'), field = w.document.querySelector('input');
  let opened = 0;
  w.document.querySelector('form').onsubmit = () => assert.fail('submitted');
  w.document.querySelector('.topbar-button-search-button').onclick = () => { opened++; header.dataset.mode = 'searching'; };
  field.addEventListener('input', () => setTimeout(() => {
    w.document.querySelector('[role="listbox"]').innerHTML =
      `<div class="ytSuggestionComponentSuggestion" role="presentation"><div class="ytSuggestionComponentText" role="option"><span role="button"><span class="ytSuggestionComponentBold">${field.value}</span> movies</span></div></div>`;
  }, 10));
  const reply = await suggest(w, 'm.youtube.com', 'telugu');
  assert.equal(opened, 1);
  assert.deepEqual(reply, {status: 'live', items: [{text: 'telugu movies', history: false}]});
  assert.equal(w.__quietFeedSuggestOpened, true);
});

test('no suggestions for other hosts, sign-in pages, password forms or missing boxes', async () => {
  const box = '<ytmusic-search-box opened><input id="input" role="combobox"></ytmusic-search-box>';
  assert.equal((await suggest(page(box, 'https://music.youtube.com/'), 'www.netflix.com', 'a')).status, 'unsupported');
  assert.equal((await suggest(page(box, 'https://www.youtube.com/'), 'm.youtube.com', 'a')).status, 'unsupported');
  assert.equal((await suggest(page(box, 'https://music.youtube.com/signin'), 'music.youtube.com', 'a')).status, 'restricted');
  assert.equal((await suggest(page(box + '<input type="password">', 'https://music.youtube.com/'), 'music.youtube.com', 'a')).status, 'restricted');
  assert.equal((await suggest(page('<p></p>', 'https://music.youtube.com/'), 'music.youtube.com', 'a')).status, 'unavailable');
});

test('an empty provider list reports empty, not fabricated rows', async () => {
  const {w} = musicPage(() => []);
  assert.deepEqual(await suggest(w, 'music.youtube.com', 'zzzz'), {status: 'empty', items: []});
});

// QF-246: QuietFeed hides m.youtube.com's header with display:none, and yt-searchbox renders no
// suggestions until it is laid out. The bridge keeps it laid out but invisible; cancel removes that.
test('m.youtube.com header stays laid out but invisible while suggesting, and cancel restores the skin', async () => {
  const w = page('<style>ytm-mobile-topbar-renderer { display: none !important; }</style><ytm-mobile-topbar-renderer><header>' +
    '<button class="topbar-button-search-button" aria-label="Search YouTube"></button>' +
    '<yt-searchbox role="search"><input name="search_query" role="combobox" type="text"><div role="listbox"></div></yt-searchbox>' +
    '<button aria-label="Back"></button></header></ytm-mobile-topbar-renderer>', 'https://m.youtube.com/');
  const bar = w.document.querySelector('ytm-mobile-topbar-renderer'), header = w.document.querySelector('header');
  w.document.querySelector('.topbar-button-search-button').onclick = () => { header.dataset.mode = 'searching'; };
  w.document.querySelector('[aria-label="Back"]').onclick = () => { delete header.dataset.mode; };
  w.document.querySelector('input').addEventListener('input', () => setTimeout(() => {
    // Model the provider: nothing renders while the bar is display:none.
    if (w.getComputedStyle(bar).display === 'none') return;
    w.document.querySelector('[role="listbox"]').innerHTML = '<div role="option">telugu songs</div>';
  }, 10));
  const reply = await suggest(w, 'm.youtube.com', 'telugu');
  assert.deepEqual(reply.items.map(i => i.text), ['telugu songs']);
  assert.equal(w.getComputedStyle(bar).opacity, '0');
  assert.equal(w.getComputedStyle(bar).pointerEvents, 'none');
  const swift = require('node:fs').readFileSync(require('node:path').resolve(__dirname, '../../QuietFeed/Web/WebModel.swift'), 'utf8');
  const cancel = swift.slice(swift.indexOf('func cancelProviderSuggestions'));
  const cleanup = cancel.split('"""')[1].replace('\\(request.uuidString)', 'r1');
  w.eval(cleanup);
  assert.equal(w.document.getElementById('quietfeed-suggest-header'), null);
  assert.equal(w.getComputedStyle(bar).display, 'none');
  assert.equal(header.dataset.mode, undefined);
  assert.equal(w.document.querySelector('input').value, '');
});


test('identical suggestion text is accepted when provider replaces its rows', async () => {
  const {w} = musicPage(() => [['popular songs']]);
  try {
    assert.equal((await suggest(w, 'music.youtube.com', 'pop', 'a')).status, 'live');
    assert.deepEqual(await suggest(w, 'music.youtube.com', 'popular', 'b'),
      {status: 'live', items: [{text: 'popular songs', history: false}]});
  } finally { w.close(); }
});

test('unchanged old rows are rejected after a different query', async () => {
  const {w, field} = musicPage(q => [[q + ' songs']]);
  try {
    await suggest(w, 'music.youtube.com', 'old', 'a');
    const replacement = field.cloneNode(true);
    field.replaceWith(replacement); // No provider input listener: old rows remain.
    assert.deepEqual(await suggest(w, 'music.youtube.com', 'new', 'b'),
      {status: 'empty', items: []});
  } finally { w.close(); }
});

test('replacing the search field during a request invalidates the response', async () => {
  const {w, field} = musicPage(q => [[q + ' songs']]);
  try {
    const pending = suggest(w, 'music.youtube.com', 'music', 'a');
    field.replaceWith(field.cloneNode(true));
    assert.equal((await pending).status, 'stale');
  } finally { w.close(); }
});
