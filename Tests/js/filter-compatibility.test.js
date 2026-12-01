const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, fixture, tick } = require('./harness');

const display = (page, id) => page.window.getComputedStyle(page.document.getElementById(id)).display;

test('YouTube feed filters Shorts but preserves search, sign-in, and ordinary cards', async () => {
  const page = load({ url: 'https://m.youtube.com/', html: fixture('youtube-feed.html'), rules: defaultRules('youtube') });
  await tick();
  assert.equal(display(page, 'shorts-shelf'), 'none');
  assert.notEqual(display(page, 'ordinary-card'), 'none');
  assert.notEqual(display(page, 'search'), 'none');
  assert.notEqual(display(page, 'sign-in'), 'none');
  page.close();
});

test('YouTube dynamic feed filters only newly added Shorts content', async () => {
  const page = load({ url: 'https://m.youtube.com/', html: fixture('youtube-feed.html'), rules: defaultRules('youtube') });
  const normal = page.document.createElement('ytm-rich-item-renderer');
  normal.id = 'dynamic-normal'; normal.innerHTML = '<a href="/watch?v=dynamic">Video</a>';
  const shorts = page.document.createElement('ytm-shorts-lockup-view-model'); shorts.id = 'dynamic-short';
  page.document.getElementById('feed').append(normal, shorts);
  await tick();
  assert.notEqual(display(page, 'dynamic-normal'), 'none');
  assert.equal(display(page, 'dynamic-short'), 'none');
  page.close();
});

test('YouTube search and player controls remain usable while suggestions are filtered', async () => {
  const search = load({ url: 'https://m.youtube.com/results?search_query=test', html: fixture('youtube-search.html'), rules: defaultRules('youtube') });
  await tick();
  assert.notEqual(display(search, 'search-form'), 'none');
  assert.notEqual(display(search, 'result'), 'none');
  assert.equal(display(search, 'short-result'), 'none');
  search.close();

  const player = load({ url: 'https://m.youtube.com/watch?v=test', html: fixture('youtube-player.html'), rules: defaultRules('youtube') });
  await tick();
  for (const id of ['video', 'play', 'fullscreen', 'captions', 'search']) assert.notEqual(display(player, id), 'none');
  assert.equal(display(player, 'end-card'), 'none');
  assert.equal(display(player, 'likes'), 'none');
  player.close();
});

test('YouTube Music dismisses provider prompts without matching ordinary controls', async () => {
  const page = load({ url: 'https://music.youtube.com/', html: fixture('youtube-music-feed.html'), rules: defaultRules('youtube_music') });
  let dismissed = 0;
  page.document.getElementById('stay').addEventListener('click', () => dismissed++);
  await tick();
  assert.equal(dismissed, 1);
  assert.equal(display(page, 'app-link'), 'none');
  assert.notEqual(display(page, 'account'), 'none');
  assert.notEqual(display(page, 'song'), 'none');
  assert.notEqual(display(page, 'search'), 'none');
  page.close();
});

test('YouTube Music search and active player controls survive filters', async () => {
  const search = load({ url: 'https://music.youtube.com/search?q=test', html: fixture('youtube-music-search.html'), rules: defaultRules('youtube_music') });
  let ordinaryClicks = 0;
  search.document.getElementById('ordinary-no-thanks').addEventListener('click', () => ordinaryClicks++);
  await tick();
  assert.equal(ordinaryClicks, 0, 'matching text outside a provider dialog is inconclusive');
  assert.notEqual(display(search, 'search-form'), 'none');
  assert.notEqual(display(search, 'result'), 'none');
  search.close();

  const player = load({ url: 'https://music.youtube.com/watch?v=test', html: fixture('youtube-music-player.html'), rules: defaultRules('youtube_music') });
  await tick();
  for (const id of ['video', 'play', 'next', 'volume']) assert.notEqual(display(player, id), 'none');
  assert.equal(display(player, 'ad'), 'none');
  player.close();
});

test('route changes and repeated toggles apply without accumulating hidden state', async () => {
  const page = load({ url: 'https://m.youtube.com/', html: fixture('youtube-feed.html'), rules: defaultRules('youtube') });
  await tick();
  page.window.__stillfeed.update(defaultRules('youtube', { hide_shorts: false }));
  await tick();
  assert.notEqual(display(page, 'shorts-shelf'), 'none');
  page.window.history.pushState({}, '', '/results?search_query=test');
  page.window.__stillfeed.update(defaultRules('youtube'));
  await tick();
  assert.equal(display(page, 'shorts-shelf'), 'none');
  page.window.__stillfeed.update(defaultRules('youtube', { hide_shorts: false }));
  await tick();
  assert.notEqual(display(page, 'shorts-shelf'), 'none');
  page.close();
});

test('an absent expected element is not reported as a filter failure', async () => {
  const page = load({ url: 'https://music.youtube.com/search?q=plain', html: '<input id="search"><div id="result">Result</div>', rules: defaultRules('youtube_music') });
  await tick();
  assert.notEqual(display(page, 'search'), 'none');
  assert.notEqual(display(page, 'result'), 'none');
  assert.equal(page.messages.some(message => message.type === 'filterProblem'), false);
  page.close();
});
