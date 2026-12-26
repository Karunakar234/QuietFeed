const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

// Spotify ad fixtures (QF-GLOBAL-AD-002). Spotify plays from a media element it never adds to the
// page, so these fixtures play a detached Audio element. The ad signals are the tab title and the
// Media Session entry. Their exact wording during a live Spotify ad has not been captured (QF-019).
const URL = 'https://open.spotify.com/';

function boot({ diagnostics = true } = {}) {
  const page = load({
    url: URL, html: '<main id="app"></main>', rules: defaultRules('spotify'),
    beforeBoot: w => {
      Object.defineProperty(w.navigator, 'mediaSession', { value: { metadata: null }, configurable: true });
    },
    afterEngine: w => { if (diagnostics) w.__stillfeed.setAdDiagnostics(true); }
  });
  const audio = new page.window.Audio();
  Object.defineProperty(audio, 'duration', { value: 30, configurable: true });
  audio.play();
  return { page, audio };
}

const adLines = page => page.messages
  .filter(m => m.type === 'debug' && m.message.startsWith('[QF-AD]')).map(m => m.message);

function song(page, title, artist) {
  page.document.title = `${title} • ${artist}`;
  page.window.navigator.mediaSession.metadata = { title, artist };
}

test('Spotify: an ad named in the tab title mutes the detached player, and the next song is unmuted', async () => {
  const { page, audio } = boot();
  song(page, 'Run', 'Snow Patrol');
  await tick(300);
  assert.equal(audio.muted, false);
  page.document.title = 'Advertisement';
  await tick(700);
  assert.equal(audio.muted, true, 'ad muted');
  assert.ok(audio.currentTime > 29, 'ad seeked to its end');
  assert.equal(audio.playbackRate, 1, 'Spotify speed never changed');
  song(page, 'Chasing Cars', 'Snow Patrol');
  await tick(700);
  assert.equal(audio.muted, false, 'song restored');
  const lines = adLines(page);
  assert.ok(lines.some(l => l.includes('signal=title') && l.includes('media=detached')));
  assert.ok(lines.some(l => l.includes('recovery=ad-ended')));
  page.close();
});

test('Spotify: a Media Session entry titled Advertisement is an ad', async () => {
  const { page, audio } = boot();
  page.document.title = 'Spotify';
  page.window.navigator.mediaSession.metadata = { title: 'Advertisement', artist: 'Spotify' };
  await tick(1300);
  assert.equal(audio.muted, true);
  assert.ok(adLines(page).some(l => l.includes('signal=session')));
  page.close();
});

test('Spotify: songs named "Advertisement" by real artists are not taken for ads', async () => {
  const { page, audio } = boot();
  song(page, 'Advertisement', 'Some Band');
  await tick(1300);
  assert.equal(audio.muted, false);
  page.close();
});

// About 22 seconds of real ad checks, so it gets its own timeout.
test('Spotify: a long session of 20 songs with an ad after each keeps detecting every ad', { timeout: 40000 }, async () => {
  const { page, audio } = boot();
  let mutedAds = 0;
  for (let i = 1; i <= 20; i++) {
    song(page, `Track ${i}`, 'Artist');
    await tick(550); // ad checks run at most every 500ms
    assert.equal(audio.muted, false, `track ${i} plays aloud`);
    page.document.title = 'Advertisement';
    await tick(550);
    if (audio.muted) mutedAds++;
  }
  assert.equal(mutedAds, 20);
  page.close();
});

test('Spotify: diagnostics name the signal but never the title, artist, or URL', async () => {
  const { page } = boot();
  song(page, 'Secret Song', 'Private Artist');
  await tick(200);
  page.document.title = 'Advertisement';
  await tick(700);
  for (const line of adLines(page)) {
    assert.ok(!/Secret|Private|Advertisement|open\.spotify|http/.test(line.slice(8)), line);
  }
  page.close();
});

test('Spotify: the page still plays normally through the play() hook, and nothing counts as hidden', async () => {
  const { page } = boot({ diagnostics: false });
  const result = new page.window.Audio().play();
  assert.ok(result && typeof result.then === 'function', 'play() still returns its promise');
  page.document.title = 'Advertisement';
  await tick(700);
  assert.equal(page.messages.filter(m => m.type === 'hidden').length, 0);
  assert.equal(adLines(page).length, 0);
  page.close();
});

