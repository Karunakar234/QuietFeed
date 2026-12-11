const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

// QF-ZERO-ADS-001. Every platform without its own ad rule gets RuleSet.withGlobalAdProtection(): the generic
// check in press-only mode. These fixtures build that rule as the app does. The markup is illustrative (an
// exact "Ad 0:15" label beside a player), not a capture from any provider.
const globalRule = id => ({ platform_id: id, key: 'skip_ads', title: 'Skip ads', action: 'skip_ads', selectors: [],
  url_patterns: [], text_matches: [], is_pro: false, default_on: true, media_untouched: true });

// jsdom media never plays; `paused` is driven by hand, and pause() is recorded.
function controllable(media) {
  let paused = true, pauses = 0;
  Object.defineProperty(media, 'paused', { get: () => paused, configurable: true });
  media.play = () => { paused = false; return Promise.resolve(); };
  media.pause = () => { paused = true; pauses++; };
  return { pauses: () => pauses, resume: () => { paused = false; } };
}

function boot({ url = 'https://www.twitch.tv/somechannel', id = 'twitch', html, strict = false, rules } = {}) {
  const pressed = {};
  const page = load({
    url, html, rules: rules || [globalRule(id)],
    beforeBoot: w => w.document.addEventListener('click', e => {
      if (e.target.id) pressed[e.target.id] = (pressed[e.target.id] || 0) + 1;
    }, true),
    afterEngine: w => { w.__stillfeed.setAdDiagnostics(true); w.__stillfeed.setStrictAdFree(strict); }
  });
  page.presses = id => pressed[id] || 0;
  return page;
}

const player = ({ label = true, skip = false } = {}) => `<div class="player"><video id="v"></video>
  ${label ? '<span id="label">Ad 0:15</span>' : ''}
  ${skip ? '<button id="skip" aria-label="Skip Ad">Skip Ad</button>' : ''}</div>`;
const lines = page => page.messages.filter(m => m.type === 'debug').map(m => m.message);

test('global rule: a provider Skip control during a playing ad is pressed once; media is untouched', async () => {
  const page = boot({ html: player({ skip: true }) });
  const video = page.document.getElementById('v');
  const media = controllable(video);
  media.resume();
  await tick(1300);
  assert.equal(page.presses('skip'), 1);
  assert.equal(video.muted, false);
  assert.equal(video.playbackRate, 1);
  assert.equal(video.currentTime, 0);
  assert.ok(lines(page).some(l => l.includes('platform=twitch') && l.includes('signal=label') && l.includes('media=untouched')));
  page.close();
});

test('global rule: an "Ad" label with nothing playing is not an ad (a sponsored badge on a card, say)', async () => {
  const page = boot({ html: player({ skip: true }) });
  controllable(page.document.getElementById('v'));
  await tick(1300);
  assert.equal(page.presses('skip'), 0);
  assert.ok(!lines(page).some(l => l.includes('ad=yes')));
  page.close();
});

test('global rule: an ad without Skip plays normally when Strict Ad-Free Mode is off', async () => {
  const page = boot({ html: player() });
  const media = controllable(page.document.getElementById('v'));
  media.resume();
  await tick(1300);
  assert.equal(media.pauses(), 0);
  assert.equal(page.messages.filter(m => m.type === 'strictAdStop').length, 0);
  assert.ok(lines(page).some(l => l.includes('kind=provider-enforced')));
  page.close();
});

test('Strict Ad-Free Mode: an ad without Skip is reported, never paused, and cleared when it ends', async () => {
  const page = boot({ html: player(), strict: true });
  const media = controllable(page.document.getElementById('v'));
  media.resume();
  await tick(1300);
  const notices = () => page.messages.filter(m => m.type === 'adNotice');
  assert.equal(media.pauses(), 0, 'playback is never paused');
  assert.deepEqual(notices().map(m => m.active), [true], 'one notice per ad, however long it lasts');
  await tick(1200);
  assert.equal(notices().length, 1, 'no repeat while the same ad plays');
  assert.ok(lines(page).some(l => l.includes('strict=notice') && l.includes('outcome=not-removed')));
  // The ad ends: the notice clears. A consecutive break is reported again.
  page.document.getElementById('label').remove();
  await tick(1200);
  assert.deepEqual(notices().map(m => m.active), [true, false]);
  const next = page.document.createElement('span');
  next.textContent = 'Ad 0:10';
  page.document.querySelector('.player').append(next);
  await tick(1200);
  assert.deepEqual(notices().map(m => m.active), [true, false, true]);
  assert.equal(media.pauses(), 0);
  page.close();
});

test('Strict Ad-Free Mode: a provider Skip control is pressed instead of pausing', async () => {
  const page = boot({ html: player({ skip: true }), strict: true });
  const media = controllable(page.document.getElementById('v'));
  media.resume();
  await tick(1300);
  assert.equal(page.presses('skip'), 1);
  assert.equal(media.pauses(), 0);
  page.close();
});

test('Strict Ad-Free Mode: no ad means playback is never paused', async () => {
  const page = boot({ html: player({ label: false }), strict: true });
  const media = controllable(page.document.getElementById('v'));
  media.resume();
  await tick(1300);
  assert.equal(media.pauses(), 0);
  page.close();
});

