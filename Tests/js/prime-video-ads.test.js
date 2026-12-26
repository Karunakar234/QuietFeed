const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

// Prime Video ad fixtures (QF-PRIME-AD-001). The markup follows the selectors the engine already
// uses for Prime's web player (`atvwebplayersdk-*` classes, an "Ad 1 of 2 0:15" label). It is not a
// capture of a live Prime ad: none has been observed in QuietFeed yet.
const URL = 'https://www.primevideo.com/detail/0ABC/';

function player({ ad = true, skip = '', extra = '' } = {}) {
  return `<div class="atvwebplayersdk-player-container">
    <video id="media"></video>
    ${ad ? '<span id="label">Ad 1 of 2 0:15</span>' : ''}
    ${skip}${extra}
  </div>`;
}

// Presses are counted from before boot: the engine's first check runs inside boot().
function load2(html, { diagnostics = true } = {}) {
  const pressed = {};
  const page = load({
    url: URL, html, rules: defaultRules('amazon_prime'),
    beforeBoot: w => w.document.addEventListener('click', e => {
      if (e.target.id) pressed[e.target.id] = (pressed[e.target.id] || 0) + 1;
    }, true),
    afterEngine: w => { if (diagnostics) w.__stillfeed.setAdDiagnostics(true); }
  });
  page.presses = id => pressed[id] || 0;
  return page;
}

const adLines = page => page.messages
  .filter(m => m.type === 'debug' && m.message.startsWith('[QF-AD]')).map(m => m.message);

test('Prime: the Skip control is pressed once during an ad, and media is never touched', async () => {
  const page = load2(player({ skip: '<button id="skip" class="atvwebplayersdk-skipelement-button">Skip</button>' }));
    const media = page.document.getElementById('media');
  await tick(1300);
  assert.equal(page.presses('skip'), 1, 'one press across repeated checks');
  assert.equal(media.muted, false);
  assert.equal(media.playbackRate, 1);
  assert.equal(media.currentTime, 0);
  assert.ok(adLines(page).some(l => l.includes('reason=duplicate-suppressed')));
  page.close();
});

test('Prime: Skip Intro and Skip Recap are never pressed, during an ad or not', async () => {
  for (const ad of [true, false]) {
    const page = load2(player({ ad, extra:
      '<button id="intro" class="atvwebplayersdk-skipelement-button">Skip Intro</button>' +
      '<button id="recap" class="atvwebplayersdk-skipelement-button" aria-label="Skip Recap">Skip</button>' }));
    await tick(700);
    assert.equal(page.presses('intro'), 0, `intro, ad=${ad}`);
    assert.equal(page.presses('recap'), 0, `recap, ad=${ad}`);
    page.close();
  }
});

test('Prime: a disabled Skip control is not pressed', async () => {
  const page = load2(player({ skip: '<button id="skip" class="atvwebplayersdk-skipelement-button" disabled>Skip</button>' }));
    await tick(700);
  assert.equal(page.presses('skip'), 0);
  assert.ok(adLines(page).some(l => l.includes('reason=skip-disabled')));
  page.close();
});

test('Prime: an ad without a Skip control plays normally', async () => {
  const page = load2(player());
  const media = page.document.getElementById('media');
  await tick(700);
  assert.equal(media.muted, false);
  assert.equal(media.playbackRate, 1);
  assert.ok(adLines(page).some(l => l.includes('ad=yes') && l.includes('reason=no-skip-control')));
  page.close();
});

test('Prime: diagnostics report the ad ending after a press and contain no URLs or page text', async () => {
  const page = load2(player({ skip: '<button id="skip" class="atvwebplayersdk-skipelement-button">Skip</button>' }));
  await tick(300);
  page.document.getElementById('label').remove();
  page.document.getElementById('skip').remove();
  await tick(1200);
  const lines = adLines(page);
  assert.ok(lines.some(l => l.includes('recovery=ad-ended')));
  for (const line of lines) {
    assert.ok(line.startsWith('[QF-AD] platform=amazon_prime mode=generic '), line);
    assert.ok(!/primevideo|http|detail|0ABC|Ad 1 of 2/.test(line.slice(8)), line);
  }
  page.close();
});

test('Prime: ad skipping never adds to the hidden-items statistic, and is silent without diagnostics', async () => {
  const page = load2(player({ skip: '<button id="skip" class="atvwebplayersdk-skipelement-button">Skip</button>' }),
    { diagnostics: false });
  await tick(700);
  assert.equal(page.messages.filter(m => m.type === 'hidden').length, 0);
  assert.equal(adLines(page).length, 0);
  page.close();
});

// QF-PRIME-AD-002: Prime's player keeps its video in shadow roots (the engine already searches shadow
// roots for Prime's player and ad UI). The ad check's gate looked for <video> with getElementsByTagName,
// which never sees inside a shadow root, so the check never ran. The play() hook now opens the gate.
function shadowPlayer({ ad = true, skip = true } = {}) {
  const pressed = { skip: 0 };
  const page = load({
    url: URL, html: '<div id="host"></div>', rules: defaultRules('amazon_prime'),
    beforeBoot: w => {
      const root = w.document.getElementById('host').attachShadow({ mode: 'open' });
      root.innerHTML = player({ ad, skip: skip ? '<button id="skip" class="atvwebplayersdk-skipelement-button">Skip</button>' : '' });
      const button = root.getElementById('skip');
      if (button) button.addEventListener('click', () => { pressed.skip++; });
    },
    afterEngine: w => w.__stillfeed.setAdDiagnostics(true)
  });
  page.root = page.document.getElementById('host').shadowRoot;
  page.media = page.root.getElementById('media');
  page.presses = () => pressed.skip;
  return page;
}

test('Prime: an ad inside the player\'s shadow root is detected and its Skip pressed once', async () => {
  const page = shadowPlayer();
  assert.equal(page.document.getElementsByTagName('video').length, 0, 'the video is not visible to document lookups');
  page.media.play();
  await tick(1300);
  assert.equal(page.presses(), 1);
  assert.equal(page.media.muted, false);
  assert.equal(page.media.playbackRate, 1);
  const lines = adLines(page);
  assert.ok(lines.some(l => l.includes('ad=yes') && l.includes('kind=skippable') && /since=\d+s/.test(l)));
  page.close();
});

test('Prime: an ad without Skip in the shadow root is reported provider-enforced and plays normally', async () => {
  const page = shadowPlayer({ skip: false });
  page.media.play();
  await tick(1300);
  assert.equal(page.media.muted, false);
  assert.ok(adLines(page).some(l => l.includes('kind=provider-enforced') && l.includes('reason=no-skip-control')));
  page.close();
});

test('Prime: a Skip that leaves the ad on screen is reported as not working, then retried', { timeout: 20000 }, async () => {
  const page = shadowPlayer();
  page.media.play();
  await tick(4600);
  const lines = adLines(page);
  assert.ok(lines.some(l => l.includes('recovery=ad-continues')), 'the failed press is reported');
  assert.equal(page.presses(), 2, 'one retry after the 3 s cooldown, not one per check');
  page.close();
});

// Checks inside a shadow root run on the engine's 1 s timer (mutations there are not observed), so each
// break is followed by a short stretch of programme before the next one.
test('Prime: 20 consecutive ad breaks in a long session are each detected and pressed once', { timeout: 60000 }, async () => {
  const page = shadowPlayer({ ad: false, skip: false });
  page.media.play();
  const container = page.root.querySelector('.atvwebplayersdk-player-container');
  let pressed = 0;
  for (let i = 0; i < 20; i++) {
    const label = page.document.createElement('span');
    label.textContent = 'Ad 1 of 1 0:15';
    const skip = page.document.createElement('button');
    skip.className = 'atvwebplayersdk-skipelement-button';
    skip.textContent = 'Skip';
    skip.addEventListener('click', () => { pressed++; label.remove(); skip.remove(); });
    container.append(label, skip);
    await tick(1100);
    assert.equal(pressed, i + 1, `break ${i + 1}`);
    await tick(1100);
  }
  assert.ok(adLines(page).filter(l => l.includes('recovery=ad-ended')).length >= 19);
  page.close();
});

test('Prime: the ad loop logs when it starts', async () => {
  const page = shadowPlayer({ ad: false, skip: false });
  await tick(100);
  assert.ok(adLines(page).some(l => l.includes('observer=started')));
  page.close();
});

// QF-PRIME-AD-003: the detail page's "30-day free trial" card is a link to Amazon's sign-in (seen on the
// simulator). Its classes are generated hashes, so the rule matches the link's whole text instead.
test('Prime: free-trial sign-up cards are hidden; Play and "Watch for free" stay', async () => {
  const page = load({
    url: 'https://www.primevideo.com/detail/0ABC/',
    html: `<a id="trial" href="#"><svg><title>prime</title></svg><span>30-day free trial</span></a>
      <a id="play" href="#">Resume Episode 1</a><a id="free" href="#">Watch for free</a>
      <a id="mention" href="#">Start your 30-day free trial today and watch more</a>`,
    rules: defaultRules('amazon_prime')
  });
  await tick();
  const hidden = id => page.document.getElementById(id).hasAttribute('data-stillfeed-hidden');
  assert.ok(hidden('trial'));
  for (const id of ['play', 'free', 'mention']) assert.ok(!hidden(id), id);
  page.close();
});

// QF-PRIME-AD-005: the deep searches share a two-second shadow-root cache, so a playing ad no longer walks
// every element of the page and of each shadow root on every check.
test('Prime: repeated ad checks do not re-walk the whole page each time', { timeout: 20000 }, async () => {
  const page = shadowPlayer({ skip: false });
  let walks = 0;
  for (const proto of [page.window.Document.prototype, page.window.Element.prototype, page.window.DocumentFragment.prototype]) {
    const original = proto.querySelectorAll;
    proto.querySelectorAll = function (selector) {
      if (selector === '*') walks++;
      return original.call(this, selector);
    };
  }
  page.media.play();
  await tick(3900); // about eight checks while the ad stays on screen
  assert.ok(walks <= 6, `full-page walks: ${walks}`);
  page.close();
});

// QF-PRIME-ADS-DEBUG-001: the [QF-PRIME-ADS] trace and the four ad shapes seen on the iPhone.
const primeLines = page => page.messages
  .filter(m => m.type === 'debug' && m.message.startsWith('[QF-PRIME-ADS]')).map(m => m.message);
function at(media, seconds) {
  Object.defineProperty(media, 'currentTime', { value: seconds, writable: true, configurable: true });
  Object.defineProperty(media, 'paused', { value: false, writable: true, configurable: true });
}

