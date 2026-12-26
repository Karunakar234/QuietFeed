'use strict';
// Local development utility only. The plan is never injected into provider pages.
const fs = require('node:fs');
const path = require('node:path');

function phasePrompt(markdown, requested) {
  const rows = markdown.split(/\r?\n/).filter(line => line.startsWith('| V6.'))
    .map(line => line.split('|').slice(1, -1).map(cell => cell.trim()));
  if (rows.length !== 18) throw new Error('Expected exactly 18 V6 phases');
  rows.forEach((row, i) => {
    const id = 'V6.' + String(i + 1).padStart(2, '0');
    if (row.length !== 4 || row[0] !== id || !['checked', 'partial', 'planned', 'device'].includes(row[1])
        || !row[2] || !row[3]) throw new Error('Invalid or incomplete row for ' + id);
  });
  const selected = requested === undefined ? rows.find(row => row[1] !== 'checked')
    : rows.find(row => row[0] === requested);
  if (requested !== undefined && !selected) throw new Error('Select V6.01 through V6.18');
  const start = selected
    ? 'Start with ' + selected[0] + ' (' + selected[1] + '). ' + selected[2] + '\n\n' + selected[3]
    : 'Review all recorded evidence and outstanding release risks before promotion.';
  return start + '\n\n' + markdown;
}

const source = path.resolve(__dirname, '../../docs/prompts/QUIETFEED_V6.md');
if (require.main === module) {
  try {
    process.stdout.write(phasePrompt(fs.readFileSync(source, 'utf8'), process.argv[2]));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
module.exports = { phasePrompt, source };
