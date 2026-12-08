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
