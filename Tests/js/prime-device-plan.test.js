// V6.16: the device checklist must cover every acceptance scenario and must not claim results.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const doc = fs.readFileSync(path.join(__dirname, '../../docs/modules/PRIME_DEVICE_VALIDATION.md'), 'utf8');
const plan = fs.readFileSync(path.join(__dirname, '../../docs/prompts/QUIETFEED_V6.md'), 'utf8');

test('device plan covers every V6.16 acceptance scenario', () => {
  for (const scenario of ['no-skip-preroll', 'delayed-skip', 'multiple-ads', 'manual-reveal', 'interruptions',
    'fullscreen', 'subtitles', 'pip', 'player-replacement', 'network-loss', 'user-pause', 'user-audio-speed']) {
    assert.match(doc, new RegExp('\\| ' + scenario + ' \\|'), scenario);
  }
});

test('device plan records no results until a device run is documented', () => {
  assert.match(doc, /Status: prepared, not run/);
  assert.match(plan, /\| V6\.16 \| device \|/, 'V6.16 stays device until physical evidence exists');
});
