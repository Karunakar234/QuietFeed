// Instagram feed card containment: one rounded card per post, media inset inside it,
// provider pixel widths fitted instead of bleeding, and a geometry audit for device checks.
const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');
const flush = value => value === '0' || value === '0px';
const plain = value => JSON.parse(JSON.stringify(value));
const source = '(function(options){' + bundledScript('RoundedContent') + '})';

// jsdom has no layout. Elements carry `data-rect="left,top,width,height"`; zoom from
// `--qf-ig-media-scale` on an ancestor scales the reported size like WebKit does.
function page(t, html, path = '/') {
  const { window: w } = new JSDOM('<main>' + html + '</main>', {
    url: 'https://www.example.com' + path, runScripts: 'outside-only'
  });
  Object.defineProperty(w.document, 'hidden', { get: () => false, configurable: true });
  Object.defineProperty(w, 'innerWidth', { value: 390, configurable: true });
  w.Element.prototype.getBoundingClientRect = function () {
    const [left = 0, top = 0, width = 0, height = 0] = (this.getAttribute('data-rect') || '').split(',').map(Number);
    let scale = 1;
    for (let node = this; node; node = node.parentElement) {
      scale *= parseFloat(node.style?.getPropertyValue('--qf-ig-media-scale')) || 1;
    }
    return { left, top, width: width * scale, height: height * scale, right: left + width * scale, bottom: top + height * scale };
  };
  t.after(() => w.close());
  w.eval(source)({ id: 'instagram', host: 'www.example.com' });
  const $ = selector => w.document.querySelector(selector);
  const css = selector => w.getComputedStyle($(selector));
  const frame = () => new Promise(resolve => w.setTimeout(resolve, 5));
  return { w, $, css, frame };
}

// Card 12..378 inside a 390pt feed; frame inset 8px each side (350 wide).
const post = ({ media = '<img id="photo" data-rect="20,60,350,437">', frameRect = '20,60,350,437' } = {}) => `
  <div id="feed" data-rect="0,0,390,2000">
    <article id="post" data-rect="12,0,366,600">
      <div id="column" data-rect="12,0,366,600">
        <div id="head" data-rect="12,0,366,56"><img id="avatar" alt="someone's profile picture" data-rect="24,12,32,32"><a href="/someone/">someone</a><button aria-label="More options">…</button></div>
        <div id="frame" data-rect="${frameRect}"><div id="track" data-rect="${frameRect}">${media}</div></div>
        <section id="actions" data-rect="12,500,366,90"><button aria-label="Like">♡</button><a href="/p/x/liked_by/">Liked by</a></section>
      </div>
    </article>
  </div>`;

test('Instagram posts become one card with inset, rounded media', async t => {
  const { $, css, frame } = page(t, post());
  await frame();
  assert.ok($('#post').hasAttribute('data-qf-ig-post'));
  assert.ok($('#frame').hasAttribute('data-qf-ig-media'), 'media frame is the tallest media-only ancestor');
  assert.ok(!$('#column').hasAttribute('data-qf-ig-media'), 'header and actions stay outside the media frame');
  assert.equal(css('#post').borderRadius, '22px');
  assert.equal(css('#post').width, 'calc(100% - 24px)');
  assert.equal(css('#post').marginLeft, 'auto');
  assert.equal(css('#post').marginBottom, '14px');
  assert.equal(css('#post').overflow, 'clip');
  assert.equal(css('#post').boxSizing, 'border-box');
  assert.equal(css('#frame').borderRadius, '16px');
  assert.equal(css('#frame').width, 'calc(100% - 16px)');
  assert.equal(css('#frame').marginInline, 'auto');
  assert.equal(css('#frame').overflow, 'clip');
  // The frame clips the corners; slides keep square edges so no background shows between them.
  assert.ok(flush(css('#photo').borderRadius));
  assert.equal(css('#photo').display, 'block');
  assert.notEqual(css('#photo').objectFit, 'cover');
  assert.ok(!flush(css('#avatar').borderRadius) || css('#avatar').borderRadius === '', 'the avatar keeps provider styling');
  assert.ok(!$('#photo').hasAttribute('data-qf-ig-fit'), 'fluid media is not scaled');
  assert.deepEqual(plain(cards($).audit()), []);
});

// Helper returning the page audit for the current document.
function cards($) { return $('main').ownerDocument.defaultView.__quietfeedInstagramCards; }

