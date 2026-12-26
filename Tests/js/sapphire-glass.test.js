const test = require('node:test');
const assert = require('node:assert/strict');
const { bundledScript } = require('./bundled-script');
const { platforms } = require('../../QuietFeed/Filtering/rules.json');
const run = new Function('options','location','window','document','MutationObserver',bundledScript('RoundedContent'));

function mount(id, host, path = '/', backgroundColor = 'rgb(255, 255, 255)') {
  const attributes = new Set();
  const callbacks = {};
  const on = (name, fn) => { callbacks[name] = fn; };
  const location = new URL('https://' + host + path);
  const document = {
    body: {}, addEventListener: on, querySelector: () => null, querySelectorAll: () => [],
    documentElement: {
      toggleAttribute: (name, value) => value ? attributes.add(name) : attributes.delete(name),
      querySelectorAll: () => []
    },
    createElement: () => ({ setAttribute() {} }),
    head: { appendChild(style) { document.css = style.textContent; } }
  };
  const window = {document, addEventListener: on, getComputedStyle: () => ({backgroundColor})};
  run({id, host}, location, window, document, class { observe() {} });
  return {document, attributes, location, callbacks};
}

test('Sapphire respects provider identity, account routes and fullscreen across the registry', () => {
  for (const {id,base_url} of platforms) {
    const {document,attributes,location,callbacks} = mount(id,new URL(base_url).hostname,'/browse/');
    assert.ok(attributes.has('data-qf-rounded-page'),id);
    assert.ok(attributes.has('data-qf-pearl-light'),id);
    assert.match(document.css,/--qf-pearl-ring/);
    assert.doesNotMatch(document.css,/undefined/);
    for (const path of ['/login','/billing','/messages','/checkout','/settings','/accounts']) {
      location.pathname = path;
      callbacks.popstate();
      assert.ok(!attributes.has('data-qf-rounded-page'),id + path);
    }
    location.pathname = '/browse/';
    callbacks.popstate();
    assert.ok(attributes.has('data-qf-rounded-page'),id);
    document.fullscreenElement = {};
    callbacks.fullscreenchange();
    assert.ok(!attributes.has('data-qf-rounded-page'),id);
    document.fullscreenElement = null;
    callbacks.fullscreenchange();
    assert.ok(attributes.has('data-qf-rounded-page'),id);
  }
});

test('dark and transparent canvases keep their native backgrounds', () => {
  for (const color of ['rgb(24, 25, 27)','rgba(0, 0, 0, 0)']) {
    const page = mount('instagram','www.instagram.com','/reels/',color);
    assert.ok(!page.attributes.has('data-qf-pearl-light'));
    assert.ok(page.attributes.has('data-qf-short-video'));
  }
});

const { JSDOM } = require('jsdom');
for (const [id, selector, markup, expected] of [
  ['facebook', '[aria-label="Stories"]', '<div aria-label="Stories"></div>', '24px'],
  ['instagram', '[data-testid="story-tray"]', '<div data-testid="story-tray"></div>', '24px'],
  ['spotify', '[data-testid="playlist-card"]', '<div data-testid="playlist-card"></div>', '18px'],
  ['pandora', '[data-testid="station-card"]', '<div data-testid="station-card"></div>', '18px'],
  ...['amazon_prime','netflix','hbo_max','disney_plus','hulu','paramount_plus','peacock','tubi','aha','apple_tv']
    .map(id => [id,'[data-testid="hero"]','<section data-testid="hero"></section>', '28px'])
]) {
  test(id + ' applies pearl geometry only in eligible content', () => {
    const url = new URL(platforms.find(p => p.id === id).base_url);
    const dom = new JSDOM('<body style="background:white"><main>' + markup + '<dialog open>' + markup + '</dialog></main>',
      {url:new URL('/browse/',url), runScripts:'outside-only'});
    const {window} = dom;
    try {
      window.eval('(function(options){' + bundledScript('RoundedContent') + '})')({id,host:url.hostname});
      const [card,dialogCard] = window.document.querySelectorAll(selector);
      assert.equal(window.getComputedStyle(card).borderRadius,expected);
      assert.notEqual(window.getComputedStyle(dialogCard).borderRadius,expected);
      window.history.pushState({},'', '/login');
      window.dispatchEvent(new window.Event('popstate'));
      assert.notEqual(window.getComputedStyle(card).borderRadius,expected);
    } finally { window.close(); }
  });
}
