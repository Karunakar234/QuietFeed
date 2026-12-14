// Guards the page scripts moved out of WebModel.swift into QuietFeed/Web/Scripts (shipped as bundle resources).
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { bundledScript, SCRIPTS } = require('./bundled-script');

const ROOT = path.join(__dirname, '..', '..');

function filesUnder(dir, ext) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...filesUnder(full, ext));
    else if (entry.name.endsWith(ext)) out.push(full);
  }
  return out;
}

const swiftSources = filesUnder(path.join(ROOT, 'QuietFeed'), '.swift').map((f) => fs.readFileSync(f, 'utf8'));
const referenced = new Set(swiftSources.flatMap((s) => [...s.matchAll(/BundledScript\.source\("([A-Za-z0-9]+)"\)/g)].map((m) => m[1])));
const shipped = fs.readdirSync(SCRIPTS).filter((f) => f.endsWith('.js')).map((f) => f.slice(0, -3));

test('every BundledScript.source name has a file, and every file is used', () => {
  assert.ok(referenced.size > 0);
  for (const name of referenced) assert.ok(shipped.includes(name), `missing Scripts/${name}.js`);
  for (const name of shipped) assert.ok(referenced.has(name), `Scripts/${name}.js is not loaded anywhere`);
});

test('script names stay unique once the app bundle flattens resources', () => {
  const names = filesUnder(path.join(ROOT, 'QuietFeed'), '.js').map((f) => path.basename(f));
  assert.equal(new Set(names).size, names.length, `duplicate resource names: ${names}`);
});

test('every script parses, as a user script or as a callAsyncJavaScript body', () => {
  for (const name of shipped) {
    const source = bundledScript(name);
    let ok = false;
    try { new vm.Script(source); ok = true; } catch { /* may be a function body with top-level return */ }
    if (!ok) {
      assert.doesNotThrow(() => new vm.Script(`(async function () {\n${source}\n})`), `${name} does not parse`);
    }
  }
});

test('no Swift literal syntax survived the move', () => {
  for (const name of shipped) {
    const source = bundledScript(name);
    assert.ok(!source.includes('\\#('), `${name} still contains a Swift interpolation`);
    assert.ok(!/^\s*"""#?\s*$/m.test(source), `${name} still contains a Swift string delimiter`);
  }
});