test('Prime trace: a pre-roll with no Skip is logged with its countdown, and content resumes after it', async () => {
  const page = shadowPlayer({ skip: false });
  at(page.media, 0);
  page.media.play();
  await tick(1300);
  const start = primeLines(page).find(l => l.includes('event=ad-start'));
  assert.ok(start, 'ad start traced');
  assert.match(start, /position=pre-roll/);
  assert.match(start, /countdown=15s/);
  assert.match(start, /skip=none/);
  page.root.getElementById('label').remove();
  await tick(1300);
  assert.ok(primeLines(page).some(l => l.includes('event=ad-end') && l.includes('content=playing')));
  assert.equal(page.media.muted, false);
  assert.equal(page.media.playbackRate, 1);
  page.close();
});

test('Prime trace: a mid-roll is told apart from a pre-roll by the playback position', async () => {
  const page = shadowPlayer({ ad: false, skip: false });
  at(page.media, 1260); // 21 minutes in, as on the device
  page.media.play();
  await tick(400);
  const label = page.document.createElement('span');
  label.textContent = 'Ad 1 of 3 1:45';
  page.root.querySelector('.atvwebplayersdk-player-container').append(label);
  await tick(2300); // shadow-root changes are picked up by the 1 s timer, not the page observer
  const start = primeLines(page).find(l => l.includes('event=ad-start'));
  assert.match(start, /position=mid-roll/);
  assert.match(start, /countdown=105s/);
  page.close();
});

test('Prime trace: an enabled Skip is reported in the trace and pressed once', async () => {
  const page = shadowPlayer();
  at(page.media, 0);
  page.media.play();
  await tick(1300);
  assert.ok(primeLines(page).some(l => l.includes('event=ad-start') && l.includes('skip=enabled')));
  assert.equal(page.presses(), 1);
  page.close();
});

// D01 (iPhone, 2026-12-25): the media's player was #dv-web-player (a direct child of body). The "Ad" label
// and atvwebplayersdk-ad-timer-remaining-time sat inside it, but under a nested player-matching overlay
// container with no media. The overlay's class name was masked on device; "atvwebplayersdk-player-overlay"
// stands in for any nested selector match. A "w Ad w" buy-box badge outside the player stayed visible.
function liveOverlayPage({ nestedMedia = false, controls = '' } = {}) {
  return load2(`<a class="buy-box"><span>Watch with Ads</span></a>
    <div id="dv-web-player" class="dv-player-fullscreen">
      <div class="renderer"><video id="media"></video></div>
      <div class="atvwebplayersdk-player-overlay">${nestedMedia ? '<video id="preview"></video>' : ''}
        <div><span>Ad</span><span class="atvwebplayersdk-ad-timer-remaining-time">0:15</span></div>${controls}</div>
    </div>`);
}

// The live overlay also had a "skip w ## w" control (tokenised; likely a seek button). Only an ad Skip is pressed.
test('Prime D01: overlay seek and Skip Intro controls are never pressed; an ad Skip is pressed once', async () => {
  const page = liveOverlayPage({ controls:
    '<button id="seek" class="fbtn-skip" aria-label="Skip forward 10 seconds"></button>' +
    '<button id="intro" class="skipElement-button">Skip Intro</button>' +
    '<button id="adskip" class="fbtn-skip">Skip</button>' });
  try {
    const media = page.window.document.getElementById('media');
    at(media, 0);
    await media.play();
    await tick(2600);
    assert.equal(page.presses('seek'), 0);
    assert.equal(page.presses('intro'), 0);
    assert.equal(page.presses('adskip'), 1);
  } finally { page.close(); }
});

test('Prime D01: an ad label in a nested overlay container of the media player is detected', async () => {
  const page = liveOverlayPage();
  try {
    const media = page.window.document.getElementById('media');
    at(media, 0);
    await media.play();
    await tick(1300);
    const start = primeLines(page).find(l => l.includes('event=ad-start'));
    assert.ok(start, primeLines(page).join('\n'));
    assert.match(start, /countdown=15s/);
    assert.equal(media.muted, false);
    assert.equal(media.playbackRate, 1);
  } finally { page.close(); }
});

test('Prime D01: a nested container holding its own media is a separate player, not an overlay', async () => {
  const page = liveOverlayPage({ nestedMedia: true });
  try {
    const media = page.window.document.getElementById('media');
    at(media, 0);
    await media.play();
    await tick(1300);
    assert.equal(primeLines(page).filter(l => l.includes('event=ad-start')).length, 0);
  } finally { page.close(); }
});

test('Prime D01: an "Ad" badge outside the player stays ignored', async () => {
  const page = load2(`<a class="buy-box"><span>Ad</span></a>
    <div id="dv-web-player"><div class="renderer"><video id="media"></video></div></div>`);
  try {
    const media = page.window.document.getElementById('media');
    at(media, 0);
    await media.play();
    await tick(1300);
    assert.equal(primeLines(page).filter(l => l.includes('event=ad-start')).length, 0);
  } finally { page.close(); }
});

test('Prime trace: no false positives from "Ad" text outside the player or with nothing playing', async () => {
  const page = load({
    url: URL, rules: defaultRules('amazon_prime'),
    html: '<main><span>Ad</span><p>Advertisement-free with Prime</p><a>Add to Watchlist</a></main><video id="v"></video>',
    afterEngine: w => w.__stillfeed.setAdDiagnostics(true)
  });
  await tick(1300);
  // The bare "Ad" label sits outside any player and nothing is playing: the trace must stay silent.
  assert.equal(primeLines(page).filter(l => l.includes('event=ad-start')).length, 0);
  assert.ok(!adLines(page).some(l => l.includes('ad=yes')), 'the detector itself does not report an ad');
  page.close();
});

test('Prime trace: media stuck waiting for 10 s is reported as a suspected deadlock', { timeout: 20000 }, async () => {
  const page = shadowPlayer({ ad: false, skip: false });
  at(page.media, 30);
  page.media.play();
  page.media.dispatchEvent(new page.window.Event('waiting'));
  await tick(11500);
  // Reported once, not every second.
  const stalls = primeLines(page).filter(l => l.includes('event=deadlock-suspect'));
  assert.equal(stalls.length, 1);
  assert.match(stalls[0], /ready=\d+ network=\d+ paused=no seeking=no buffered=\d+s/);
  page.close();
});

test('Prime stall: a deadlock is reported to the app once, then cleared when playback moves again', { timeout: 30000 }, async () => {
  const page = shadowPlayer({ ad: false, skip: false });
  try {
    at(page.media, 30);
    page.media.play();
    page.media.dispatchEvent(new page.window.Event('stalled')); // no 'waiting': native buffering never starts
    await tick(11500);
    const stalls = () => page.messages.filter(m => m.type === 'primeStall').map(m => m.active);
    assert.deepEqual(stalls(), [true]);
    assert.equal(page.media.currentTime, 30, 'never seeked');
    page.media.currentTime += 1;
    page.media.dispatchEvent(new page.window.Event('timeupdate'));
    await tick(1300);
    assert.deepEqual(stalls(), [true, false]);
  } finally { page.close(); }
});

test('Prime trace: lines carry no URLs, titles, or page text', async () => {
  const page = shadowPlayer({ skip: false });
  at(page.media, 0);
  page.media.play();
  await tick(1300);
  for (const line of primeLines(page)) assert.ok(!/http|primevideo|detail|0ABC|Ad 1 of/.test(line), line);
  page.close();
});

test('Prime trace: a stall while the position keeps moving is not a deadlock (seen on the iPhone)', { timeout: 20000 }, async () => {
  const page = shadowPlayer({ ad: false, skip: false });
  at(page.media, 1297);
  page.media.play();
  page.media.dispatchEvent(new page.window.Event('stalled'));
  for (let i = 0; i < 12; i++) {
    page.media.currentTime += 1;
    page.media.dispatchEvent(new page.window.Event('timeupdate'));
    await tick(1000);
  }
  assert.equal(primeLines(page).filter(l => l.includes('deadlock-suspect')).length, 0);
  page.close();
});

// Prime draws the countdown as a pill with "Ad" and "0:29" in separate pieces (seen on the device).
function pillPlayer(pill) {
  return load({
    url: URL, html: '<div id="host"></div>', rules: defaultRules('amazon_prime'),
    beforeBoot: w => {
      w.document.getElementById('host').attachShadow({ mode: 'open' }).innerHTML =
        `<div class="atvwebplayersdk-player-container"><video id="media"></video>${pill}</div>`;
    },
    afterEngine: w => w.__stillfeed.setAdDiagnostics(true)
  });
}
async function startOf(page) {
  const media = page.document.getElementById('host').shadowRoot.getElementById('media');
  at(media, 0);
  media.play();
  await tick(1300);
  return primeLines(page).find(l => l.includes('event=ad-start'));
}

test('Prime countdown: read from a pill whose "Ad" and time are separate pieces', async () => {
  const page = pillPlayer('<div class="pill"><span>Ad</span><span>0:29</span></div>');
  assert.match(await startOf(page), /countdown=29s/);
  page.close();
});

test('Prime countdown: read from Prime\'s ad-timer element when the label has no time', async () => {
  const page = pillPlayer('<span>Ad</span><div class="atvwebplayersdk-ad-timer-text">1:45</div>');
  assert.match(await startOf(page), /countdown=105s/);
  page.close();
});

test('Prime countdown: when none is read, only class names of time-like leaves are logged', async () => {
  const page = pillPlayer('<p>Season 1 Episode 1 title</p><span>Ad</span><div class="hud"><span class="t-remaining x">0:12</span></div>');
  const start = await startOf(page);
  // Not inside the label's pill and no ad-timer class: the capture names where it is, without the time itself.
  assert.match(start, /countdown=none/);
  assert.match(start, /timeLeaves=span\.t-remaining\.x<div\.hud/);
  assert.ok(!/0:12/.test(start));
  page.close();
});

// QF-PRIME-ADS-003: Standard, Conceal, Strict. In every mode the ad plays in full in Prime's player.
function modePlayer(mode, { ad = true, skip = false, diagnostics = true, clock } = {}) {
  const pressed = { skip: 0 };
  const page = load({
    url: URL, html: '<div id="host"></div>', rules: defaultRules('amazon_prime'),
    beforeBoot: w => {
      if (clock) w.performance.now = clock;
      const root = w.document.getElementById('host').attachShadow({ mode: 'open' });
      root.innerHTML = player({ ad, skip: skip ? '<button id="skip" class="atvwebplayersdk-skipelement-button">Skip</button>' : '' });
      const b = root.getElementById('skip');
      if (b) b.addEventListener('click', () => { pressed.skip++; });
    },
    afterEngine: w => { w.__stillfeed.setAdDiagnostics(diagnostics); w.__stillfeed.setPrimeAdMode(mode); }
  });
  page.root = page.document.getElementById('host').shadowRoot;
  page.media = page.root.getElementById('media');
  let pauses = 0;
  Object.defineProperty(page.media, 'paused', { value: false, writable: true, configurable: true });
  page.media.pause = () => { page.media.paused = true; pauses++; };
  page.pauses = () => pauses;
  page.presses = () => pressed.skip;
  page.msgs = type => page.messages.filter(m => m.type === type);
  page.media.play();
  return page;
}
const endAd = page => page.root.getElementById('label').remove();

