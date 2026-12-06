const test = require('node:test');
const assert = require('node:assert/strict');
const { load, tick } = require('./harness');

// Provider skip-button mode (QF-AD, Option A). Deterministic fixtures stand in for a provider's
// player: an ad indicator, a Skip control, and optional unrelated controls. No live provider markup.
const RULE = {
  platform_id: 'fixture_provider', key: 'skip_ad_button', title: 'Skip ads (fixture)', action: 'skip_ad_button',
  selectors: ['[data-fx="skip"]'], ad_selectors: ['[data-fx="ad"]'], default_on: true
};
const AD = '<div data-fx="ad">Ad</div>';

// The engine can click during boot, so the listener must exist before boot runs.
function open({ html, diagnostics = true, rules = [RULE] }) {
  const clickLog = [];
  // Providers play ads through a media element, and the engine only checks pages that have one.
  if (!/<video/.test(html)) html += '<video></video>';
  const page = load({
    url: 'https://provider.example/watch?v=1', html, rules,
    // Same order as the app: diagnostics switch before boot.
    afterEngine: w => { if (diagnostics) w.__stillfeed.setAdDiagnostics(true); },
    beforeBoot: w => {
      w.document.addEventListener('click', e => { clickLog.push(e.target.getAttribute('data-fx') || e.target.id); }, true);
    }
  });
  page.clickLog = clickLog;
  return page;
}
// Clicks recorded for one fixture key, read live so later clicks count too.
const clicks = (page, key) => ({ get n() { return page.clickLog.filter(k => k === key).length; } });
const qfAd = page => page.messages.filter(m => m.type === 'debug' && String(m.message).startsWith('[QF-AD]')).map(m => m.message);

test('clicks the visible, enabled skip control once while the ad indicator is visible', async () => {
  const page = open({ html: `${AD}<button data-fx="skip">Skip</button>` });
  const n = clicks(page, 'skip');
  await tick(300);
  assert.equal(n.n, 1);
  assert.ok(qfAd(page).some(line => line.includes('outcome=clicked')));
  page.close();
});

test('a delayed skip control is clicked once it appears', async () => {
  const page = open({ html: AD });
  await tick(300);
  assert.equal(page.document.querySelector('[data-fx="skip"]'), null);
  const button = page.document.createElement('button');
  button.setAttribute('data-fx', 'skip');
  page.document.body.appendChild(button);
  const n = clicks(page, 'skip');
  await tick(900);
  assert.equal(n.n, 1);
  page.close();
});

test('a disabled skip control is never clicked', async () => {
  const page = open({ html: `${AD}<button data-fx="skip" disabled>Skip</button>` });
  const n = clicks(page, 'skip');
  await tick(300);
  assert.equal(n.n, 0);
  assert.ok(qfAd(page).some(line => line.includes('reason=skip-disabled')));
  page.close();
});

test('a control hidden with visibility is never clicked', async () => {
  const page = open({ html: `${AD}<button data-fx="skip" style="visibility:hidden">Skip</button>` });
  const n = clicks(page, 'skip');
  await tick(300);
  assert.equal(n.n, 0);
  page.close();
});

test('an unrelated control labelled Skip is never clicked', async () => {
  const page = open({ html: `${AD}<button id="other">Skip</button>` });
  const n = clicks(page, 'other');
  await tick(300);
  assert.equal(n.n, 0, 'only the rule-named selector may be clicked');
  page.close();
});

test('no ad indicator means no click, even when a skip control is present', async () => {
  const page = open({ html: '<button data-fx="skip">Skip</button>' });
  const n = clicks(page, 'skip');
  await tick(300);
  assert.equal(n.n, 0);
  page.close();
});

test('a skip control that stays on the page is clicked once within the suppression window', async () => {
  const page = open({ html: `${AD}<button data-fx="skip">Skip</button>` });
  const n = clicks(page, 'skip');
  await tick(900);
  assert.equal(n.n, 1, 'repeated checks must not repeat the action');
  assert.ok(qfAd(page).some(line => line.includes('reason=duplicate-suppressed')));
  page.close();
});

test('the media element is untouched: no seek, speed, or mute change', async () => {
  const page = open({ html: `${AD}<video data-fx="media"></video><button data-fx="skip">Skip</button>` });
  const video = page.document.querySelector('video');
  video.currentTime = 10;
  const before = { t: video.currentTime, rate: video.playbackRate, muted: video.muted };
  await tick(400);
  assert.equal(video.currentTime, before.t);
  assert.equal(video.playbackRate, before.rate);
  assert.equal(video.muted, before.muted);
  page.close();
});

test('normal playback with no ad keeps its media state', async () => {
  const page = open({ html: '<video data-fx="media"></video>' });
  const video = page.document.querySelector('video');
  video.currentTime = 42;
  await tick(400);
  assert.equal(video.currentTime, 42);
  assert.equal(video.playbackRate, 1);
  assert.equal(video.muted, false);
  page.close();
});

test('diagnostics carry only short codes: no URL, no page text, no control text', async () => {
  const page = open({ html: `${AD}<button data-fx="skip">Skip</button>` });
  await tick(300);
  const lines = qfAd(page);
  assert.ok(lines.length > 0);
  for (const line of lines) {
    assert.doesNotMatch(line, /https?:/, 'no URLs');
    assert.doesNotMatch(line, /Skip|Ad\b/, 'no page or control text');
    assert.match(line, /^\[QF-AD\] platform=fixture_provider /);
  }
  page.close();
});

test('release builds never post diagnostics: they stay off until the app enables them', async () => {
  const page = open({ html: `${AD}<button data-fx="skip">Skip</button>`, diagnostics: false });
  await tick(300);
  assert.equal(qfAd(page).length, 0);
  page.close();
});
