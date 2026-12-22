// QF-244: live suggestions read from the provider's own search box, using the shipped script.
// Fixtures model the provider markup; live-site markup is unverified (see docs/modules/BROWSER.md).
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

// The provider renders rows for the typed query after its own input handler runs.
function musicPage(rows) {
  const w = page('<ytmusic-nav-bar><ytmusic-search-box><input type="text" aria-label="Search"></ytmusic-search-box></ytmusic-nav-bar>' +
    '<ytmusic-search-suggestions-section></ytmusic-search-suggestions-section>', 'https://music.youtube.com/');
  const field = w.document.querySelector('input');
  field.form?.addEventListener('submit', () => assert.fail('submitted'));
  field.addEventListener('input', () => setTimeout(() => {
    w.document.querySelector('ytmusic-search-suggestions-section').innerHTML = rows(field.value);
  }, 20));
  return {w, field};
}

test('YouTube Music returns provider rows in order, marking account history, without submitting', async () => {
  const {w, field} = musicPage(q =>
    `<ytmusic-search-suggestion><yt-icon icon="history"></yt-icon><span class="text">${q} songs</span><button aria-label="Remove suggestion"></button></ytmusic-search-suggestion>` +
    `<ytmusic-search-suggestion><span class="text">${q} hits 2026</span></ytmusic-search-suggestion>` +
    `<ytmusic-search-suggestion><span class="text">${q.toUpperCase()} SONGS</span></ytmusic-search-suggestion>`);
  const reply = await suggest(w, 'music.youtube.com', 'telugu');
  assert.equal(reply.status, 'live');
  assert.deepEqual(reply.items, [{text: 'telugu songs', history: true}, {text: 'telugu hits 2026', history: false}]);
  assert.equal(field.value, 'telugu');
});

test('Unicode queries in Telugu and Hindi pass through unchanged', async () => {
  const {w, field} = musicPage(q => `<ytmusic-search-suggestion><span class="text">${q} పాటలు</span></ytmusic-search-suggestion>`);
  const reply = await suggest(w, 'music.youtube.com', 'తెలుగు & "हिंदी"');
  assert.equal(field.value, 'తెలుగు & "हिंदी"');
  assert.deepEqual(reply.items.map(i => i.text), ['తెలుగు & "हिंदी" పాటలు']);
});

test('a newer request makes the older one stale', async () => {
  const {w} = musicPage(q => `<ytmusic-search-suggestion><span class="text">${q}!</span></ytmusic-search-suggestion>`);
  const first = suggest(w, 'music.youtube.com', 'tel', 'a');
  const second = suggest(w, 'music.youtube.com', 'telugu', 'b');
  assert.equal((await first).status, 'stale');
  assert.deepEqual((await second).items.map(i => i.text), ['telugu!']);
});

test('m.youtube.com opens its own search box once, then reads role-based options', async () => {
  const w = page('<ytm-mobile-topbar-renderer><button aria-label="Search YouTube"></button></ytm-mobile-topbar-renderer>', 'https://m.youtube.com/');
  let opened = 0;
  w.document.querySelector('button').onclick = () => {
    opened++;
    const overlay = w.document.createElement('ytm-search');
    overlay.innerHTML = '<ytm-searchbox><input name="search" type="text"><div role="listbox"></div></ytm-searchbox>';
    w.document.body.append(overlay);
    overlay.querySelector('input').addEventListener('input', event => setTimeout(() => {
      overlay.querySelector('[role="listbox"]').innerHTML = `<div role="option">${event.target.value} movie</div>`;
    }, 10));
  };
  const reply = await suggest(w, 'm.youtube.com', 'telugu');
  assert.equal(opened, 1);
  assert.deepEqual(reply, {status: 'live', items: [{text: 'telugu movie', history: false}]});
  assert.equal(w.__quietFeedSuggestOpened, true);
});

test('no suggestions for other hosts, sign-in pages, password forms or missing boxes', async () => {
  const box = '<ytmusic-search-box><input type="text" aria-label="Search"></ytmusic-search-box>';
  assert.equal((await suggest(page(box, 'https://music.youtube.com/'), 'www.netflix.com', 'a')).status, 'unsupported');
  assert.equal((await suggest(page(box, 'https://www.youtube.com/'), 'm.youtube.com', 'a')).status, 'unsupported');
  assert.equal((await suggest(page(box, 'https://music.youtube.com/signin'), 'music.youtube.com', 'a')).status, 'restricted');
  assert.equal((await suggest(page(box + '<input type="password">', 'https://music.youtube.com/'), 'music.youtube.com', 'a')).status, 'restricted');
  assert.equal((await suggest(page('<p></p>', 'https://music.youtube.com/'), 'music.youtube.com', 'a')).status, 'unavailable');
});

test('an empty provider list reports empty, not fabricated rows', async () => {
  const {w} = musicPage(() => '');
  assert.deepEqual(await suggest(w, 'music.youtube.com', 'zzzz'), {status: 'empty', items: []});
});