test('provider pixel widths are fitted to the frame instead of bleeding past the card', async t => {
  // Instagram measured the full 390pt viewport; the inset frame is 350 wide.
  const { $, frame } = page(t, post({ media: '<ul id="slides" data-rect="20,60,390,487"><li data-rect="20,60,390,487"><img id="photo" data-rect="20,60,390,487"></li></ul>' }));
  $('#frame').style.width = '350px';
  Object.defineProperty($('#frame'), 'clientWidth', { value: 350 });
  await frame();
  const scale = parseFloat($('#track').style.getPropertyValue('--qf-ig-media-scale'));
  assert.ok($('#track').hasAttribute('data-qf-ig-fit'));
  assert.ok(Math.abs(scale - 350 / 390) < 0.001);
  // Re-measuring the fitted media keeps the same scale (no layout loop).
  $('#photo').appendChild($('#photo').ownerDocument.createElement('span'));
  await frame();
  assert.equal(parseFloat($('#track').style.getPropertyValue('--qf-ig-media-scale')).toFixed(4), scale.toFixed(4));
  assert.deepEqual(plain(cards($).audit().filter(issue => issue.issue === 'media-wider-than-frame')), []);
});

test('ancestors sized past the card are reset, and the audit reports bleeding media', async t => {
  const { $, css, frame } = page(t, post({ frameRect: '0,60,390,437', media: '<img id="photo" data-rect="0,60,390,437">' })
    .replace('<div id="column" data-rect="12,0,366,600">', '<div id="column" data-rect="12,0,366,600"><div id="wide" data-rect="0,56,390,440">')
    .replace('<section id="actions"', '</div><section id="actions"'));
  await frame();
  const issues = cards($).audit().map(issue => issue.issue);
  assert.ok(issues.includes('media-outside-card'));
  assert.ok(!issues.includes('media-wider-than-frame'), 'the frame itself is as wide as its media');
  assert.ok($('#wide').hasAttribute('data-qf-ig-overflow'));
  assert.ok(flush(css('#wide').marginInline));
  assert.equal(css('#wide').maxWidth, '100%');
});

test('dialogs, nested posts, Reels and Stories routes keep provider layout', async t => {
  const { $, css, frame } = page(t, '<div role="dialog"><article id="modal" data-rect="0,0,390,600"></article></div>' +
    '<article id="outer"><article id="inner"></article></article>');
  await frame();
  assert.ok(!$('#modal').hasAttribute('data-qf-ig-post'));
  assert.notEqual(css('#modal').borderRadius, '22px');
  assert.ok($('#outer').hasAttribute('data-qf-ig-post'));
  assert.ok(!$('#inner').hasAttribute('data-qf-ig-post'));

  const reels = page(t, '<article id="reel"><video></video></article>', '/reels/1');
  assert.notEqual(reels.css('#reel').width, 'calc(100% - 24px)');
});

test('dynamically inserted posts receive the same card once, without duplicates', async t => {
  const { $, css, frame } = page(t, '<div id="feed"></div>');
  $('#feed').insertAdjacentHTML('beforeend', post().replace('id="feed"', 'id="chunk"'));
  await new Promise(resolve => setTimeout(resolve, 0));
  await frame();
  assert.ok($('#post').hasAttribute('data-qf-ig-post'));
  assert.ok($('#frame').hasAttribute('data-qf-ig-media'));
  assert.equal(css('#post').borderRadius, '22px');
  // Replacing the media subtree (recycled slide) re-detects one frame, never two.
  $('#frame').outerHTML = '<div id="frame2" data-rect="20,60,350,437"><img id="photo2" data-rect="20,60,350,437"></div>';
  await new Promise(resolve => setTimeout(resolve, 0));
  await frame();
  assert.equal($('#post').querySelectorAll('[data-qf-ig-media]').length, 1);
  assert.ok($('#frame2').hasAttribute('data-qf-ig-media'));
});

test('generic tile and artwork rules no longer stack inside Instagram cards', async t => {
  const { css, frame } = page(t, post({ media: '<a href="/reel/1/" id="link" data-rect="20,60,350,437"><img id="photo" data-rect="20,60,350,437"></a>' }));
  await frame();
  // The old tile glass painted an inset white highlight line across reel media.
  assert.notEqual(css('#link').boxShadow.includes('255,255,255') || css('#link').boxShadow.includes('255, 255, 255'), true);
  assert.ok(flush(css('#photo').borderRadius));
});