test('Prime Standard: an ad without Skip is left alone: no mute, no cover, no pause', async () => {
  const page = modePlayer('standard');
  await tick(1300);
  assert.equal(page.media.muted, false);
  assert.equal(page.msgs('primeAdCover').length, 0);
  assert.equal(page.pauses(), 0);
  page.close();
});

test('Prime Conceal: a confirmed ad is muted and covered, then audio and view are restored when it ends', async () => {
  const page = modePlayer('conceal');
  page.media.volume = 0.6;
  await tick(1300);
  assert.equal(page.media.muted, true);
  assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true]);
  assert.equal(page.pauses(), 0, 'the ad keeps playing');
  assert.equal(page.media.currentTime, 0, 'never seeked');
  endAd(page);
  await tick(1300);
  assert.equal(page.media.muted, false);
  assert.equal(page.media.volume, 0.6);
  assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true, false]);
  assert.ok(primeLines(page).some(l => l.includes('handling-end') && l.includes('outcome=not-removed')));
  page.close();
});

test('Prime Conceal: a Skip control is pressed instead, with no cover or mute', async () => {
  const page = modePlayer('conceal', { skip: true });
  await tick(1300);
  assert.equal(page.presses(), 1);
  assert.equal(page.media.muted, false);
  assert.equal(page.msgs('primeAdCover').length, 0);
  page.close();
});

test('Prime Conceal: a replaced video element mid-break is muted too, and both are restored', async () => {
  const page = modePlayer('conceal');
  await tick(1300);
  const next = page.document.createElement('video');
  Object.defineProperty(next, 'paused', { value: false, writable: true, configurable: true });
  page.root.querySelector('.atvwebplayersdk-player-container').append(next);
  page.media.paused = true; // the old element stops; the new one plays
  next.play();
  await tick(1300);
  assert.equal(next.muted, true);
  endAd(page);
  await tick(1300);
  assert.equal(next.muted, false);
  assert.equal(page.media.muted, false);
  page.close();
});

test('Prime Conceal: if the muted ad stops moving, the mute is undone and only the cover stays', { timeout: 20000 }, async () => {
  const page = modePlayer('conceal');
  await tick(8500); // no timeupdate progress in jsdom: past the 6 s stall limit
  assert.equal(page.media.muted, false);
  assert.ok(primeLines(page).some(l => l.includes('event=mute-reverted')));
  assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true], 'cover stays until the ad ends');
  page.close();
});

test('Prime Conceal: a frozen ad releases the cover for this break without touching playback', { timeout: 20000 }, async () => {
  const page = modePlayer('conceal');
  try {
    await tick(11500); // no timeupdate progress in jsdom: past the 10 s cover stall limit
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
    assert.ok(primeLines(page).some(l => l.includes('handling-end') && l.includes('reason=no-progress')));
    const count = page.msgs('primeCoverHeartbeat').length;
    await tick(2600);
    assert.equal(page.msgs('primeCoverHeartbeat').length, count, 'a released break is not re-covered');
    assert.equal(page.media.muted, false);
    assert.equal(page.media.currentTime, 0);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.pauses(), 0);
  } finally { page.close(); }
});

test('Prime Strict: an ad without Skip is paused once; resuming never pauses it again', async () => {
  const page = modePlayer('strict');
  await tick(1300);
  assert.equal(page.pauses(), 1);
  assert.deepEqual(page.msgs('primeAdStop').map(m => m.active), [true]);
  page.window.__stillfeed.primeResume(currentStop(page));
  page.media.paused = false;
  await tick(2300);
  assert.equal(page.pauses(), 1, 'no pause loop');
  endAd(page);
  await tick(1300);
  assert.equal(page.media.muted, false);
  page.close();
});

test('Prime modes: a trailer (video playing, no ad state or label) is never treated as an ad', async () => {
  for (const mode of ['conceal', 'strict']) {
    const page = modePlayer(mode, { ad: false });
    await tick(1300);
    assert.equal(page.media.muted, false, mode);
    assert.equal(page.pauses(), 0, mode);
    assert.equal(page.msgs('primeAdCover').length + page.msgs('primeAdStop').length, 0, mode);
    page.close();
  }
});

test('Prime modes: switching back to Standard mid-ad restores audio and drops the cover at once', async () => {
  const page = modePlayer('conceal');
  await tick(1300);
  assert.equal(page.media.muted, true);
  page.window.__stillfeed.setPrimeAdMode('standard');
  assert.equal(page.media.muted, false);
  assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true, false]);
  page.close();
});

test('Prime Conceal: a user volume change during an ad survives restoration', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    page.media.volume = 0.35;
    endAd(page);
    await tick(1300);
    assert.equal(page.media.volume, 0.35);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

test('Prime Strict: a paused player detected before playback is stopped once when it starts', async () => {
  const page = modePlayer('strict');
  try {
    page.media.paused = true;
    await tick(1300);
    assert.equal(page.pauses(), 0);
    page.media.paused = false;
    await tick(1300);
    assert.equal(page.pauses(), 1);
    page.media.paused = false;
    await tick(1300);
    assert.equal(page.pauses(), 1);
  } finally { page.close(); }
});

test('Prime Conceal: a replaced player releases the original mute promptly', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    const next = page.document.createElement('video');
    Object.defineProperty(next, 'paused', { value: false, writable: true, configurable: true });
    page.media.paused = true;
    page.media.replaceWith(next);
    next.play();
    await tick(1300);
    assert.equal(page.media.muted, false);
    assert.equal(next.muted, true);
  } finally { page.close(); }
});


// QF-PRIME-ADS-006: a visible official Skip is not proof of an ended break.
test('Prime Conceal: failed official Skip falls back to cover and bounded retry', async () => {
  const page = modePlayer('conceal', { skip: true });
  try {
    await tick(1300);
    assert.equal(page.presses(), 1);
    assert.equal(page.msgs('primeAdCover').length, 0);
    await tick(3500);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
    await tick(3500);
    assert.equal(page.presses(), 2);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
    endAd(page);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

test('Prime Conceal: a delayed Skip does not release an existing cover', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    const skip = page.document.createElement('button');
    skip.className = 'atvwebplayersdk-skipelement-button';
    skip.textContent = 'Skip';
    page.root.getElementById('label').after(skip);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
    endAd(page);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});


// QF-PRIME-ADS-007: discovery must not depend on the page calling play().
test('Prime Conceal: nested open shadow media discovered without a play hook', async () => {
  const page = load({
    url: URL, html: '<div id="outer"></div>', rules: defaultRules('amazon_prime'),
    beforeBoot: w => {
      const outer = w.document.getElementById('outer').attachShadow({ mode: 'open' });
      outer.innerHTML = '<div id="inner"></div>';
      const inner = outer.getElementById('inner').attachShadow({ mode: 'open' });
      inner.innerHTML = player();
      Object.defineProperty(inner.getElementById('media'), 'paused', { value: false, configurable: true });
    },
    afterEngine: w => w.__stillfeed.setPrimeAdMode('conceal')
  });
  try {
    await tick(1300);
    const media = page.document.getElementById('outer').shadowRoot.getElementById('inner').shadowRoot.getElementById('media');
    assert.equal(media.muted, true);
    assert.ok(page.messages.some(m => m.type === 'primeAdCover' && m.active));
  } finally { page.close(); }
});

test('Prime Conceal: unrelated preview media is never muted instead of the player', async () => {
  const page = modePlayer('conceal');
  try {
    const preview = page.document.createElement('video');
    Object.defineProperty(preview, 'paused', { value: false, configurable: true });
    page.document.body.prepend(preview);
    await preview.play();
    await tick(1300);
    assert.equal(preview.muted, false);
    assert.equal(page.media.muted, true);
  } finally { page.close(); }
});

test('Prime Conceal: unrelated ad timer outside a recognised player is ignored', async () => {
  const page = load({
    url: URL, html: '<video></video><div class="ad-timer">Ad 0:15</div>', rules: defaultRules('amazon_prime'),
    afterEngine: w => w.__stillfeed.setPrimeAdMode('conceal')
  });
  try {
    await tick(1300);
    assert.equal(page.messages.filter(m => m.type === 'primeAdCover').length, 0);
  } finally { page.close(); }
});


function deliverSettings(api, mode, enabled, revision) {
  const ticket = api.beginPrimeSettings(revision, 'main');
  return api.syncPrimeSettings(mode, enabled, revision, ticket);
}

test('Prime settings: older revision cannot re-enable a disabled filter', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    assert.equal(page.media.muted, true);
    deliverSettings(page.window.__stillfeed, 'standard', false, 5);
    deliverSettings(page.window.__stillfeed, 'conceal', true, 4);
    await tick(1300);
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
    deliverSettings(page.window.__stillfeed, 'conceal', true, 6);
    await tick(1300);
    assert.equal(page.media.muted, true);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
  } finally { page.close(); }
});

test('Prime settings: disabling restores a previously muted media element', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    deliverSettings(page.window.__stillfeed, 'conceal', false, 1);
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});


// QF-PRIME-ADS-016: audio ownership must reset at each confirmed ad boundary.
test('Prime Conceal: external mute reset is respected until the next ad break', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    assert.equal(page.media.muted, true);
    page.media.muted = false;
    await tick(1300);
    assert.equal(page.media.muted, false, 'do not fight an external audio reset');
    assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true]);
    endAd(page);
    await tick(1300);
    assert.equal(page.media.muted, false);
    const label = page.document.createElement('span');
    label.id = 'label';
    label.textContent = 'Ad 1 of 2 0:15';
    page.root.querySelector('.atvwebplayersdk-player-container').append(label);
    await tick(1300);
    assert.equal(page.media.muted, true, 'new break has independent mute state');
    endAd(page);
    await tick(1300);
    assert.equal(page.media.muted, false);
    assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true, false, true, false]);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.currentTime, 0);
  } finally {
    page.close();
  }
});

test('Prime Conceal: audio that was muted before an ad stays muted after it', async () => {
  const page = modePlayer('conceal', { ad: false });
  try {
    page.media.muted = true;
    const label = page.document.createElement('span');
    label.id = 'label';
    label.textContent = 'Ad 1 of 2 0:15';
    page.root.querySelector('.atvwebplayersdk-player-container').append(label);
    await tick(1300);
    assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true]);
    endAd(page);
    await tick(1300);
    assert.equal(page.media.muted, true, 'preserve preexisting mute preference');
    assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true, false]);
  } finally {
    page.close();
  }
});


