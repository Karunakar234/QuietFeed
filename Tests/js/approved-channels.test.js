// Approved channels (QuietFeed/Web/Scripts/ApprovedChannels.js). The page is a stand-in for YouTube: jsdom, the
// element names other scripts here already rely on, and a player object that names the video it holds.
const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');
const { fixture, tick } = require('./harness');

const SCRIPT = bundledScript('ApprovedChannels');
const GOOD = 'UCaaaaaaaaaaaaaaaaaaaaaa', BAD = 'UCbbbbbbbbbbbbbbbbbbbbbb';
const LIST = [{ id: GOOD, handle: 'goodshow' }];

const response = (videoId, channelId, handle, author = 'Good Show') => ({
  videoDetails: { videoId, channelId, author },
  microformat: handle ? { playerMicroformatRenderer: { externalChannelId: channelId, ownerProfileUrl: `http://www.youtube.com/@${handle}` } } : undefined
});
const browse = (id, handle) => ({ navigationEndpoint: { browseEndpoint: { browseId: id, canonicalBaseUrl: '/@' + handle } } });
const card = (id, video, extra = '', tag = 'ytm-rich-item-renderer') => `<${tag} id="${id}"><a href="/watch?v=${video}">A video</a>${extra}</${tag}>`;

function open(t, path, { html = '', channels = LIST, player, initial, data, start = true, bridge = true, origin = 'https://m.youtube.com' } = {}) {
  const dom = new JSDOM(`<!doctype html><html><head></head><body>${html}</body></html>`, {
    url: origin + path, runScripts: 'outside-only', pretendToBeVisual: true
  });
  const w = dom.window, d = w.document;
  t.after(() => w.close());
  const messages = [];
  if (bridge) w.webkit = { messageHandlers: { stillfeed: { postMessage: (m) => messages.push(m) } } };
  // jsdom has no media engine: `paused` follows play and pause, and starting announces itself as WebKit does.
  const playing = new WeakSet();
  const M = w.HTMLMediaElement.prototype;
  Object.defineProperty(M, 'paused', { configurable: true, get() { return !playing.has(this); } });
  M.pause = function () { playing.delete(this); };
  const autoplay = (media) => { playing.add(media); media.dispatchEvent(new w.Event('play')); media.dispatchEvent(new w.Event('playing')); };
  M.play = function () { autoplay(this); return Promise.resolve(); };
  const state = { now: player || null };
  const box = d.querySelector('#movie_player');
  if (box) { box.getPlayerResponse = () => state.now; box.getVideoData = () => ({ video_id: state.now ? state.now.videoDetails.videoId : '' }); }
  if (initial) w.ytInitialPlayerResponse = initial;
  if (data) w.ytInitialData = data;
  const inject = (channels) => w.eval(`${SCRIPT}(${JSON.stringify(channels)});`);
  if (start) inject({ enabled: true, channels });
  const cover = () => d.getElementById('qf-approved-cover')?.shadowRoot || null;
  const buttons = () => [...(cover()?.querySelectorAll('button') || [])];
  return {
    w, d, messages, state, autoplay, inject, cover, buttons,
    video: d.querySelector('video'),
    verdict: () => d.documentElement.getAttribute('data-qf-approved'),
    title: () => cover()?.querySelector('h1')?.textContent || '',
    hidden: (id) => w.getComputedStyle(d.getElementById(id)).display === 'none',
    note: () => d.getElementById('qf-approved-note')?.shadowRoot.querySelector('.note').textContent || ''
  };
}
const PLAYER = fixture('youtube-player.html').replace('<div id="movie_player">', '<div id="movie_player" class="html5-video-player">');

test('an approved video plays with no card', async (t) => {
  const p = open(t, '/watch?v=good1', { html: PLAYER, player: response('good1', GOOD, 'goodshow') });
  assert.equal(p.verdict(), 'ok');
  assert.equal(p.cover(), null);
  await p.video.play();
  assert.equal(p.video.paused, false);
});

test('an unapproved video is covered and stays paused however often it is started', async (t) => {
  const p = open(t, '/watch?v=bad1', { html: PLAYER, player: response('bad1', BAD, 'other') });
  assert.equal(p.title(), 'This channel isn\'t on your list');
  assert.deepEqual(p.buttons().map((b) => b.textContent), ['Go back', 'Ask a parent to add it']);
  for (let i = 0; i < 3; i++) {
    await assert.rejects(() => p.video.play(), { name: 'NotAllowedError' });
    p.autoplay(p.video);                      // the element started by itself, not through play()
    assert.equal(p.video.paused, true);
  }
  assert.equal(p.w.getComputedStyle(p.d.body).visibility, 'hidden', 'VoiceOver must not reach the page under the card');
});

