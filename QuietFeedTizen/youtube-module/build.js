// Builds dist/userScript.js from the same engine, Shorts filter and history script the Fire TV app ships.
'use strict';
const fs = require('fs');
const path = require('path');
const fire = path.join(__dirname, '../../QuietFeedFireTV');
const read = (p) => fs.readFileSync(p, 'utf8');
const rules = JSON.parse(read(path.join(fire, 'legacy-filter-assets/rules.json'))).rules
  .filter((r) => r.platform_id === 'youtube' && r.action === 'skip_ads');

const script = `// QuietFeed for YouTube on Samsung TV. Built by build.js; edit src/ and QuietFeedFireTV, not this file.
(function () {
if (window.__quietFeedTizen || window.top !== window || !/(^|\\.)youtube\\.com$/.test(location.hostname)) return;
window.__quietFeedTizen = true;
${read(path.join(__dirname, 'src/bridge.js'))}
${read(path.join(fire, 'legacy-filter-assets/FilterEngine.js'))}
if (window.__qfStore.get('skipAds')) (function () {
  var rules = ${JSON.stringify(rules)};
  function boot() { window.__stillfeed.boot(rules); }
  if (document.documentElement) return boot();
  new MutationObserver(function (_, o) { if (document.documentElement) { o.disconnect(); boot(); } }).observe(document, { childList: true });
})();
window.__qfYtTvOptions = { hideShorts: window.__qfStore.get('hideShorts'), stripAds: window.__qfStore.get('skipAds') };
${read(path.join(fire, 'app/src/main/assets/YtTv.js'))}
${read(path.join(fire, 'app/src/main/assets/History.js'))}
${read(path.join(__dirname, 'src/menu.js'))}
})();
`;
fs.mkdirSync(path.join(__dirname, 'dist'), { recursive: true });
fs.writeFileSync(path.join(__dirname, 'dist/userScript.js'), script);
console.log(`dist/userScript.js ${script.length} characters, ${rules.length} ad rules`);
