const test = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { JSDOM } = require('jsdom');
const { load, defaultRules } = require('./harness');
const url = 'https://www.primevideo.com/detail/fixture';
const rules = defaultRules('amazon_prime');

function main(t) {
  const page = load({ url, rules });
  t.after(page.close);
  return page;
}

test('Prime delivery: unbound settings cannot disable a live page', t => {
  const page = main(t);
  const api = page.window.__stillfeed;
  assert.equal(api.syncPrimeSettings('standard', false, 1), false);
  assert.equal(api.beginPrimeSettings(1, 'wrong-frame'), null);
  assert.equal(api.beginPrimeSettings(-1, 'main'), null);
  assert.equal(api.beginPrimeSettings(1.5, 'main'), null);
});

test('Prime delivery: newer reservation replaces pending work and commits exactly once', t => {
  const api = main(t).window.__stillfeed;
  const a = api.beginPrimeSettings(3, 'main');
  const b = api.beginPrimeSettings(4, 'main');
  assert.ok(a && b && a !== b);
  assert.equal(api.syncPrimeSettings('standard', false, 3, a), false);
  assert.equal(api.syncPrimeSettings('standard', false, 4, a), false);
  assert.equal(api.syncPrimeSettings('standard', true, 4, b), true);
  assert.equal(api.syncPrimeSettings('standard', false, 4, b), false);
  assert.equal(api.beginPrimeSettings(3, 'main'), null);
  assert.equal(api.beginPrimeSettings(4, 'main'), null);
});

test('Prime delivery: repeated preparation cannot renew a deadline or revive an expired revision', t => {
  const w = main(t).window;
  const api = w.__stillfeed;
  let time = 100;
  w.performance.now = () => time;
  const ticket = api.beginPrimeSettings(1, 'main');
  time += 1900;
  assert.equal(api.beginPrimeSettings(1, 'main'), null);
  time += 100;
  assert.equal(api.syncPrimeSettings('standard', false, 1, ticket), false);
  assert.equal(api.beginPrimeSettings(1, 'main'), null);
  const next = api.beginPrimeSettings(2, 'main');
  assert.equal(api.syncPrimeSettings('standard', true, 2, next), true);
});

test('Prime delivery: pagehide revokes pending work even after a cached page returns', t => {
  const w = main(t).window;
  const api = w.__stillfeed;
  const token = api.beginPrimeSettings(8, 'main');
  w.dispatchEvent(new w.Event('pagehide'));
  assert.equal(api.beginPrimeSettings(9, 'main'), null);
  w.dispatchEvent(new w.Event('pageshow'));
  assert.equal(api.syncPrimeSettings('standard', false, 8, token), false);
  assert.ok(api.beginPrimeSettings(9, 'main'));
});

test('Prime delivery: a ticket cannot cross documents with equal revisions', t => {
  const a = main(t).window.__stillfeed;
  const b = main(t).window.__stillfeed;
  const first = a.beginPrimeSettings(5, 'main');
  const second = b.beginPrimeSettings(5, 'main');
  assert.equal(b.syncPrimeSettings('standard', true, 5, first), false);
  assert.equal(b.syncPrimeSettings('standard', true, 5, second), true);
});

test('Prime delivery: a child accepts only its current frame ID and no main-page rules', t => {
  const dom = new JSDOM('<iframe src="https://www.primevideo.com/player"></iframe>', { url, runScripts: 'outside-only' });
  t.after(() => dom.window.close());
  const w = dom.window.document.querySelector('iframe').contentWindow;
  w.document.open();
  w.document.write('<html><head></head><body></body></html>');
  w.document.close();
  const ids = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage(m) {
    if (m.type === 'primeFrameReady') ids.push(m.frameID);
  } } } };
  w.eval(readFileSync(require.resolve('../../QuietFeed/Filtering/FilterEngine.js'), 'utf8'));
  const api = w.__stillfeed;
  api.boot(rules);
  const id = ids.at(-1);
  assert.ok(id);
  assert.equal(api.beginPrimeSettings(1, 'main'), null);
  assert.equal(api.beginPrimeSettings(1, 'another-child'), null);
  const ticket = api.beginPrimeSettings(1, id);
  assert.ok(ticket);
  assert.equal(api.syncPrimeSettings('standard', false, 1, ticket, '[]'), false);
  w.dispatchEvent(new w.Event('pagehide'));
  w.dispatchEvent(new w.Event('pageshow'));
  assert.notEqual(ids.at(-1), id);
  assert.equal(api.beginPrimeSettings(2, id), null);
  const fresh = api.beginPrimeSettings(2, ids.at(-1));
  assert.equal(api.syncPrimeSettings('standard', true, 2, fresh), true);
});

test('Prime delivery: Swift call bodies commit current rules and reject stale updates', t => {
  // Execute the exact JavaScript sent through WKWebView. This does not invoke WebKit.
  const swift = readFileSync(require.resolve('../../QuietFeed/Web/WebModel.swift'), 'utf8');
  const begin = swift.match(/"(return window\.__stillfeed\?\.beginPrimeSettings[^"]+)"/)[1];
  const commit = swift.match(/"(return window\.__stillfeed\?\.syncPrimeSettings[^"]+)"/)[1];
  const page = main(t);
  const w = page.window;
  const prepare = w.Function('revision', 'frameID', begin);
  const deliver = w.Function('mode', 'enabled', 'revision', 'ticket', 'rulesJSON', commit);
  const old = prepare(10, 'main');
  const latest = prepare(11, 'main');
  assert.equal(deliver('standard', false, 11, latest, '[]'), true);
  assert.equal(deliver('standard', true, 10, old, JSON.stringify(rules)), false);
  let clicks = 0;
  w.document.body.innerHTML = '<div id="dv-web-player"><video></video><span>Ad 0:15</span><button>Skip Ad</button></div>';
  w.document.querySelector('button').onclick = () => clicks++;
  assert.equal(clicks, 0);
  assert.equal(deliver('standard', true, 12, prepare(12, 'main'), JSON.stringify(rules)), true);
  assert.equal(clicks, 1);
});

test('Prime delivery: malformed commands consume their ticket without changing settings', t => {
  const api = main(t).window.__stillfeed;
  let revision = 0;
  for (const [mode, enabled, raw] of [
    ['unknown', true, null], ['standard', 1, null], ['standard', true, '{'], ['standard', true, '{}']
  ]) {
    const ticket = api.beginPrimeSettings(++revision, 'main');
    assert.equal(api.syncPrimeSettings(mode, enabled, revision, ticket, raw), false);
    assert.equal(api.syncPrimeSettings('standard', true, revision, ticket), false);
  }
});
