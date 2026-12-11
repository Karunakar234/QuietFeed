const test = require('node:test');
const assert = require('node:assert/strict');
const { load, tick } = require('./harness');

// Synthetic equivalent of RuleSet.withGlobalAdProtection; not live provider markup.
const rules = [{ platform_id: 'netflix', key: 'skip_ads', action: 'skip_ads',
  selectors: [], media_untouched: true }];
function setup(html, shadow = false) {
  const clicks = [];
  const page = load({ url: 'https://www.netflix.com/watch/123', rules,
    html: shadow ? '<div id="host"></div>' : html,
    beforeBoot: w => {
      const root = shadow ? w.document.getElementById('host').attachShadow({ mode: 'open' }) : w.document;
      if (shadow) root.innerHTML = html;
      for (const media of root.querySelectorAll('video')) {
        Object.defineProperty(media, 'paused', { value: false, configurable: true });
      }
      for (const button of root.querySelectorAll('button')) {
        button.addEventListener('click', () => clicks.push(button.id));
      }
    }
  });
  return { ...page, clicks };
}
const ad = '<span class="ad-timer">0:15</span>';
const skip = '<button id="skip" aria-label="Skip Ad">Skip Ad</button>';
test('generic: unrelated unscoped preview does not mask active player', async () => {
  const page = setup('<video id="preview"></video><div class="player"><video id="main"></video>' + ad + skip + '</div>');
  try {
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip']);
    for (const media of page.document.querySelectorAll('video')) {
      assert.equal(media.playbackRate, 1);
      assert.equal(media.muted, false);
      assert.equal(media.currentTime, 0);
    }
  } finally { page.close(); }
});
test('generic: open shadow player is discovered without play hook', async () => {
  const page = setup('<div class="player"><video></video>' + ad + skip + '</div>', true);
  try {
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip']);
  } finally { page.close(); }
});
test('generic: disabled and inert duplicates do not mask enabled Skip Ad', async () => {
  const page = setup('<div class="player"><video></video>' + ad +
    '<button id="disabled" aria-label="Skip Ad" disabled>Skip Ad</button>' +
    '<div inert><button id="inert" aria-label="Skip Ad">Skip Ad</button></div>' + skip + '</div>');
  try {
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip']);
  } finally { page.close(); }
});
test('generic: unscoped ad controls are ignored', async () => {
  const page = setup('<video></video>' + ad + skip);
  try {
    await tick(1300);
    assert.deepEqual(page.clicks, []);
  } finally { page.close(); }
});


// QF-GLOBAL-SKIPPER-003: bounded attempts per observed break.
test('generic: a persistent ad receives only one Skip attempt across cooldowns', { timeout: 12000 }, async () => {
  const page = setup('<div class="player"><video></video>' + ad + skip + '</div>');
  try {
    await tick(4500);
    assert.deepEqual(page.clicks, ['skip']);
    const old = page.document.getElementById('skip');
    const replacement = old.cloneNode(true);
    replacement.addEventListener('click', () => page.clicks.push('replacement'));
    old.replaceWith(replacement);
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip']);
  } finally { page.close(); }
});

test('generic: a reused Skip control is eligible after an observed ad boundary', async () => {
  const page = setup('<div class="player"><video></video>' + ad + skip + '</div>');
  try {
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip']);
    const timer = page.document.querySelector('.ad-timer');
    timer.remove();
    await tick(700);
    page.document.querySelector('.player').append(timer);
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip', 'skip']);
  } finally { page.close(); }
});


// QF-GLOBAL-SKIPPER-004: scope must be resolved again after DOM replacement.
test('generic: a replacement player is discovered after the original disappears', async () => {
  const page = setup('<div class="player"><video></video>' + ad + skip + '</div>');
  try {
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip']);
    page.document.querySelector('.player').remove();
    await tick(1300);
    const replacement = page.document.createElement('div');
    replacement.className = 'player';
    replacement.innerHTML = '<video></video>' + ad + '<button id="new-skip" aria-label="Skip Ad">Skip Ad</button>';
    Object.defineProperty(replacement.querySelector('video'), 'paused', { value: false, configurable: true });
    replacement.querySelector('button').addEventListener('click', () => page.clicks.push('new-skip'));
    page.document.body.append(replacement);
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip', 'new-skip']);
  } finally { page.close(); }
});

test('generic: hidden indicator does not mask a visible scoped ad timer', async () => {
  const page = setup('<div class="player"><video></video><span class="ad-timer" style="display:none">0:00</span>' + ad + skip + '</div>');
  try {
    await tick(1300);
    assert.deepEqual(page.clicks, ['skip']);
  } finally { page.close(); }
});
