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