// QF-ZERO-ADS-001 / QF-GLOBAL-AD-002: the reported failure came "after about 15 songs or repeated skips".
// 100 track changes, mostly quick skips, an ad after every 15th song, and a new player element every 25
// tracks (the page swapping its audio element). Every ad must be caught and every song after it restored.
test('Spotify: 100 track transitions with skips keep catching ads and restoring songs', { timeout: 90000 }, async () => {
  const { page } = boot();
  let audio = new page.window.Audio();
  Object.defineProperty(audio, 'duration', { value: 30, configurable: true });
  page.window.HTMLMediaElement.prototype.play.call(audio);
  let ads = 0, caught = 0;
  for (let i = 1; i <= 100; i++) {
    if (i % 25 === 0) {
      audio = new page.window.Audio();
      Object.defineProperty(audio, 'duration', { value: 30, configurable: true });
      page.window.HTMLMediaElement.prototype.play.call(audio);
    }
    song(page, `Track ${i}`, 'Artist');
    await tick(120); // a skip
    if (i % 15 === 0) {
      ads++;
      page.document.title = 'Advertisement';
      await tick(600);
      if (audio.muted) caught++;
      song(page, `Track ${i} after ad`, 'Artist');
      await tick(600);
      assert.equal(audio.muted, false, `song after ad ${ads} is audible`);
    }
  }
  assert.equal(ads, 6);
  assert.equal(caught, 6, 'every ad in the session was muted');
  page.close();
});

test('Spotify: detached active audio takes precedence over unrelated preview media', async () => {
  const { page, audio } = boot();
  try {
    const preview = page.document.createElement('video');
    page.document.body.append(preview);
    page.document.title = 'Advertisement';
    await tick(1300);
    assert.equal(audio.muted, true);
    assert.equal(preview.muted, false);
    assert.equal(preview.currentTime, 0);
  } finally { page.close(); }
});

test('Spotify: ad handling does not resume paused audio or overwrite playback speed', async () => {
  const { page, audio } = boot();
  try {
    let plays = 0;
    audio.play = () => { plays++; return Promise.resolve(); };
    Object.defineProperty(audio, 'paused', { value: true, configurable: true });
    page.document.title = 'Advertisement';
    await tick(1300);
    assert.equal(plays, 0);
    audio.playbackRate = 1.25;
    song(page, 'Next track', 'Artist');
    await tick(1300);
    assert.equal(audio.playbackRate, 1.25);
    assert.equal(audio.muted, false);
  } finally { page.close(); }
});

test('Spotify: leaving the page restores detached audio mute state', async () => {
  const { page, audio } = boot();
  try {
    page.document.title = 'Advertisement';
    await tick(1300);
    assert.equal(audio.muted, true);
    page.window.dispatchEvent(new page.window.Event('pagehide'));
    assert.equal(audio.muted, false);
  } finally { page.close(); }
});

// V6.18 Spotify as audio: the person's own mute choice during an ad is never fought or overwritten.
test('Spotify: unmuting during an ad is respected for the rest of the ad and after it', async () => {
  const { page, audio } = boot();
  song(page, 'Run', 'Snow Patrol');
  await tick(300);
  page.document.title = 'Advertisement';
  await tick(700);
  assert.equal(audio.muted, true);
  audio.muted = false;
  audio.dispatchEvent(new page.window.Event('volumechange'));
  await tick(1300);
  assert.equal(audio.muted, false, 'not muted again during this ad');
  song(page, 'Chasing Cars', 'Snow Patrol');
  await tick(700);
  assert.equal(audio.muted, false);
  page.close();
});

test('Spotify: muting again during an ad survives the end of the ad', async () => {
  const { page, audio } = boot();
  song(page, 'Run', 'Snow Patrol');
  await tick(300);
  page.document.title = 'Advertisement';
  await tick(700);
  audio.muted = false;
  audio.dispatchEvent(new page.window.Event('volumechange'));
  audio.muted = true;
  audio.dispatchEvent(new page.window.Event('volumechange'));
  song(page, 'Chasing Cars', 'Snow Patrol');
  await tick(700);
  assert.equal(audio.muted, true, 'the newer choice is kept');
  page.close();
});
