// Reads a page script exactly as the app ships it: QuietFeed/Web/Scripts/<name>.js, loaded in Swift by
// BundledScript.source(name). No Swift escapes or indentation to undo.
const fs = require('node:fs');
const path = require('node:path');

const SCRIPTS = path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'Scripts');

function bundledScript(name) {
  return fs.readFileSync(path.join(SCRIPTS, `${name}.js`), 'utf8');
}

module.exports = { bundledScript, SCRIPTS };
