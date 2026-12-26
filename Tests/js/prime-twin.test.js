// V6.12 digital twin: deterministic, offline replay of the shipped engine against a simulated player.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { scenario, replay, shadow, accept, POLICIES } = require('./twin/prime-twin');

const SEEDS = Array.from({ length: 12 }, (_, i) => i + 1);

test('twin: scenarios are sanitized enums and numbers only', () => {
  for (const seed of SEEDS) {
    const text = JSON.stringify(scenario(seed));
    assert.doesNotMatch(text, /https?:|www\.|@|token|cookie/i);
  }
});

test('twin: the same seed and policy yield an identical decision trace', async () => {
  for (const policy of POLICIES) {
    const a = await replay(scenario(7), policy);
    const b = await replay(scenario(7), policy);
    assert.deepEqual(a.commands, b.commands, policy);
    assert.deepEqual(a.trace, b.trace, policy);
  }
});

test('twin: observe-only emits no player commands', async () => {
  for (const seed of SEEDS) {
    const result = await replay(scenario(seed), 'observe');
    assert.equal(result.commands.length, 0, 'seed ' + seed);
  }
});

test('twin: every shipped policy meets the zero-tolerance invariants on 12 seeds', async () => {
  for (const policy of POLICIES) {
    for (const seed of SEEDS) {
      const result = await replay(scenario(seed), policy);
      assert.deepEqual(result.violations, [], policy + ' seed ' + seed);
      assert.equal(result.metrics.falseActions, 0, policy + ' seed ' + seed);
    }
  }
});

test('twin: a broken restore is detected (negative control)', async () => {
  const source = fs.readFileSync(path.join(__dirname, '../../QuietFeed/Filtering/FilterEngine.js'), 'utf8');
  const broken = source.replace('if (restore && !x.userOwned) {', 'if (false) {');
  assert.notEqual(broken, source);
  let caught = 0;
  for (const seed of SEEDS) {
    const result = await replay(scenario(seed), 'conceal', { engine: broken });
    if (result.violations.includes('muted-after-ad')) caught++;
  }
  assert.ok(caught > 0, 'the twin must notice audio left muted');
});

test('twin: shadow candidates issue no commands and are gated against the baseline', async () => {
  const recorded = await replay(scenario(3), 'observe');
  const before = JSON.stringify(recorded.trace);
  const baseline = { falseActions: 0, violations: [] };
  const skipWhenVisible = s => (s.skip ? 'press-skip' : null);
  const eager = s => 'mute';
  const good = shadow(recorded.trace, skipWhenVisible);
  assert.equal(JSON.stringify(recorded.trace), before, 'shadow evaluation never changes the recording');
  assert.equal(good.falseActions, 0);
  assert.ok(accept(good, baseline));
  const bad = shadow(recorded.trace, eager);
  assert.ok(bad.falseActions > 0);
  assert.equal(accept(bad, baseline), false, 'a candidate adding false actions is rejected');
});
