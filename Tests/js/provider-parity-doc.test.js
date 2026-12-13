// Keeps docs/PROVIDER_FEATURE_PARITY.md in step with the providers registered in rules.json.
// A new provider without a capability inventory, or a stale section for a removed one, fails here.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..', '..');
const rules = JSON.parse(fs.readFileSync(path.join(root, 'QuietFeed/Filtering/rules.json'), 'utf8'));
const doc = fs.readFileSync(path.join(root, 'docs/PROVIDER_FEATURE_PARITY.md'), 'utf8');
const ids = rules.platforms.map((p) => p.id);
const sections = [...doc.matchAll(/^### ([a-z0-9_]+)\s*$/gm)].map((m) => m[1]);
const gridRows = [...doc.matchAll(/^\| [^|]+ \(`([a-z0-9_]+)`\) \|(.*)\|$/gm)];
const statuses = new Set(['V', 'IVP', 'P', 'M', 'B', 'PR', 'PLR', 'NA']);

test('every registered provider has a parity section and grid row', () => {
  for (const id of ids) {
    assert.ok(sections.includes(id), `missing "### ${id}" section`);
    assert.ok(gridRows.some((m) => m[1] === id), `missing grid row for ${id}`);
  }
});

test('no section or row describes an unregistered provider', () => {
  for (const id of sections) assert.ok(ids.includes(id), `stale section ${id}`);
  for (const m of gridRows) assert.ok(ids.includes(m[1]), `stale grid row ${m[1]}`);
});

test('grid cells use only the documented status codes', () => {
  for (const m of gridRows) {
    for (const cell of m[2].split('|').map((c) => c.trim())) {
      assert.ok(statuses.has(cell), `${m[1]}: unknown status "${cell}"`);
    }
  }
});

test('stated totals match the grid', () => {
  const counts = {};
  for (const m of gridRows) for (const c of m[2].split('|').map((x) => x.trim())) counts[c] = (counts[c] || 0) + 1;
  const applicable = Object.entries(counts).filter(([k]) => k !== 'NA').reduce((a, [, v]) => a + v, 0);
  assert.match(doc, new RegExp(`${applicable} applicable cells \\(${counts.NA || 0} NA excluded\\)`));
  assert.match(doc, new RegExp(`${counts.V || 0} V, ${counts.IVP || 0} IVP`));
});
