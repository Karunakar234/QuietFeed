// Shared checks for the visual-only provider skins (QF-PLATFORM-SKIN-002).
const fs = require('fs');
const path = require('path');

const SWIFT = fs.readFileSync(path.join(__dirname, '..', '..', 'QuietFeed', 'Web', 'WebModel.swift'), 'utf8');

/** Reads a WKUserScript source from WebModel.swift the way Swift would emit it. */
function adapterSource(name, versionName) {
  const marker = `static let ${name} = """\n`;
  const start = SWIFT.indexOf(marker);
  if (start === -1) throw new Error(`${name} not found`);
  const bodyStart = start + marker.length;
  const end = SWIFT.indexOf('\n    """', bodyStart);
  const version = new RegExp(`static let ${versionName} = (\\d+)`).exec(SWIFT)[1];
  const source = SWIFT.slice(bodyStart, end)
    .split('\n').map(line => line.replace(/^    /, '')).join('\n')
    .replace(new RegExp(`\\\\\\(${versionName}\\)`, 'g'), version)
    .replace(/\\\\/g, '\\');
  return { source, version };
}

// Properties that would hide, move, or resize provider content. A skin may not set any of them.
const LAYOUT = /^(display|visibility|opacity|position|top|bottom|left|right|inset|transform|translate|scale|width|height|min-width|min-height|max-width|max-height|margin.*|padding.*|order|flex.*|grid.*|float|z-index|object-fit|content|overflow.*|pointer-events)$/;

/** Every property name declared in a stylesheet, custom properties excluded. */
function declaredProperties(css) {
  const names = [];
  for (const block of css.match(/\{[^}]*\}/g) || []) {
    for (const decl of block.slice(1, -1).split(';')) {
      const name = decl.split(':')[0].trim();
      if (name && !name.startsWith('--')) names.push(name);
    }
  }
  return names;
}

/**
 * Layout declarations outside the allowlist. `allowed` maps a rule's selector (exact text before
 * the brace) to the layout properties it may set.
 */
function layoutViolations(css, allowed) {
  const out = [];
  for (const rule of css.match(/[^{}]+\{[^}]*\}/g) || []) {
    const selector = rule.slice(0, rule.indexOf('{')).trim();
    for (const name of declaredProperties(rule)) {
      if (!LAYOUT.test(name)) continue;
      if (!(allowed[selector] || []).includes(name)) out.push(`${selector} { ${name} }`);
    }
  }
  return out;
}

module.exports = { adapterSource, LAYOUT, declaredProperties, layoutViolations };
