// Measures FilterEngine.js cost on a YouTube-like page, so changes can be compared before and
// after: time spent in the engine's filter scans while new content streams in, document-wide
// queries per batch, and how often its timers wake the page while idle.
// Usage: node bench/engine-cost.js [path/to/FilterEngine.js] [--nested]   (defaults to the app's copy)
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

const root = path.join(__dirname, '..', '..', '..', 'QuietFeed', 'Filtering');
const enginePath = process.argv.slice(2).find(a => !a.startsWith('--')) || path.join(root, 'FilterEngine.js');
const engine = fs.readFileSync(enginePath, 'utf8');
const ruleset = JSON.parse(fs.readFileSync(path.join(root, 'rules.json'), 'utf8'));
// `--control` boots the engine with no rules: the page work alone, to subtract from a real run.
// Attach the wrapper before filling it to simulate incremental rendering of the same feed.
const nested = process.argv.includes('--nested');
const control = process.argv.includes('--control');
const rules = control ? [] : ruleset.rules.filter(r => r.platform_id === 'youtube' && r.default_on);

const item = i => `<ytm-rich-item-renderer><ytm-video-with-context-renderer><a href="/watch?v=${i}">Video ${i}</a>` +
  `<span>Channel ${i}</span><span>1.2M views</span></ytm-video-with-context-renderer></ytm-rich-item-renderer>`;
const feed = Array.from({ length: 400 }, (_, i) => item(i)).join('');

const dom = new JSDOM(`<!doctype html><html><head></head><body><ytm-app><ytm-browse>${feed}</ytm-browse></ytm-app></body></html>`, {
  url: 'https://m.youtube.com/', runScripts: 'outside-only', pretendToBeVisual: true
});
const w = dom.window;
w.webkit = { messageHandlers: { stillfeed: { postMessage() {} } } };
w.Element.prototype.getClientRects = function () { return [{ width: 1, height: 1 }]; };
w.HTMLMediaElement.prototype.play = function () { return Promise.resolve(); };
w.HTMLMediaElement.prototype.pause = function () {};

let documentQueries = 0, subtreeQueries = 0, wakeups = 0;
const elementQSA = w.Element.prototype.querySelectorAll;
w.Element.prototype.querySelectorAll = function (s) { subtreeQueries++; return elementQSA.call(this, s); };
const docQSA = w.Document.prototype.querySelectorAll;
w.Document.prototype.querySelectorAll = function (s) { documentQueries++; return docQSA.call(this, s); };
const wrap = name => {
  const original = w[name];
  w[name] = (fn, ms, ...rest) => original((...a) => { wakeups++; return fn(...a); }, ms, ...rest);
};
wrap('setTimeout'); wrap('setInterval');

w.eval(engine);
w.__stillfeed.boot(rules);
const sleep = ms => new Promise(r => setTimeout(r, ms));

(async () => {
  await sleep(300);
  // Streaming: 40 batches of 10 new feed items, the way infinite scroll appends them.
  documentQueries = subtreeQueries = 0;
  const list = w.document.querySelector('ytm-browse');
  const started = process.hrtime.bigint();
  const cpuStart = process.cpuUsage();
  for (let b = 0; b < 40; b++) {
    const box = w.document.createElement('div');
    if (nested) list.appendChild(box);
    box.innerHTML = Array.from({ length: 10 }, (_, i) => item(1000 + b * 10 + i)).join('');
    if (!nested) list.appendChild(box);
    await sleep(60);   // past the engine's scan debounce
  }
  const streamMs = Number(process.hrtime.bigint() - started) / 1e6 - 40 * 60;
  const cpu = process.cpuUsage(cpuStart);
  const cpuMs = (cpu.user + cpu.system) / 1000;
  const queriesPerBatch = documentQueries / 40;
  const subtreeQueriesPerBatch = subtreeQueries / 40;
  // Idle: nothing changes for 5 s; count timer callbacks the engine runs.
  wakeups = 0;
  await sleep(5000);
  console.log(JSON.stringify({
    engine: path.relative(process.cwd(), enginePath),
    nodes: w.document.getElementsByTagName('*').length,
    control, nested, subtreeQueriesPerBatch,
    cpuMsWhileStreaming: Math.round(cpuMs),
    wallMsWhileStreaming: Math.round(streamMs),
    documentQueriesPerBatch: Math.round(queriesPerBatch * 10) / 10,
    idleTimerWakeupsPer5s: wakeups
  }));
  w.close();
  process.exit(0);
})();