// QF-PRIME-ADS-015: explicit recovery never changes the provider timeline.
test('Prime Conceal: Show player restores audio for this break only', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    assert.equal(page.media.muted, true);
    page.window.__stillfeed.primeRevealPlayer(currentCover(page));
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
    assert.equal(page.media.currentTime, 0);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.pauses(), 0);
    endAd(page);
    await tick(1300);
    const label = page.document.createElement('span');
    label.id = 'label';
    label.textContent = 'Ad 1 of 2 0:15';
    page.root.querySelector('.atvwebplayersdk-player-container').append(label);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
  } finally { page.close(); }
});


// QF-PRIME-ADS-016: the native cover lease is renewed only for an active concealed break.
test('Prime Conceal: cover heartbeat stops after explicit reveal', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(3500);
    assert.ok(page.msgs('primeCoverHeartbeat').length >= 1);
    page.window.__stillfeed.primeRevealPlayer(currentCover(page));
    const count = page.msgs('primeCoverHeartbeat').length;
    await tick(2600);
    assert.equal(page.msgs('primeCoverHeartbeat').length, count);
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});

test('Prime Conceal: cover heartbeat stops when the ad signal clears', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(3500);
    assert.ok(page.msgs('primeCoverHeartbeat').length >= 1);
    endAd(page);
    await tick(1300);
    const count = page.msgs('primeCoverHeartbeat').length;
    await tick(2200);
    assert.equal(page.msgs('primeCoverHeartbeat').length, count);
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});



// QF-PRIME-ADS-018: countdown parsing and continuous ad-pod concealment.
test('Prime countdown: invalid seconds are ignored', async () => {
  const page = pillPlayer('<span>Ad</span><div class="atvwebplayersdk-ad-timer-text">0:99</div>');
  try {
    assert.match(await startOf(page), /countdown=none/);
  } finally { page.close(); }
});

test('Prime countdown: accessible timer label is supported', async () => {
  const page = pillPlayer('<span>Ad</span><div class="atvwebplayersdk-ad-timer-text" aria-label="0:42">Remaining</div>');
  try {
    assert.match(await startOf(page), /countdown=42s/);
  } finally { page.close(); }
});

test('Prime Conceal: consecutive segments with continuous ad evidence retain one cover', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1300);
    assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true]);
    page.root.getElementById('label').textContent = 'Ad 1 of 2 0:01';
    await tick(700);
    page.root.getElementById('label').textContent = 'Ad 2 of 2 0:15';
    await tick(1300);
    assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true]);
    assert.equal(page.media.muted, true);
    endAd(page);
    await tick(1300);
    assert.deepEqual(page.msgs('primeAdCover').map(m => m.active), [true, false]);
    assert.equal(page.media.muted, false);
    assert.equal(page.media.playbackRate, 1);
  } finally { page.close(); }
});


// Single-mode Prime regression coverage.
test('Prime: explicit enabled Skip Ad takes precedence over disabled or unrelated controls', async () => {
  const page = load2(player({ extra:
    '<button id="disabled" class="skip-button" disabled>Skip Ad</button>' +
    '<button id="unrelated" class="skip-button">Continue</button>' +
    '<button id="available" aria-label="Skip Ad">Skip Ad</button>' }));
  try {
    await tick(1300);
    assert.equal(page.presses('disabled'), 0);
    assert.equal(page.presses('unrelated'), 0);
    assert.equal(page.presses('available'), 1);
  } finally { page.close(); }
});

test('Prime Standard: shared strict setting never produces notice or changes playback', async () => {
  const page = modePlayer('standard');
  try {
    page.window.__stillfeed.setStrictAdFree(true);
    await tick(1300);
    assert.equal(page.msgs('adNotice').length, 0);
    assert.equal(page.msgs('primeAdCover').length, 0);
    assert.equal(page.msgs('primeAdStop').length, 0);
    assert.equal(page.pauses(), 0);
    assert.equal(page.media.muted, false);
    assert.equal(page.media.playbackRate, 1);
  } finally { page.close(); }
});

test('Prime: standalone promotional offers are filtered without hiding subscription management', async () => {
  const page = load({ url: URL, rules: defaultRules('amazon_prime'),
    html: '<a id="offer" href="#">Try Prime for Free</a>' +
      '<a id="adfree" href="#">Try Prime Video Ad-Free</a>' +
      '<a id="manage" href="#">Manage subscription</a>' +
      '<a id="play" href="#">Watch for free</a>' });
  try {
    await tick();
    const hidden = id => page.document.getElementById(id).hasAttribute('data-stillfeed-hidden');
    assert.ok(hidden('offer'));
    assert.ok(hidden('adfree'));
    assert.ok(!hidden('manage'));
    assert.ok(!hidden('play'));
  } finally { page.close(); }
});


// QF-PRIME-STALL-018: diagnostic ownership follows the selected media.
test('Prime trace: unrelated play does not replace selected media diagnostics', async () => {
  const page = modePlayer('standard');
  try {
    await tick(1300);
    const preview = page.document.createElement('video');
    Object.defineProperty(preview, 'paused', { value: false, configurable: true });
    page.document.body.prepend(preview);
    await preview.play();
    await tick(1300);
    const before = primeLines(page).length;
    preview.currentTime = 97;
    preview.dispatchEvent(new page.window.Event('waiting'));
    page.media.currentTime = 23;
    page.media.dispatchEvent(new page.window.Event('waiting'));
    const lines = primeLines(page).slice(before);
    assert.ok(lines.some(l => l.includes('event=waiting') && l.includes('t=23s')));
    assert.ok(!lines.some(l => l.includes('t=97s')));
  } finally { page.close(); }
});

test('Prime trace: replacement owns diagnostics after original media disconnects', async () => {
  const page = modePlayer('standard');
  try {
    await tick(1300);
    const replacement = page.document.createElement('video');
    Object.defineProperty(replacement, 'paused', { value: false, configurable: true });
    page.media.replaceWith(replacement);
    await tick(1300);
    const before = primeLines(page).length;
    page.media.currentTime = 91;
    page.media.dispatchEvent(new page.window.Event('waiting'));
    replacement.currentTime = 17;
    replacement.dispatchEvent(new page.window.Event('waiting'));
    const lines = primeLines(page).slice(before);
    assert.ok(!lines.some(l => l.includes('t=91s')));
    assert.ok(lines.some(l => l.includes('event=waiting') && l.includes('t=17s')));
  } finally { page.close(); }
});


// QF-PRIME-STALL-019: an accessible label must not mask the visible timer.
test('Prime countdown: visible time survives an accessible label without time', async () => {
  const page = pillPlayer('<span aria-label="Ad">Ad 0:37</span>');
  try {
    assert.match(await startOf(page), /countdown=37s/);
  } finally { page.close(); }
});

test('Prime countdown: accessible time remains preferred when both are present', async () => {
  const page = pillPlayer('<span aria-label="Ad 0:42">Ad 0:41</span>');
  try {
    assert.match(await startOf(page), /countdown=42s/);
  } finally { page.close(); }
});


// QF-PRIME-STALL-020: relinquish mute ownership without overwriting external audio changes.
test('Prime Conceal: external unmute survives immediate reveal of originally muted media', async () => {
  const page = modePlayer('conceal', { ad: false });
  try {
    page.media.muted = true;
    const label = page.document.createElement('span');
    label.id = 'label';
    label.textContent = 'Ad 1 of 2 0:15';
    page.root.querySelector('.atvwebplayersdk-player-container').append(label);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
    page.media.muted = false;
    page.window.__stillfeed.primeRevealPlayer(currentCover(page));
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});

test('Prime Conceal: replacement restores old media without overriding its external unmute', async () => {
  const page = modePlayer('conceal', { ad: false });
  try {
    page.media.muted = true;
    const label = page.document.createElement('span');
    label.id = 'label';
    label.textContent = 'Ad 1 of 2 0:15';
    page.root.querySelector('.atvwebplayersdk-player-container').append(label);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
    const replacement = page.document.createElement('video');
    Object.defineProperty(replacement, 'paused', { value: false, configurable: true });
    page.media.muted = false;
    page.media.replaceWith(replacement);
    await tick(1300);
    assert.equal(page.media.muted, false);
    assert.equal(replacement.muted, true);
    endAd(page);
    await tick(1300);
    assert.equal(replacement.muted, false);
  } finally { page.close(); }
});


// QF-PRIME-STALL-023: countdown optimization must not remove UI data.
test('Prime Conceal: countdown remains available with diagnostics disabled', async () => {
  const page = modePlayer('conceal', { diagnostics: false });
  try {
    await tick(1300);
    const cover = page.msgs('primeAdCover').find(m => m.active);
    assert.ok(cover);
    assert.equal(cover.seconds, 15);
    assert.equal(primeLines(page).length, 0);
    endAd(page);
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});

test('Prime Conceal: switching mode mid-break reads the current countdown', async () => {
  const page = modePlayer('standard', { diagnostics: false });
  try {
    await tick(1300);
    assert.equal(page.msgs('primeAdCover').length, 0);
    page.root.getElementById('label').textContent = 'Ad 1 of 2 0:08';
    page.window.__stillfeed.setPrimeAdMode('conceal');
    await tick(1300);
    const cover = page.msgs('primeAdCover').find(m => m.active);
    assert.ok(cover);
    assert.equal(cover.seconds, 8);
    assert.equal(primeLines(page).length, 0);
    assert.equal(page.media.currentTime, 0);
    assert.equal(page.media.playbackRate, 1);
  } finally { page.close(); }
});


// QF-PRIME-STALL-025: elapsed stall time must belong to the cached selected player.
test('Prime trace: unrelated preview play cannot mask a stalled selected player', { timeout: 20000 }, async () => {
  const page = modePlayer('standard', { ad: false });
  try {
    await tick(1300);
    page.media.dispatchEvent(new page.window.Event('waiting'));
    const preview = page.document.createElement('video');
    Object.defineProperty(preview, 'paused', { value: false, configurable: true });
    page.document.body.prepend(preview);
    await preview.play();
    for (let i = 0; i < 11; i++) {
      preview.currentTime += 1;
      preview.dispatchEvent(new page.window.Event('timeupdate'));
      await tick(1000);
    }
    assert.equal(primeLines(page).filter(l => l.includes('event=deadlock-suspect')).length, 1);
    page.media.currentTime += 1;
    page.media.dispatchEvent(new page.window.Event('timeupdate'));
    await tick(1300);
    assert.ok(primeLines(page).some(l => l.includes('event=deadlock-cleared')));
  } finally { page.close(); }
});


// QF-PRIME-SKIPPER-001: uploaded desktop skipper compatibility.
test('Prime: alternate webPlayerSDKContainer and AdTimer markup is detected', async () => {
  const page = load2('<div class="webPlayerSDKContainer"><video></video><div class="AdTimer">0:15</div><button aria-label="Skip Ad">Skip Ad</button></div>');
  try {
    await tick(1300);
    assert.ok(adLines(page).some(l => l.includes('ad=yes')));
  } finally { page.close(); }
});

test('Prime experimental acceleration: ready media is restored when the ad ends', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    page.media.playbackRate = 1.25;
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    assert.equal(page.media.muted, true);
    assert.equal(page.media.currentTime, 0);
    endAd(page);
    await tick(1300);
    assert.equal(page.media.playbackRate, 1.25);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

test('Prime experimental acceleration: a player rate reset is respected for the break', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    page.media.playbackRate = 1;
    await tick(1300);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
    await tick(1300);
    assert.equal(page.media.playbackRate, 1);
  } finally { page.close(); }
});


// QF-PRIME-SKIPPER-002: release experimental media ownership on lifecycle changes.
test('Prime experimental acceleration: pausing releases rate and mute ownership', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    page.media.playbackRate = 1.25;
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    page.media.paused = true;
    await tick(1300);
    assert.equal(page.media.playbackRate, 1.25);
    assert.equal(page.media.muted, false);
    page.media.paused = false;
    await tick(1300);
    assert.equal(page.media.playbackRate, 1.25);
  } finally { page.close(); }
});

