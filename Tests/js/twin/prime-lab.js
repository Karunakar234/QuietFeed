// V6.15 Prime testing laboratory. Local and offline only.
//
// - FAULTS: seeded provider faults injected into the twin (see prime-twin.js `options.faults`).
// - minimize(script, fails): delta debugging over script events; returns a smallest failing script.
// - differential(stableSource, candidateSource, seeds): runs both engines on identical seeded scripts and
//   reports regressions (new violations or false actions) of the candidate.
//
// CLI: node Tests/js/twin/prime-lab.js [stable-git-ref=HEAD] [seeds=12]
'use strict';
const { execFileSync } = require('child_process');
const path = require('path');
const { scenario, replay, ENGINE, POLICIES } = require('./prime-twin');

const FAULTS = ['mute-throw', 'mute-ignore', 'rate-throw', 'rate-ignore', 'pause-throw', 'frames-throw', 'ready-throw'];

// Removes events while the predicate still fails. Deterministic: tries removals in order.
async function minimize(script, fails) {
  let current = script;
  let changed = true;
  while (changed) {
    changed = false;
    for (let i = 0; i < current.events.length; i++) {
      const candidate = { ...current, events: current.events.filter((_, j) => j !== i) };
      if (await fails(candidate)) { current = candidate; changed = true; break; }
    }
  }
  return current;
}

async function differential(stableSource, candidateSource, seeds, { policies = POLICIES, faults = [] } = {}) {
  const regressions = [];
  let runs = 0;
  for (const policy of policies) {
    for (const seed of seeds) {
      const script = scenario(seed);
      const stable = await replay(script, policy, { engine: stableSource, faults });
      const candidate = await replay(script, policy, { engine: candidateSource, faults });
      runs++;
      const added = candidate.violations.filter(v => !stable.violations.includes(v));
      if (added.length || candidate.metrics.falseActions > stable.metrics.falseActions) {
        regressions.push({ policy, seed, faults, added, falseActions: [stable.metrics.falseActions, candidate.metrics.falseActions] });
      }
    }
  }
  return { runs, regressions };
}

function sourceAt(ref) {
  const root = path.join(__dirname, '..', '..', '..');
  return execFileSync('git', ['show', ref + ':QuietFeed/Filtering/FilterEngine.js'], { cwd: root, encoding: 'utf8', maxBuffer: 1 << 24 });
}

module.exports = { FAULTS, minimize, differential, sourceAt };

if (require.main === module) {
  const ref = process.argv[2] || 'HEAD';
  const count = Number(process.argv[3] || 12);
  const seeds = Array.from({ length: count }, (_, i) => i + 1);
  (async () => {
    let total = 0, failed = 0;
    for (const faults of [[], ...FAULTS.map(f => [f])]) {
      const result = await differential(sourceAt(ref), ENGINE, seeds, { faults });
      total += result.runs;
      failed += result.regressions.length;
      console.log(`faults=${faults.join(',') || 'none'} runs=${result.runs} regressions=${result.regressions.length}`);
      for (const r of result.regressions.slice(0, 5)) console.log('  ' + JSON.stringify(r));
    }
    console.log(`stable=${ref} seeds=1..${count} total=${total} pass=${total - failed} fail=${failed} skip=0`);
  })();
}
