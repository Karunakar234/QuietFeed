const test = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { phasePrompt, source } = require('./v6-plan');
const md = readFileSync(source, 'utf8');

test('V6 prompt selects every phase and preserves the entire architecture', () => {
  for (let n = 1; n <= 18; n++) {
    const id = 'V6.' + String(n).padStart(2, '0');
    const prompt = phasePrompt(md, id);
    assert.ok(prompt.startsWith('Start with ' + id + ' ('));
    assert.ok(prompt.endsWith(md));
  }
});

test('V6 prompt skips checked rows and rejects invalid phase registers', () => {
  const reset = md.replace(/^(\| V6\.\d+ \| )\w+/gm, (_, prefix) => prefix + 'planned');
  assert.ok(phasePrompt(reset).startsWith('Start with V6.01'));
  assert.ok(phasePrompt(reset.replace('| planned |', '| checked |')).startsWith('Start with V6.02'));
  assert.throws(() => phasePrompt(md, 'V6.99'), /Select/);
  assert.throws(() => phasePrompt(md.replace('| V6.02 |', '| V6.01 |')), /incomplete/);
  assert.throws(() => phasePrompt(md.replace(/^\| V6\.15 .*$/m, '')), /18 V6/);
});