test('Prime experimental acceleration: replacement releases old media without modifying new media', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    const replacement = page.document.createElement('video');
    Object.defineProperty(replacement, 'paused', { value: false, configurable: true });
    Object.defineProperty(replacement, 'readyState', { value: 4, configurable: true });
    page.media.replaceWith(replacement);
    await tick(1300);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
    assert.equal(replacement.playbackRate, 1);
    assert.equal(replacement.muted, false);
  } finally { page.close(); }
});


// QF-PRIME-SKIPPER-003: observed break boundaries reset ownership.
test('Prime experimental acceleration: independent breaks restore their own original settings', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    page.media.playbackRate = 1.25;
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    endAd(page);
    await tick(1300);
    assert.equal(page.media.playbackRate, 1.25);
    assert.equal(page.media.muted, false);
    page.media.playbackRate = 1.5;
    page.media.muted = true;
    const label = page.document.createElement('span');
    label.id = 'label';
    label.textContent = 'Ad 1 of 2 0:15';
    page.root.querySelector('.atvwebplayersdk-player-container').append(label);
    page.media.currentTime += 1;
    page.media.dispatchEvent(new page.window.Event('timeupdate'));
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    endAd(page);
    await tick(1300);
    assert.equal(page.media.playbackRate, 1.5);
    assert.equal(page.media.muted, true);
  } finally { page.close(); }
});

test('Prime experimental acceleration: continuous ad evidence does not reset provider rejection', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    page.media.playbackRate = 1;
    await tick(1300);
    assert.equal(page.media.muted, false);
    page.root.getElementById('label').textContent = 'Ad 2 of 2 0:15';
    await tick(1300);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});


// QF-PRIME-SKIPPER-004: the experiment owns its own progress interval.
test('Prime experimental acceleration: earlier idle time does not trigger immediate rollback', { timeout: 20000 }, async () => {
  const page = modePlayer('standard');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    await tick(7000);
    page.window.__stillfeed.setPrimeAdMode('accelerate');
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    assert.equal(page.media.muted, true);
    await tick(6500);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

test('Prime experimental acceleration: observed position progress prevents premature rollback', { timeout: 20000 }, async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    for (let i = 0; i < 8; i++) {
      page.media.currentTime += 1;
      await tick(1000);
    }
    assert.equal(page.media.playbackRate, 16);
    endAd(page);
    await tick(1300);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});


// QF-PRIME-SKIPPER-006: diagnostic outcomes describe actual media operations.
test('Prime experimental diagnostics: rejected rate request is reported without private error text', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    Object.defineProperty(page.media, 'playbackRate', {
      configurable: true, get: () => 1, set: () => { throw new Error('private-fixture-marker'); }
    });
    await tick(1300);
    const lines = primeLines(page);
    assert.ok(lines.some(l => l.includes('event=acceleration-rejected reason=request-failed')));
    assert.ok(!lines.some(l => l.includes('private-fixture-marker')));
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

test('Prime experimental diagnostics: restoration failure reports the failed property', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4, configurable: true });
    await tick(1300);
    assert.equal(page.media.playbackRate, 16);
    Object.defineProperty(page.media, 'playbackRate', {
      configurable: true, get: () => 16, set: () => { throw new Error('private-fixture-marker'); }
    });
    endAd(page);
    await tick(1300);
    assert.ok(primeLines(page).some(l => l.includes('event=acceleration-restore-failed reason=ad-ended rate=failed audio=ok')));
    assert.ok(!primeLines(page).some(l => l.includes('private-fixture-marker')));
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

// Prime safety regressions. Advance the page's monotonic clock independently of the host test runner.
test('Prime safety: acceleration rejects rewinds and oscillation without retrying', async () => {
  let now = 100;
  const page = modePlayer('accelerate', { clock: () => now });
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    page.media.currentTime = 12;
    await tick(1250);
    assert.equal(page.media.playbackRate, 16);
    for (const position of [11, 12, 11.999]) {
      now += 3100;
      page.media.currentTime = position;
      await tick(1150);
    }
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

test('Prime safety: reveal survives a media gap until observed content', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    assert.equal(page.media.muted, true);
    page.window.__stillfeed.primeRevealPlayer(currentCover(page));
    const parent = page.media.parentElement;
    page.media.remove();
    await tick(1250);
    parent.append(page.media);
    await page.media.play();
    await tick(1250);
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').filter(m => m.active).length, 1);
    const label = page.root.getElementById('label');
    label.remove();
    await tick(1250);
    page.media.currentTime += 2;
    parent.append(label);
    await tick(1250);
    assert.equal(page.media.muted, true);
  } finally { page.close(); }
});

test('Prime safety: strict resume cannot play a replacement', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    assert.equal(page.pauses(), 1);
    const next = page.document.createElement('video');
    let plays = 0;
    next.play = async () => { plays++; };
    page.media.replaceWith(next);
    await tick(1250);
    page.window.__stillfeed.primeResume(currentStop(page));
    assert.equal(plays, 0);
  } finally { page.close(); }
});

test('Prime safety: strict resume is single use even while play is pending', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    let plays = 0;
    page.media.play = () => { plays++; return new Promise(() => {}); };
    page.window.__stillfeed.primeResume(currentStop(page));
    page.window.__stillfeed.primeResume(currentStop(page));
    assert.equal(plays, 1);
  } finally { page.close(); }
});

test('Prime safety: same settings revision cannot reverse a disable', async () => {
  const page = modePlayer('conceal');
  try {
    const api = page.window.__stillfeed;
    deliverSettings(api, 'standard', false, 12);
    deliverSettings(api, 'conceal', true, 12);
    await tick(1250);
    assert.equal(page.media.muted, false);
    deliverSettings(api, 'conceal', true, 13);
    await tick(1250);
    assert.equal(page.media.muted, true);
  } finally { page.close(); }
});

test('Prime safety: strict resume rechecks the ad before the next observer tick', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    assert.equal(page.pauses(), 1);
    let plays = 0;
    page.media.play = async () => { plays++; };
    endAd(page);
    page.window.__stillfeed.primeResume(currentStop(page));
    assert.equal(plays, 0);
    assert.equal(page.msgs('primeAdStop').at(-1).active, false);
  } finally { page.close(); }
});

for (const [name, values, rate] of [
  ['real-time countdown', [13, 11], 1],
  ['fast countdown', [9, 3], 16],
  ['new ad countdown', [13, 30], 16]
]) {
  test('Prime safety: verify acceleration against ' + name, async () => {
    let now = 100;
    const page = modePlayer('accelerate', { clock: () => now, diagnostics: false });
    try {
      Object.defineProperty(page.media, 'readyState', { value: 4 });
      await tick(1250);
      assert.equal(page.media.playbackRate, 16);
      for (const seconds of values) {
        now += 2000;
        page.media.currentTime += 32;
        page.root.getElementById('label').textContent = 'Ad 1 of 2 0:' + String(seconds).padStart(2, '0');
        await tick(1200);
      }
      assert.equal(page.media.playbackRate, rate);
      assert.equal(page.media.muted, rate === 16);
    } finally { page.close(); }
  });
}

test('Prime safety: absolute deadline releases a progressing experiment at the monotonic limit', async () => {
  let now = 10;
  const page = modePlayer('accelerate', { clock: () => now });
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    await tick(1250);
    assert.equal(page.media.playbackRate, 16);
    now += 300000;
    page.media.currentTime += 1;
    await tick(1250);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

// V6.13. A failed public media operation disables only acceleration in this document.
for (const failure of ['request', 'restore', 'mute']) {
  test('Prime quarantine: ' + failure + ' failure leaves future breaks alone but preserves Skip', async () => {
    const page = modePlayer('accelerate');
    try {
      let rate = 1, requests = 0;
      Object.defineProperties(page.media, {
        readyState: { value: 4 },
        playbackRate: { get: () => rate, set(value) {
          if (value === 16) requests++;
          if (failure === 'request' && value === 16) return;
          if (failure === 'restore' && value === 1) return;
          rate = value;
        }}
      });
      if (failure === 'mute') Object.defineProperty(page.media, 'muted', { get: () => false, set() {} });
      await tick(1250);
      assert.equal(requests, 1);
      if (failure === 'mute') assert.equal(rate, 1, 'mute refusal must immediately roll back the rate');
      const label = page.root.getElementById('label');
      const parent = label.parentElement;
      label.remove();
      await tick(1250);
      assert.equal(page.media.muted, false);
      rate = 1; // Provider recovers independently.
      parent.append(label);
      await tick(1250);
      assert.equal(requests, 1, 'do not repeat a failed experiment');
      const button = page.document.createElement('button');
      button.textContent = 'Skip Ad';
      let clicks = 0;
      button.onclick = () => clicks++;
      parent.append(button);
      await tick(1250);
      assert.equal(clicks, 1);
    } finally { page.close(); }
  });
}

function currentStop(page) {
  return page.msgs('primeAdStop').filter(m => m.active).at(-1)?.stopID;
}

test('Prime coordinator: delayed Watch ad cannot resume a later break on the same video', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    const first = currentStop(page);
    const label = page.root.getElementById('label');
    const parent = label.parentElement;
    label.remove();
    page.media.paused = false;
    await tick(1250);
    parent.append(label);
    await tick(1250);
    assert.equal(page.pauses(), 2);
    let plays = 0;
    page.media.play = async () => { plays++; };
    const api = page.window.__stillfeed;
    api.primeResume(first);
    api.primeResume();
    assert.equal(plays, 0);
    const second = currentStop(page);
    assert.equal(typeof second, 'string');
    assert.notEqual(first, second);
    api.primeResume(second);
    api.primeResume(second);
    assert.equal(plays, 1);
  } finally { page.close(); }
});