test('Strict Ad-Free Mode on Spotify: the existing mute-and-skip still applies and the ad is reported', async () => {
  const page = boot({ url: 'https://open.spotify.com/', id: 'spotify', html: '<main></main>', strict: true,
    rules: defaultRules('spotify') });
  const audio = new page.window.Audio();
  const media = controllable(audio);
  page.window.HTMLMediaElement.prototype.play.call(audio);
  media.resume();
  page.document.title = 'Advertisement';
  await tick(1300);
  assert.equal(media.pauses(), 0, 'never paused');
  assert.equal(audio.muted, true, "Spotify's own handling is unchanged");
  assert.ok(page.messages.some(m => m.type === 'adNotice' && m.active === true));
  page.close();
});

test('global rule: unrelated Skip control is not pressed during a detected ad', async () => {
  const page = boot({ html: player().replace('</div>', '<button id="skip" class="skip-button">Skip</button></div>') });
  try {
    controllable(page.document.getElementById('v')).resume();
    await tick(1300);
    assert.equal(page.presses('skip'), 0);
  } finally { page.close(); }
});

test('global rule: disabling filtering clears an active notice', async () => {
  const page = boot({ html: player(), strict: true });
  try {
    controllable(page.document.getElementById('v')).resume();
    await tick(1300);
    page.window.__stillfeed.update([]);
    assert.deepEqual(page.messages.filter(m => m.type === 'adNotice').map(m => m.active), [true, false]);
  } finally { page.close(); }
});

test('global rule: removing the video clears an active notice', async () => {
  const page = boot({ html: player(), strict: true });
  try {
    const video = page.document.getElementById('v');
    controllable(video).resume();
    await tick(1300);
    video.remove();
    await tick(1300);
    assert.deepEqual(page.messages.filter(m => m.type === 'adNotice').map(m => m.active), [true, false]);
  } finally { page.close(); }
});

test('global rule: disabled Skip reports notice and enabling it clears notice', async () => {
  const page = boot({ html: player({ skip: true }).replace('id="skip"', 'id="skip" disabled'), strict: true });
  try {
    controllable(page.document.getElementById('v')).resume();
    await tick(1300);
    assert.equal(page.presses('skip'), 0);
    assert.deepEqual(page.messages.filter(m => m.type === 'adNotice').map(m => m.active), [true]);
    page.document.getElementById('skip').disabled = false;
    await tick(1300);
    assert.equal(page.presses('skip'), 1);
    assert.deepEqual(page.messages.filter(m => m.type === 'adNotice').map(m => m.active), [true, false]);
  } finally { page.close(); }
});

test('global rule: sponsored badge outside active player is not an ad', async () => {
  const page = boot({ html: player({ label: false, skip: true }) + '<aside><span>Ad 0:15</span></aside>', strict: true });
  try {
    controllable(page.document.getElementById('v')).resume();
    await tick(1300);
    assert.equal(page.presses('skip'), 0);
    assert.equal(page.messages.filter(m => m.type === 'adNotice').length, 0);
  } finally { page.close(); }
});

test('global rule: ad timer outside active player is not an ad', async () => {
  const page = boot({ html: player({ label: false, skip: true }) + '<aside class="ad-timer">0:15</aside>', strict: true });
  try {
    controllable(page.document.getElementById('v')).resume();
    await tick(1300);
    assert.equal(page.presses('skip'), 0);
    assert.equal(page.messages.filter(m => m.type === 'adNotice').length, 0);
  } finally { page.close(); }
});

test('global rule: player-local ad cannot activate a Skip outside player', async () => {
  const page = boot({ html: player() + '<aside><button id="skip" aria-label="Skip Ad">Skip Ad</button></aside>', strict: true });
  try {
    controllable(page.document.getElementById('v')).resume();
    await tick(1300);
    assert.equal(page.presses('skip'), 0);
    assert.ok(page.messages.some(m => m.type === 'adNotice' && m.active));
  } finally { page.close(); }
});

test('global rule: detected and ended metrics are emitted once per observed break', async () => {
  const page = boot({ html: player(), strict: true });
  try {
    controllable(page.document.getElementById('v')).resume();
    await tick(2300);
    const events = () => page.messages.filter(m => m.type === 'adMetric').map(m => m.event);
    assert.equal(events().filter(e => e === 'detected').length, 1);
    assert.equal(events().filter(e => e === 'noSkipAvailable').length, 1);
    page.document.getElementById('label').remove();
    await tick(1300);
    assert.equal(events().filter(e => e === 'ended').length, 1);
    assert.equal(events().filter(e => e === 'skipAttempt').length, 0);
  } finally { page.close(); }
});

// Non-YouTube audit (2026-12-10): on social feeds an "Ad" tag marks a sponsored post, not an ad break.
test('social feed: a sponsored video\'s "Ad" tag is not an ad break, even in Strict mode', async () => {
  const page = boot({ url: 'https://www.tiktok.com/', id: 'tiktok', strict: true, html: player() });
  controllable(page.document.getElementById('v')).resume();
  await tick(1300);
  assert.ok(!lines(page).some(l => l.includes('ad=yes')), 'no ad break');
  assert.equal(page.messages.filter(m => m.type === 'adNotice' && m.active).length, 0, 'no Strict notice');
  assert.equal(page.messages.filter(m => m.type === 'adMetric' && m.event === 'detected').length, 0, 'not counted');
  page.close();
});

test('social feed: a real in-player ad break with a Skip Ad control is still pressed', async () => {
  const page = boot({ url: 'https://m.facebook.com/watch/?v=1', id: 'facebook',
    html: '<div class="player ad-showing"><video id="v"></video><button id="skip" aria-label="Skip Ad">Skip Ad</button></div>' });
  controllable(page.document.getElementById('v')).resume();
  await tick(1300);
  assert.equal(page.presses('skip'), 1);
  page.close();
});
