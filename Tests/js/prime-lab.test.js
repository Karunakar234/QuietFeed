// V6.15 testing laboratory: seeded fault injection, minimized replay and differential checks.
const test = require('node:test');
const assert = require('node:assert/strict');
const { scenario, replay, ENGINE, POLICIES } = require('./twin/prime-twin');
const { FAULTS, minimize, differential } = require('./twin/prime-lab');

const SEEDS = Array.from({ length: 12 }, (_, i) => i + 1);
// Pre-fix behaviour, reconstructed from the current source so the check runs in shallow CI clones.
const UNCONTAINED = ENGINE.replace(
  /try \{ primeHandleAd\(enabled, primeSeconds\); \} catch \(e\) \{[\s\S]*?\n      \}\n/,
  'primeHandleAd(enabled, primeSeconds);\n');
const NO_RESTORE = ENGINE.replace('if (restore && !x.userOwned) {', 'if (false) {');

test('lab: seeded provider faults never produce a violation or a false action', { timeout: 300000 }, async () => {
  for (const fault of FAULTS) {
    for (const policy of POLICIES) {
      for (const seed of SEEDS) {
        const result = await replay(scenario(seed), policy, { faults: [fault] });
        assert.deepEqual(result.violations, [], `${fault} ${policy} seed ${seed}`);
        assert.equal(result.metrics.falseActions, 0, `${fault} ${policy} seed ${seed}`);
      }
    }
  }
});

test('lab: a throwing provider getter escaped the engine before containment', async () => {
  assert.notEqual(UNCONTAINED, ENGINE, 'the containment block was found');
  let escaped = 0;
  for (const seed of SEEDS) {
    const result = await replay(scenario(seed), 'accelerate', { engine: UNCONTAINED, faults: ['ready-throw'] });
    if (result.violations.includes('uncaught-exception')) escaped++;
  }
  assert.ok(escaped > 0);
});

test('lab: the minimizer reduces a failing script to its essential events, deterministically', async () => {
  const fails = async script => (await replay(script, 'conceal', { engine: NO_RESTORE })).violations.includes('muted-after-ad');
  let failing = null;
  for (const s of SEEDS) if (scenario(s).events.length > 1 && await fails(scenario(s))) { failing = scenario(s); break; }
  assert.ok(failing, 'a failing seeded script exists');
  const a = await minimize(failing, fails);
  const b = await minimize(failing, fails);
  assert.deepEqual(a, b);
  assert.ok(a.events.length < failing.events.length);
  assert.ok(a.events.length >= 1 && await fails(a));
});

test('lab: differential replay flags a regressing candidate and accepts an identical one', { timeout: 120000 }, async () => {
  const same = await differential(ENGINE, ENGINE, SEEDS.slice(0, 4));
  assert.equal(same.regressions.length, 0);
  assert.equal(same.runs, POLICIES.length * 4);
  const worse = await differential(ENGINE, NO_RESTORE, SEEDS.slice(0, 6), { policies: ['conceal'] });
  assert.ok(worse.regressions.some(r => r.added.includes('muted-after-ad')));
});