test('Prime coordinator: reentrant mode change during pause cancels the pending stop', async () => {
  const page = modePlayer('strict');
  try {
    let pauses = 0;
    page.media.pause = () => {
      pauses++;
      page.media.paused = true;
      page.window.__stillfeed.setPrimeAdMode('standard');
    };
    await tick(1250);
    assert.equal(pauses, 1);
    assert.ok(!page.msgs('primeAdStop').some(m => m.active));
  } finally { page.close(); }
});

test('Prime coordinator: Skip ending a concealed break clears the cover in the click turn', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    assert.equal(page.media.muted, true);
    const button = page.document.createElement('button');
    button.textContent = 'Skip Ad';
    button.onclick = () => { endAd(page); button.remove(); };
    page.media.parentElement.append(button);
    let observed;
    const click = button.click.bind(button);
    button.click = () => {
      click();
      page.window.queueMicrotask(() => { observed = page.media.muted; });
    };
    await tick(1250);
    assert.equal(observed, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});

test('Prime coordinator: resume closes its own stop before a synchronous player teardown', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    const id = currentStop(page);
    assert.equal(typeof id, 'string');
    page.media.play = () => {
      page.window.__stillfeed.setPrimeAdMode('standard');
      throw new Error('synthetic player teardown');
    };
    page.window.__stillfeed.primeResume(id);
    assert.deepEqual(page.msgs('primeAdStop').map(m => [m.active, m.stopID]), [[true, id], [false, id]]);
  } finally { page.close(); }
});

test('Prime guard: duplicate Skip controls defer until one remains', async () => {
  const page = load2(player({ extra: '<button id="a" aria-label="Skip Ad"></button><button id="b">Skip Ad</button>' }));
  try {
    assert.equal(page.presses('a') + page.presses('b'), 0);
    page.document.getElementById('a').remove();
    await tick(1250);
    assert.equal(page.presses('b'), 1);
  } finally { page.close(); }
});

test('Prime guard: program text, invisible ancestors and nested players cannot borrow ad evidence', () => {
  for (const extra of [
    '<button id="bad" aria-label="Skip Ad">Skip Recap</button>',
    '<div style="opacity:0"><button id="bad">Skip Ad</button></div>',
    '<div aria-hidden="true"><button id="bad">Skip Ad</button></div>',
    '<div class="webPlayerSDKContainer"><button id="bad">Skip Ad</button></div>'
  ]) {
    const page = load2(player({ extra }));
    try { assert.equal(page.presses('bad'), 0, extra); } finally { page.close(); }
  }
});

test('Prime guard: nested ad label cannot authorize an outer player Skip', () => {
  const page = load2(player({ ad: false, extra:
    '<div class="webPlayerSDKContainer"><span>Ad 0:25</span></div><button id="bad">Skip Ad</button>' }));
  try { assert.equal(page.presses('bad'), 0); } finally { page.close(); }
});

test('Prime guard: two active players block Skip until one is unambiguous', async () => {
  let clicks = 0;
  const page = load({
    url: URL, rules: defaultRules('amazon_prime'),
    html: player({ skip: '<button>Skip Ad</button>' }) + player({ ad: false }),
    beforeBoot(w) {
      for (const media of w.document.querySelectorAll('video')) {
        Object.defineProperty(media, 'paused', { value: false, writable: true });
      }
      w.document.addEventListener('click', () => clicks++);
    }
  });
  try {
    assert.equal(clicks, 0);
    page.document.querySelectorAll('video')[1].paused = true;
    await tick(1250);
    assert.equal(clicks, 1);
  } finally { page.close(); }
});

test('Prime guard: competing playback releases existing concealment and leaves both videos audible', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    assert.equal(page.media.muted, true);
    page.document.body.insertAdjacentHTML('beforeend', player({ ad: false }));
    const other = page.document.querySelector('video');
    Object.defineProperty(other, 'paused', { value: false });
    await tick(1250);
    assert.equal(page.media.muted, false);
    assert.equal(other.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});

test('Prime guard: new competing playback invalidates Strict resume before observer delivery', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    const id = currentStop(page);
    assert.ok(id);
    page.document.body.insertAdjacentHTML('beforeend', player({ ad: false }));
    Object.defineProperty(page.document.querySelector('video'), 'paused', { value: false });
    let plays = 0;
    page.media.play = async () => { plays++; };
    page.window.__stillfeed.primeResume(id);
    assert.equal(plays, 0);
  } finally { page.close(); }
});

test('Prime guard: a detached control cannot be clicked after ad detection', () => {
  let clicks = 0, detached = false;
  const page = load({
    url: URL, rules: defaultRules('amazon_prime'), html: player({ skip: '<button id="skip">Skip Ad</button>' }),
    beforeBoot(w) {
      const button = w.document.getElementById('skip');
      button.onclick = () => clicks++;
      w.webkit.messageHandlers.stillfeed.postMessage = msg => {
        if (msg.type === 'adMetric' && msg.event === 'detected') {
          button.remove();
          detached = true;
        }
      };
    }
  });
  try {
    assert.equal(detached, true);
    assert.equal(clicks, 0);
  } finally { page.close(); }
});

test('Prime guard: a disabled shadow host does not compete with an enabled sibling', () => {
  let disabledClicks = 0, enabledClicks = 0;
  const page = load({
    url: URL, rules: defaultRules('amazon_prime'),
    html: player({ extra: '<div id="inactive" aria-disabled="true"></div><button id="ok">Skip Ad</button>' }),
    beforeBoot(w) {
      const root = w.document.getElementById('inactive').attachShadow({ mode: 'open' });
      root.innerHTML = '<button aria-label="Skip Ad">Skip Ad</button>';
      root.querySelector('button').onclick = () => disabledClicks++;
      w.document.getElementById('ok').onclick = () => enabledClicks++;
    }
  });
  try {
    assert.equal(disabledClicks, 0);
    assert.equal(enabledClicks, 1);
  } finally { page.close(); }
});

test('Prime guard: a Skip wrapper and its actual button count as one action', () => {
  const page = load2(player({ extra: '<div class="skipelement-button"><button id="action">Skip Ad</button></div>' }));
  try { assert.equal(page.presses('action'), 1); } finally { page.close(); }
});

// V6.06 session fencing and user intent. Each test reproduced a defect before the fix.
function currentCover(page) {
  return page.msgs('primeAdCover').filter(m => m.active).at(-1)?.coverID;
}
function restartAd(page) {
  const label = page.document.createElement('span');
  label.id = 'label';
  label.textContent = 'Ad 1 of 2 0:15';
  page.root.querySelector('.atvwebplayersdk-player-container').append(label);
}

test('Prime fence: a delayed Show player from an earlier break cannot reveal a later break', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    const first = currentCover(page);
    assert.equal(typeof first, 'string');
    endAd(page);
    await tick(1250);
    assert.equal(page.media.muted, false);
    restartAd(page);
    await tick(1250);
    const second = currentCover(page);
    assert.equal(typeof second, 'string');
    assert.notEqual(first, second);
    const api = page.window.__stillfeed;
    api.primeRevealPlayer(first);
    api.primeRevealPlayer();
    assert.equal(page.media.muted, true, 'a stale or untagged reveal is ignored');
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
    api.primeRevealPlayer(second);
    assert.equal(page.media.muted, false);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
  } finally { page.close(); }
});

test('Prime fence: playing and then pausing after a Strict stop spends Watch ad', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    const id = currentStop(page);
    assert.equal(typeof id, 'string');
    let plays = 0;
    page.media.play = async () => { plays++; };
    // The person starts the provider's own player, then pauses it deliberately.
    page.media.paused = false;
    page.media.dispatchEvent(new page.window.Event('play'));
    page.media.paused = true;
    page.media.dispatchEvent(new page.window.Event('pause'));
    page.window.__stillfeed.primeResume(id);
    assert.equal(plays, 0, 'a late Watch ad never overrides a manual pause');
    assert.deepEqual(page.msgs('primeAdStop').map(m => [m.active, m.stopID]), [[true, id], [false, id]]);
    await tick(1250);
    assert.equal(page.pauses(), 1, 'the break is not paused again');
    assert.equal(plays, 0);
  } finally { page.close(); }
});

test('Prime fence: switching title ends the break and invalidates its Strict stop', async () => {
  const page = modePlayer('strict');
  try {
    await tick(1250);
    const id = currentStop(page);
    let plays = 0;
    page.media.play = async () => { plays++; };
    page.window.history.pushState({}, '', '/detail/0XYZ/');
    assert.deepEqual(page.msgs('primeAdStop').map(m => [m.active, m.stopID]), [[true, id], [false, id]]);
    page.window.__stillfeed.primeResume(id);
    assert.equal(plays, 0, 'a stop from the previous title never starts the next one');
    // A query-only update on the same title keeps the break.
    page.window.history.replaceState({}, '', '/detail/0XYZ/?autoplay=1');
    assert.equal(page.msgs('primeAdStop').length, 2);
  } finally { page.close(); }
});

test('Prime fence: Show player does not carry over to another title', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    page.window.__stillfeed.primeRevealPlayer(currentCover(page));
    await tick(1250);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false, 'reveal holds within the title');
    page.window.history.pushState({}, '', '/detail/0XYZ/');
    await tick(1250);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true, 'the next title starts a fresh break');
  } finally { page.close(); }
});

// V6.07 transactions and compensation: restore only what this break still owns.
function userSets(page, media, props) {
  Object.assign(media, props);
  if ('muted' in props) media.dispatchEvent(new page.window.Event('volumechange'));
  if ('playbackRate' in props) media.dispatchEvent(new page.window.Event('ratechange'));
}

test('Prime compensation: a user unmute then mute between checks is never overwritten (Conceal)', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    assert.equal(page.media.muted, true);
    userSets(page, page.media, { muted: false });
    userSets(page, page.media, { muted: true });
    await tick(1250);
    endAd(page);
    await tick(1250);
    assert.equal(page.media.muted, true, 'the newer user mute survives the end of the break');
    assert.equal(page.msgs('primeAdCover').at(-1).active, false, 'the cover is still released');
  } finally { page.close(); }
});

test('Prime compensation: a user mute choice during acceleration survives while the rate is restored', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    await tick(1250);
    assert.equal(page.media.playbackRate, 16);
    assert.equal(page.media.muted, true);
    userSets(page, page.media, { muted: false });
    userSets(page, page.media, { muted: true });
    endAd(page);
    await tick(1250);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, true, 'the newer user mute is kept');
  } finally { page.close(); }
});

