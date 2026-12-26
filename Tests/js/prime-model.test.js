// V6.14 bounded model check of Prime commands against a reference model (bounded, not a proof).
const test = require('node:test');
const assert = require('node:assert/strict');
const { check, run } = require('./twin/prime-model');

// Retained counterexamples. Each failed against the engine before its fix (see TEST_STATUS.md).
const RETAINED = [
  ['strict', ['ad', 'resume', 'gap']],          // a second Strict pause after Watch ad and a player gap
  ['strict', ['ad', 'user-play', 'gap']],       // the same after the person played the provider's player
  ['strict', ['ad', 'gap', 'user-play']],
  ['strict', ['ad', 'resume-twice', 'gap']],    // duplicate delivery
  ['strict', ['ad', 'end', 'ad', 'resume-stale']], // stale resume from an earlier break
  ['conceal', ['ad', 'reveal', 'gap']],         // overlay reappearance after Show player and a gap
  ['conceal', ['ad', 'end', 'ad', 'reveal-stale']],
  ['conceal', ['ad', 'reveal', 'title', 'ad']]
];

test('model: retained counterexamples stay fixed', async () => {
  for (const [mode, sequence] of RETAINED) {
    assert.equal(await run(mode, sequence), null, mode + ': ' + sequence.join(' → '));
  }
});

for (const mode of ['strict', 'conceal']) {
  test('model: ' + mode + ' matches the reference on every sequence up to depth 3', { timeout: 120000 }, async () => {
    const result = await check(mode, 3);
    assert.ok(result.explored >= 512);
    assert.deepEqual(result.counterexamples, []);
  });
}