test('a video that nothing identifies is paused while checking and then stays blocked', async (t) => {
  const p = open(t, '/watch?v=mystery', { html: PLAYER });
  assert.equal(p.verdict(), 'pending');
  p.autoplay(p.video);
  assert.equal(p.video.paused, true);
  const later = Date.now() + 6000;
  p.w.Date.now = () => later;
  await tick(320);
  assert.equal(p.verdict(), 'blocked');
  assert.match(p.title(), /can't tell which channel/);
  assert.deepEqual(p.buttons().map((b) => b.textContent), ['Go back'], 'nothing to ask a parent for');
  p.autoplay(p.video);
  assert.equal(p.video.paused, true);
});

test('data left over from the previous video does not vouch for the current one', async (t) => {
  const p = open(t, '/watch?v=good1', { html: PLAYER, player: response('good1', GOOD, 'goodshow'), initial: response('good1', GOOD, 'goodshow') });
  await p.video.play();
  p.w.history.pushState({}, '', '/watch?v=bad1');   // the globals and the player still describe good1
  assert.equal(p.verdict(), 'pending');
  assert.equal(p.video.paused, true);
  p.state.now = response('bad1', BAD, 'other');
  await tick(320);
  assert.equal(p.verdict(), 'blocked');
  assert.equal(p.video.paused, true);
});

test('playback the page asked for while checking starts once the channel is approved', async (t) => {
  const p = open(t, '/watch?v=good2', { html: PLAYER });
  let started = false;
  const promise = p.video.play().then(() => { started = true; });
  await tick(20);
  assert.equal(started, false);
  assert.equal(p.video.paused, true);
  p.state.now = response('good2', GOOD);
  await tick(320);
  await promise;
  assert.equal(p.video.paused, false);
  assert.equal(p.cover(), null);
});

test('an entry matches by id, by handle in any case, or by both', (t) => {
  const watch = (channels, now) => open(t, '/watch?v=v1', { html: PLAYER, channels, player: now }).verdict();
  assert.equal(watch([{ id: GOOD }], response('v1', GOOD)), 'ok');
  assert.equal(watch([{ handle: 'GoodShow' }], response('v1', GOOD, 'goodSHOW')), 'ok');
  assert.equal(watch([{ id: GOOD.toLowerCase() }], response('v1', GOOD)), 'blocked', 'ids are case-sensitive');
  assert.equal(watch([{ id: GOOD, handle: 'goodshow' }], response('v1', BAD, 'goodshow')), 'blocked', 'a handle that moved to another channel');
  assert.equal(watch([], response('v1', GOOD, 'goodshow')), 'blocked', 'an empty list allows nothing');
});

test('page data that links a handle and an id lets a handle entry match an id', (t) => {
  const p = open(t, '/watch?v=v1', { html: PLAYER, channels: [{ handle: 'goodshow' }], player: response('v1', GOOD), data: { owner: browse(GOOD, 'GoodShow') } });
  assert.equal(p.verdict(), 'ok');
});

test('a copied display name or a lookalike handle is not approval', (t) => {
  for (const now of [response('v1', BAD, null, 'goodshow'), response('v1', BAD, 'good.show', 'Good Show')]) {
    const p = open(t, '/watch?v=v1', { html: PLAYER, player: now });
    assert.equal(p.verdict(), 'blocked');
  }
});

test('Shorts, live, embedded and clip addresses are gated too', (t) => {
  for (const path of ['/shorts/v1', '/live/v1', '/embed/v1', '/clip/abc']) {
    assert.equal(open(t, path, { html: PLAYER, player: response('v1', BAD, 'other') }).verdict(), 'blocked', path);
    assert.equal(open(t, path, { html: PLAYER, player: response('v1', GOOD) }).verdict(), 'ok', path);
  }
  assert.notEqual(open(t, '/tv', { html: PLAYER }).verdict(), 'ok');
});

test('swiping to the next Short checks the new one', async (t) => {
  const p = open(t, '/shorts/s1', { html: PLAYER, player: response('s1', GOOD) });
  await p.video.play();
  p.state.now = response('s2', BAD, 'other');
  p.w.history.replaceState({}, '', '/shorts/s2');
  assert.equal(p.verdict(), 'blocked');
  assert.equal(p.video.paused, true);
});

test('the player moving on before the address does is caught, and an ad is not mistaken for it', async (t) => {
  const p = open(t, '/watch?v=good1', { html: PLAYER, player: response('good1', GOOD) });
  await p.video.play();
  const box = p.d.querySelector('#movie_player');
  box.classList.add('ad-showing');
  p.state.now = response('ad1', BAD);
  p.video.dispatchEvent(new p.w.Event('timeupdate'));
  assert.equal(p.video.paused, false);
  box.classList.remove('ad-showing');
  p.video.dispatchEvent(new p.w.Event('timeupdate'));
  assert.equal(p.video.paused, true);
});

test('the mini player and list previews play only identified, approved videos', async (t) => {
  const p = open(t, '/', { html: PLAYER + '<ytm-video-preview><video id="preview"></video></ytm-video-preview>', player: response('good1', GOOD) });
  await tick(20);
  await p.video.play();
  assert.equal(p.video.paused, false);
  p.autoplay(p.d.getElementById('preview'));
  assert.equal(p.d.getElementById('preview').paused, true, 'a preview that names no video');
  p.state.now = response('bad1', BAD);
  p.video.dispatchEvent(new p.w.Event('timeupdate'));
  assert.equal(p.video.paused, true);
});

test('media kept out of the document is held as well', async (t) => {
  const p = open(t, '/watch?v=bad1', { html: PLAYER, player: response('bad1', BAD) });
  await assert.rejects(() => p.d.createElement('audio').play(), { name: 'NotAllowedError' });
});

test('lists show only cards identified as approved, by link or by YouTube\'s data', async (t) => {
  const p = open(t, '/', {
    html: '<header><input id="search"><button id="menu">Menu</button></header>' +
      card('linked', 'a1', '<a id="linked-channel" href="/@GoodShow">Good Show</a>') + card('other', 'a2', '<a href="/@other">Good Show</a>') +
      card('unknown', 'a3') + card('known', 'a4') + card('collab', 'a5') + '<a id="loose" href="/watch?v=a2">Loose</a>' +
      card('outer', 'a6', card('inner', 'a6', '<a href="/channel/' + GOOD + '">x</a>', 'ytm-media-item')),
    data: [{ videoRenderer: { videoId: 'a4', shortBylineText: { runs: [browse(GOOD, 'goodshow')] } } },
      { lockupViewModel: { contentId: 'a5', metadata: { row: [browse(GOOD, 'goodshow'), browse(BAD, 'other')] } } }]
  });
  const shown = Object.fromEntries(['linked', 'other', 'unknown', 'known', 'collab', 'loose', 'outer', 'inner'].map((id) => [id, !p.hidden(id)]));
  assert.deepEqual(shown, { linked: true, other: false, unknown: false, known: true, collab: false, loose: false, outer: true, inner: true });
  assert.equal(p.hidden('search') || p.hidden('menu') || p.hidden('linked-channel'), false);
  assert.equal(p.note(), '');
});

test('search hides unapproved results and channels, and says when nothing is left', async (t) => {
  const p = open(t, '/results?search_query=x', {
    html: fixture('youtube-search.html') + '<div><a id="bad-channel" href="/@other">Other</a><a id="good-channel" href="/@goodshow">Good</a></div>' +
      '<nav><a id="mine" href="/@me-myself">Your channel</a></nav>'
  });
  assert.ok(p.hidden('result') && p.hidden('short-result') && p.hidden('bad-channel'));
  assert.ok(!p.hidden('good-channel') && !p.hidden('mine') && !p.hidden('search'));
  assert.equal(p.note(), 'Nothing here from your channels');
  p.d.body.insertAdjacentHTML('beforeend', card('late', 'b1', '<a href="/@goodshow">x</a>') + card('late-bad', 'b2'));
  assert.ok(p.hidden('late'), 'a new card starts hidden');
  await tick(200);
  assert.ok(!p.hidden('late') && p.hidden('late-bad'));
  assert.equal(p.note(), '');
});

test('a card reused for another video is judged again', async (t) => {
  const p = open(t, '/', { html: card('c', 'a1', '<a href="/@goodshow">x</a>') });
  assert.ok(!p.hidden('c'));
  p.d.querySelector('#c a[href="/@goodshow"]').setAttribute('href', '/@other');
  await tick(200);
  assert.ok(p.hidden('c'));
});

test('endless loading stops once a long run of cards has nothing to show', async (t) => {
  const p = open(t, '/', { html: '<ytm-continuation-item-renderer id="more"></ytm-continuation-item-renderer>' });
  p.d.body.insertAdjacentHTML('beforeend', Array.from({ length: 160 }, (_, i) => card('n' + i, 'n' + i)).join(''));
  await tick(300);
  assert.ok(p.hidden('more'));
});

test('an unapproved channel page is covered; an approved one lists its own uploads', (t) => {
  assert.equal(open(t, '/@other').verdict(), 'blocked');
  assert.equal(open(t, '/channel/' + BAD).verdict(), 'blocked');
  assert.equal(open(t, '/c/SomeName').verdict(), 'blocked');
  assert.equal(open(t, '/channel/' + GOOD).verdict(), 'ok');
  const uploads = open(t, '/@GoodShow/videos', { html: card('own', 'a1') });
  assert.equal(uploads.verdict(), 'ok');
  assert.ok(!uploads.hidden('own'));
  assert.ok(open(t, '/@goodshow', { html: card('own', 'a1') }).hidden('own'), 'a channel\'s front page can feature others');
});

test('going to and back from an unapproved page covers and uncovers', async (t) => {
  const p = open(t, '/', { html: PLAYER });
  p.w.history.pushState({}, '', '/@other');
  assert.equal(p.verdict(), 'blocked');
  p.buttons()[0].click();
  await tick(100);
  assert.equal(p.w.location.pathname, '/');
  assert.equal(p.verdict(), 'ok');
  assert.equal(p.cover(), null);
});

test('YouTube\'s in-page answers identify the next video and its cards', async (t) => {
  const p = open(t, '/watch?v=good1', { start: false, html: '<video id="video"></video>' });
  const answer = { playerResponse: response('good1', GOOD), items: [{ videoId: 'n1', shortBylineText: { runs: [browse(GOOD, 'goodshow')] } }] };
  const reply = { json: async () => answer, clone() { return { json: async () => answer }; } };
  p.w.fetch = async () => reply;
  p.inject({ enabled: true, channels: LIST });
  assert.equal(p.verdict(), 'pending');
  assert.equal(await p.w.fetch('https://m.youtube.com/youtubei/v1/get_watch?prettyPrint=false'), reply, 'the page gets the original answer');
  await tick(20);
  assert.equal(p.verdict(), 'ok');
  p.d.body.insertAdjacentHTML('beforeend', card('next', 'n1'));
  await tick(200);
  assert.ok(!p.hidden('next'));
});

test('asking sends only the validated id and handle, and changes nothing by itself', (t) => {
  const p = open(t, '/watch?v=bad1', { html: PLAYER, player: response('bad1', BAD, 'Other') });
  p.buttons()[1].click();
  assert.deepEqual(JSON.parse(JSON.stringify(p.messages)), [{ type: 'approvedChannelAsk', channelId: BAD, handle: 'other' }]);
  assert.equal(p.verdict(), 'blocked');
  p.inject({ enabled: true, channels: [...LIST, { id: BAD, handle: 'other' }] });   // the app, after the parent agreed
  assert.equal(p.verdict(), 'ok');
  assert.equal(p.cover(), null);
});

test('a page without the app bridge offers only Go back', (t) => {
  const p = open(t, '/watch?v=bad1', { html: PLAYER, player: response('bad1', BAD), bridge: false });
  assert.deepEqual(p.buttons().map((b) => b.textContent), ['Go back']);
});

test('removing a channel stops its video at once', async (t) => {
  const p = open(t, '/watch?v=good1', { html: PLAYER, player: response('good1', GOOD) });
  await p.video.play();
  p.inject({ enabled: true, channels: [] });
  assert.equal(p.verdict(), 'blocked');
  assert.equal(p.video.paused, true);
});

test('turning it off brings everything back, and on again works', async (t) => {
  const p = open(t, '/watch?v=bad1', { html: PLAYER + fixture('youtube-feed.html').replace('id="search"', ''), player: response('bad1', BAD) });
  assert.ok(p.hidden('ordinary-card'));
  p.w.__quietfeedApprovedChannels.configure({ enabled: false });
  assert.ok(!p.hidden('ordinary-card'));
  assert.equal(p.cover(), null);
  assert.equal(p.d.querySelectorAll('[data-qf-approved],[data-qf-approved-ok],[id^="qf-approved"]').length, 0);
  await p.video.play();
  assert.equal(p.video.paused, false);
  p.inject({ enabled: true, channels: LIST });
  assert.equal(p.verdict(), 'blocked');
  assert.equal(p.video.paused, true);
});

test('it stays out of other hosts and does nothing when off', (t) => {
  for (const origin of ['https://music.youtube.com', 'https://accounts.youtube.com', 'https://notyoutube.com']) {
    assert.equal(open(t, '/', { origin }).w.__quietfeedApprovedChannels, undefined, origin);
  }
  const off = open(t, '/', { start: false });
  off.inject({ enabled: false, channels: [] });
  assert.equal(off.w.__quietfeedApprovedChannels, undefined);
});

test('a quiet page is not rescanned', async (t) => {
  const p = open(t, '/', { html: card('c', 'a1', '<a href="/@goodshow">x</a>') });
  await tick(300);
  let scans = 0;
  const original = p.d.querySelectorAll.bind(p.d);
  p.d.querySelectorAll = (selector) => { scans++; return original(selector); };
  await tick(500);
  assert.equal(scans, 0);
});