test('Prime compensation: a user rate choice during acceleration is kept and audio is restored', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    await tick(1250);
    userSets(page, page.media, { playbackRate: 1.5 });
    userSets(page, page.media, { playbackRate: 16 });
    endAd(page);
    await tick(1250);
    assert.equal(page.media.playbackRate, 16, 'a rate the person chose after our write is not reverted');
    assert.equal(page.media.muted, false);
  } finally { page.close(); }
});

test('Prime compensation: a throwing rate setter on restore still restores audio and quarantines', async () => {
  const page = modePlayer('accelerate');
  try {
    let rate = 1;
    Object.defineProperties(page.media, {
      readyState: { value: 4 },
      playbackRate: { get: () => rate, set(value) { if (value !== 16) throw new Error('rejected'); rate = value; } }
    });
    await tick(1250);
    assert.equal(rate, 16);
    endAd(page);
    await tick(1250);
    assert.equal(page.media.muted, false, 'cleanup continues past the failed property');
    assert.ok(primeLines(page).some(l => l.includes('acceleration-restore-failed') && l.includes('audio=ok')));
  } finally { page.close(); }
});

test('Prime compensation: one throwing element does not block restoring the other (Conceal)', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    const next = page.document.createElement('video');
    Object.defineProperty(next, 'paused', { value: false, writable: true, configurable: true });
    page.root.querySelector('.atvwebplayersdk-player-container').append(next);
    page.media.paused = true;
    await tick(1250);
    assert.equal(next.muted, true);
    let muted = true;
    Object.defineProperty(next, 'muted', { get: () => muted, set() { throw new Error('rejected'); } });
    page.media.muted = true;
    endAd(page);
    await tick(1250);
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
    assert.equal(muted, true);
  } finally { page.close(); }
});

// V6.08 monitoring: twelve correlated signals; absent signals are unknown and never evidence.
const SIGNALS = ['elapsed', 'position', 'countdown', 'frames', 'audio', 'buffer', 'player', 'navigation',
  'intent', 'lifecycle', 'pressure', 'age'];
function withFrames(page, start = 100) {
  const counter = { frames: start };
  page.media.getVideoPlaybackQuality = () => ({ totalVideoFrames: counter.frames });
  return counter;
}
function setVisibility(page, value) {
  Object.defineProperty(page.document, 'visibilityState', { get: () => value, configurable: true });
}

test('Prime monitor: twelve signals with unknown for missing APIs and throwing getters', async () => {
  const page = modePlayer('conceal');
  try {
    Object.defineProperty(page.media, 'readyState', { get() { throw new Error('gone'); } });
    await tick(1250);
    const signals = JSON.parse(JSON.stringify(page.window.__stillfeed.primeSignals()));
    assert.deepEqual(Object.keys(signals).sort(), SIGNALS.slice().sort());
    assert.equal(signals.frames, 'unknown', 'no getVideoPlaybackQuality in this engine');
    assert.equal(signals.buffer, 'unknown', 'a throwing getter is unknown, not an error');
    assert.equal(signals.pressure, 'unknown');
    assert.match(signals.countdown, /^(known|unknown)$/, 'Conceal reads the countdown only on its heartbeat');
    assert.equal(signals.audio, 'muted');
    assert.equal(signals.player, 'unique');
    for (const value of Object.values(signals)) assert.match(value, /^[a-z<>=0-9-]+$/, 'enums only, no page data');
  } finally { page.close(); }
});

test('Prime monitor: no intervention starts while the page is hidden', async () => {
  const page = modePlayer('accelerate');
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    setVisibility(page, 'hidden');
    await tick(1250);
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
    assert.equal(page.window.__stillfeed.primeSignals().lifecycle, 'hidden');
    setVisibility(page, 'visible');
    await tick(1250);
    assert.equal(page.media.playbackRate, 16);
  } finally { page.close(); }
  const strict = modePlayer('strict');
  try {
    setVisibility(strict, 'hidden');
    await tick(1250);
    assert.equal(strict.pauses(), 0, 'a hidden page is never paused');
    setVisibility(strict, 'visible');
    await tick(1250);
    assert.equal(strict.pauses(), 1);
  } finally { strict.close(); }
});

test('Prime monitor: advancing position with no presented frames releases acceleration', async () => {
  let now = 1000;
  const page = modePlayer('accelerate', { clock: () => now });
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    const counter = withFrames(page);
    await tick(1250);
    assert.equal(page.media.playbackRate, 16);
    await tick(1250);
    assert.equal(page.media.playbackRate, 16, 'fast checks on a frozen clock are not a stall');
    for (let i = 0; i < 4; i++) {
      now += 2000;
      page.media.currentTime += 2;
      counter.frames += 30;
      await tick(1100);
    }
    assert.equal(page.media.playbackRate, 16, 'presented frames keep the experiment eligible');
    for (let i = 0; i < 4; i++) {
      now += 2000;
      page.media.currentTime += 2;
      await tick(1100);
    }
    assert.equal(page.media.playbackRate, 1);
    assert.equal(page.media.muted, false);
    assert.ok(primeLines(page).some(l => l.includes('acceleration-reverted') && l.includes('reason=frames-stuck')));
  } finally { page.close(); }
});

test('Prime monitor: a frozen picture behind the cover reveals the player', async () => {
  let now = 1000;
  const page = modePlayer('conceal', { clock: () => now });
  try {
    withFrames(page);
    await tick(1250);
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
    for (let i = 0; i < 4; i++) {
      now += 2000;
      page.media.currentTime += 2;
      await tick(1100);
    }
    assert.equal(page.msgs('primeAdCover').at(-1).active, false);
    assert.equal(page.media.muted, false);
    assert.ok(primeLines(page).some(l => l.includes('handling-end') && l.includes('reason=frames-stuck')));
  } finally { page.close(); }
});

test('Prime monitor: a background gap is unknown time, not a frozen picture', async () => {
  let now = 1000;
  const page = modePlayer('accelerate', { clock: () => now });
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    const counter = withFrames(page);
    await tick(1250);
    assert.equal(page.media.playbackRate, 16);
    now += 20000; // timers suspended while the app was in the background
    page.media.currentTime += 20;
    await tick(1100);
    assert.equal(page.window.__stillfeed.primeSignals().elapsed, 'gap');
    assert.equal(page.window.__stillfeed.primeSignals().countdown, 'known');
    for (let i = 0; i < 2; i++) {
      now += 1000;
      page.media.currentTime += 1;
      counter.frames += 30;
      await tick(1100);
    }
    assert.equal(page.media.playbackRate, 16);
  } finally { page.close(); }
});

// V6.09 watchdog: the page clears or renews every native stall report; nothing reloads or plays.
function stalledPage() {
  const page = shadowPlayer({ ad: false, skip: false });
  at(page.media, 30);
  page.media.play();
  page.media.dispatchEvent(new page.window.Event('stalled'));
  page.stalls = () => page.messages.filter(m => m.type === 'primeStall').map(m => m.active);
  return page;
}

test('Prime watchdog: closing the player while stuck clears the native stall report', { timeout: 30000 }, async () => {
  const page = stalledPage();
  try {
    await tick(11500);
    assert.equal(page.stalls()[0], true);
    page.media.remove();
    await tick(1300);
    assert.equal(page.stalls().at(-1), false, 'no media, no stuck banner');
  } finally { page.close(); }
});

test('Prime watchdog: leaving the page while stuck clears the native stall report', { timeout: 30000 }, async () => {
  const page = stalledPage();
  try {
    await tick(11500);
    page.window.dispatchEvent(new page.window.Event('pagehide'));
    assert.equal(page.stalls().at(-1), false);
  } finally { page.close(); }
});

test('Prime watchdog: a continuing stall renews its report as a lease', { timeout: 30000 }, async () => {
  const page = stalledPage();
  try {
    await tick(11500);
    const first = page.stalls().length;
    await tick(5600);
    assert.ok(page.stalls().length > first, 'renewed while still stuck');
    assert.ok(page.stalls().every(Boolean));
    assert.equal(page.media.currentTime, 30, 'never seeked');
  } finally { page.close(); }
});

// V6.10 classification: localized labels and controls inside Prime's player; segments within one break.
function labelled(text, extra = '') {
  return `<div class="atvwebplayersdk-player-container"><video id="media"></video>
    <span id="label">${text}</span>${extra}</div>`;
}
const adEnded = page => page.messages.some(m => m.type === 'debug' && /\[QF-AD\].*ad=no/.test(m.message));
const adSeen = page => adLines(page).some(l => l.includes('ad=yes'));

for (const text of ['Anuncio 1 de 2 0:15', 'Werbung 0:15', 'Publicité · 0:20', 'Pubblicità 1 di 3 0:30',
  'Anúncio 0:12', 'Advertentie 1 van 2 0:15', 'Reklama 0:10', 'Annons 1 av 2 0:15', '広告 1/2 0:15', 'विज्ञापन 0:15']) {
  test('Prime classify: localized ad label is detected: ' + text, async () => {
    const page = load2(labelled(text));
    try {
      await page.window.document.getElementById('media').play();
      await tick(700);
      assert.ok(adSeen(page), 'ad break detected');
    } finally { page.close(); }
  });
}

for (const text of ['Ad Astra', 'Anzeige', 'Werbung für Freiheit: Dokumentation', 'Publicidad engañosa',
  'Advertisement-free with Prime', 'Reklama 2024 (film)']) {
  test('Prime classify: programme text is not an ad: ' + text, async () => {
    const page = load2(labelled(text));
    try {
      await page.window.document.getElementById('media').play();
      await tick(700);
      assert.ok(!adSeen(page), 'normal content is never classified as an ad');
    } finally { page.close(); }
  });
}

test('Prime classify: localized Skip Ad is pressed once; localized Skip Intro and Recap never', async () => {
  const controls = '<button id="intro">Intro überspringen</button><button id="recap">Passer le récapitulatif</button>' +
    '<button id="opening">Omitir introducción</button><button id="credits">イントロをスキップ</button>';
  const ad = load2(labelled('Anuncio 0:15', '<button id="skip">Omitir anuncio</button>' + controls));
  try {
    await tick(1300);
    assert.equal(ad.presses('skip'), 1);
    for (const id of ['intro', 'recap', 'opening', 'credits']) assert.equal(ad.presses(id), 0, id);
  } finally { ad.close(); }
  const content = load2(`<div class="atvwebplayersdk-player-container"><video id="media"></video>${controls}</div>`);
  try {
    await tick(1300);
    for (const id of ['intro', 'recap', 'opening', 'credits']) assert.equal(content.presses(id), 0, id);
  } finally { content.close(); }
});

test('Prime classify: ad segments are counted inside one break', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    page.root.getElementById('label').textContent = 'Ad 2 of 2 0:30';
    await tick(1250);
    const lines = primeLines(page);
    assert.equal(lines.filter(l => l.includes('event=ad-start')).length, 1, 'one break');
    assert.ok(lines.some(l => l.includes('event=ad-segment') && l.includes('segment=2') && l.includes('total=2')));
    assert.equal(page.msgs('primeAdCover').filter(m => m.active).length, 1, 'one cover for the break');
  } finally { page.close(); }
});

