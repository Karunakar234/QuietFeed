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