// V6.11 adaptive strategy: user-enabled actions only, Skip first, no retry of a rejected capability.
function countRateRequests(page) {
  let rate = 1;
  const counter = { requests: 0, reset() { rate = 1; } };
  Object.defineProperties(page.media, {
    readyState: { value: 4, configurable: true },
    playbackRate: { configurable: true, get: () => rate, set(value) { if (value === 16) counter.requests++; rate = value; } }
  });
  return counter;
}

test('Prime strategy: a rejection survives a player gap inside the same break', async () => {
  const page = modePlayer('accelerate');
  try {
    const rate = countRateRequests(page);
    await tick(1250);
    assert.equal(rate.requests, 1);
    rate.reset(); // the provider resets the speed: rejected for this break
    await tick(1250);
    assert.equal(page.media.muted, false);
    const parent = page.media.parentElement;
    page.media.remove();
    await tick(1250);
    parent.prepend(page.media);
    await page.media.play();
    await tick(1250);
    assert.equal(rate.requests, 1, 'never request a rejected capability again during the break');
    assert.equal(page.media.playbackRate, 1);
    endAd(page);
    await tick(1250);
    const label = page.document.createElement('span');
    label.id = 'label';
    label.textContent = 'Ad 1 of 1 0:20';
    parent.append(label);
    await tick(1250);
    assert.equal(rate.requests, 2, 'a new break may try once again');
  } finally { page.close(); }
});

test('Prime strategy: an inert 16x readback with a real-time countdown reports no savings', async () => {
  let now = 100;
  const page = modePlayer('accelerate', { clock: () => now });
  try {
    Object.defineProperty(page.media, 'readyState', { value: 4 });
    await tick(1250);
    assert.equal(page.media.playbackRate, 16, 'readback says 16x');
    for (const seconds of [13, 11]) {
      now += 2000;
      page.media.currentTime += 2; // real-time progress: the speed had no effect
      page.root.getElementById('label').textContent = 'Ad 1 of 2 0:' + seconds;
      await tick(1200);
    }
    assert.equal(page.media.playbackRate, 1);
    endAd(page);
    await tick(1250);
    const lines = primeLines(page);
    assert.ok(lines.some(l => l.includes('acceleration-reverted') && l.includes('reason=countdown-normal')));
    assert.ok(lines.some(l => l.includes('handling-end') && l.includes('outcome=not-removed')));
    const metrics = page.messages.filter(m => m.type === 'adMetric').map(m => m.event);
    assert.ok(!metrics.some(e => /removed|saved|accelerat/i.test(e)), 'no savings or removal is counted');
  } finally { page.close(); }
});

test('Prime strategy: an eligible Skip is preferred over acceleration', async () => {
  const page = modePlayer('accelerate', { skip: true });
  try {
    const rate = countRateRequests(page);
    await tick(1250);
    assert.equal(page.presses(), 1);
    assert.equal(rate.requests, 0, 'no experiment while the provider offers Skip');
  } finally { page.close(); }
});

test('Prime strategy: with ad handling turned off nothing acts, in any mode', async () => {
  for (const mode of ['conceal', 'strict', 'accelerate']) {
    const page = modePlayer(mode, { skip: true });
    try {
      const rate = countRateRequests(page);
      deliverSettings(page.window.__stillfeed, mode, false, 40);
      const before = page.presses();
      await tick(1250);
      assert.equal(page.presses(), before, mode + ': no Skip press');
      assert.equal(rate.requests, 0, mode);
      assert.equal(page.media.muted, false, mode);
      assert.equal(page.pauses(), 0, mode);
    } finally { page.close(); }
  }
});

// V6.13 independent capability quarantine: provider faults disable one capability for this document.
function nextBreak(page) {
  endAd(page);
  return tick(1250).then(() => { restartAd(page); return tick(1250); });
}
function muteWrites(page, behaviour) {
  let muted = false;
  const counter = { writes: 0 };
  Object.defineProperty(page.media, 'muted', { configurable: true, get: () => muted, set(value) {
    if (value) counter.writes++;
    if (value && behaviour === 'throw') throw new Error('rejected');
    if (value && behaviour === 'ignore') return;
    muted = value;
  }});
  return counter;
}

for (const behaviour of ['throw', 'ignore']) {
  test('Prime quarantine: a Conceal mute that ' + behaviour + 's is not retried on later breaks', async () => {
    const page = modePlayer('conceal');
    try {
      endAd(page);
      await tick(1250);
      const mute = muteWrites(page, behaviour);
      restartAd(page);
      await tick(1250);
      assert.equal(mute.writes, 1);
      assert.equal(page.msgs('primeAdCover').at(-1).active, true, 'the cover still works');
      await nextBreak(page);
      assert.equal(mute.writes, 1, 'the failed capability stays off in this document');
      assert.equal(page.msgs('primeAdCover').at(-1).active, true, 'other capabilities are unaffected');
      assert.ok(primeLines(page).some(l => l.includes('capability-quarantined') && l.includes('capability=mute')));
    } finally { page.close(); }
  });
}

test('Prime quarantine: a mute that freezes the ad is not repeated on the next break', { timeout: 30000 }, async () => {
  const page = modePlayer('conceal');
  try {
    await tick(8500); // no progress: past the 6 s mute stall limit
    assert.equal(page.media.muted, false);
    endAd(page);
    await tick(1250);
    page.media.currentTime += 5; // content plays again, so the next break is not frozen
    page.media.dispatchEvent(new page.window.Event('timeupdate'));
    restartAd(page);
    await tick(1250);
    assert.equal(page.media.muted, false, 'the next break is covered but not muted');
    assert.equal(page.msgs('primeAdCover').at(-1).active, true);
  } finally { page.close(); }
});

test('Prime quarantine: a failed Strict pause is not retried and Skip still works', async () => {
  const page = modePlayer('strict');
  try {
    let attempts = 0;
    page.media.pause = () => { attempts++; throw new Error('rejected'); };
    await tick(1250);
    assert.equal(attempts, 1);
    await nextBreak(page);
    assert.equal(attempts, 1, 'no second pause in this document');
    const button = page.document.createElement('button');
    button.textContent = 'Skip Ad';
    let clicks = 0;
    button.onclick = () => clicks++;
    page.media.parentElement.append(button);
    await tick(1250);
    assert.equal(clicks, 1);
  } finally { page.close(); }
});

test('Prime quarantine: a user unmute is an override, not a provider fault', async () => {
  const page = modePlayer('conceal');
  try {
    await tick(1250);
    userSets(page, page.media, { muted: false });
    await nextBreak(page);
    assert.equal(page.media.muted, true, 'the next break is muted again');
    assert.ok(!primeLines(page).some(l => l.includes('capability-quarantined')));
  } finally { page.close(); }
  const fresh = modePlayer('conceal');
  try {
    await tick(1250);
    assert.equal(fresh.media.muted, true, 'a fresh document starts clean');
  } finally { fresh.close(); }
});

// DEBUG evidence probe for live Prime markup: tokenised, never raw text, titles or URLs.
test('Prime probe: reports ad labels as tokens with masked structure and no page text', async () => {
  const page = load2(`<div class="atvwebplayersdk-player-container"><video id="media"></video>
    <span class="atvwebplayersdk-ad-timer-text">Ad 1 of 2 0:15</span>
    <span>The Secret Garden 0:15</span><a href="https://www.primevideo.com/detail/SECRET">Ad Astra</a></div>`);
  try {
    const media = page.window.document.getElementById('media');
    Object.defineProperty(media, 'paused', { value: false, configurable: true });
    await media.play();
    await tick(3300);
    const lines = primeLines(page).filter(l => l.includes('label-probe') || l.includes('probe-summary'));
    assert.ok(lines.some(l => l.includes('event=probe-summary') && l.includes('playing=1') && l.includes('player=found')));
    assert.ok(lines.some(l => l.includes('label=ad_#_of_#_#:##') && l.includes('player=inside') &&
      l.includes('span.atvwebplayersdk-ad-timer-text')));
    assert.ok(lines.some(l => l.includes('label=w_w_w_#:##')), 'other words become w');
    const all = lines.join('\n');
    assert.doesNotMatch(all, /Secret|Garden|Astra|https?:|primevideo/i);
  } finally { page.close(); }
});

// D01 (device): the live timer and "Ad" label were siblings of the matched player, not inside it.
test('Prime probe: reports where an outside label meets the player', async () => {
  const page = load2(`<div class="webPlayerSDKContainer"><div class="atvwebplayersdk-player-container"><video id="media"></video></div>
    <div class="overlay"><span class="atvwebplayersdk-ad-timer-remaining-time">0:15</span></div></div>`);
  try {
    const media = page.window.document.getElementById('media');
    Object.defineProperty(media, 'paused', { value: false, configurable: true });
    await media.play();
    await tick(3300);
    const lines = primeLines(page);
    assert.ok(lines.some(l => l.includes('event=probe-player') && l.includes('div.atvwebplayersdk-player-container<div.webPlayerSDKContainer')));
    assert.ok(lines.some(l => l.includes('label=#:##') && l.includes('player=outside') &&
      l.includes('up=1') && l.includes('meet=div.webPlayerSDKContainer') && l.includes('known=yes')), lines.join('\n'));
  } finally { page.close(); }
});

test('Prime D01: a "Play inside QuietFeed" press is logged by rule key only', async () => {
  const page = load2('<button id="here">Watch in browser</button><div id="dv-web-player"><video id="media"></video></div>');
  try {
    await tick(1300);
    assert.equal(page.presses('here'), 1);
    const line = primeLines(page).find(l => l.includes('event=rule-click'));
    assert.match(line, /rule=stay_in_quietfeed/);
    assert.doesNotMatch(line, /browser|Watch/);
  } finally { page.close(); }
});

test('Prime D01: the requested ad mode is logged as an enum', () => {
  const page = load2(player({ ad: false }));
  try {
    page.window.__stillfeed.setPrimeAdMode('accelerate');
    page.window.__stillfeed.setPrimeAdMode('bogus');
    const modes = primeLines(page).filter(l => l.includes('event=ad-mode'));
    assert.ok(modes.some(l => l.endsWith('mode=accelerate')));
    assert.ok(modes.some(l => l.endsWith('mode=standard')), 'unknown modes fall back to standard');
  } finally { page.close(); }
});

test('Prime probe: silent without diagnostics', async () => {
  const page = load2(player(), { diagnostics: false });
  try {
    await page.window.document.getElementById('media').play();
    await tick(3300);
    assert.ok(!page.messages.some(m => /probe/.test(m.message || '') || m.event === 'label-probe'));
  } finally { page.close(); }
});
