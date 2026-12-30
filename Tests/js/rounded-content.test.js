const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');
const flush = value => value === '0' || value === '0px';
const source = '(function(options){' + bundledScript('RoundedContent') + '})';

// jsdom without pretendToBeVisual reports a hidden document ("prerender"); QF-218 correctly defers
// Facebook width fitting while hidden, so fixtures model the visible page unless a test says otherwise.
function page(t, id, html, path = '/', { hidden = false } = {}) {
  const { window: w } = new JSDOM('<main>' + html + '</main>', {
    url: 'https://m.example.com' + path, runScripts: 'outside-only'
  });
  let isHidden = hidden;
  Object.defineProperty(w.document, 'hidden', { get: () => isHidden, configurable: true });
  Object.defineProperty(w.document, 'visibilityState', { get: () => (isHidden ? 'hidden' : 'visible'), configurable: true });
  w.setHidden = value => { isHidden = value; w.document.dispatchEvent(new w.Event('visibilitychange')); };
  t.after(() => w.close());
  const install = w.eval(source);
  const $ = selector => w.document.querySelector(selector);
  const css = selector => w.getComputedStyle($(selector));
  install({id, host: 'www.example.com'});
  return { w, $, css, install };
}

for (const [id, tag] of [
  ['facebook', '<div data-type="vscroller"><div data-tracking-duration-id="2" id="post">'],
  ['threads', '<div role="article" id="post">'],
  ['reddit', '<shreddit-post id="post">'], ['linkedin', '<div class="feed-shared-update-v2" id="post">'],
  ['x', '<article id="post">']
]) {
  test(id + ' post margins, media and avatar', t => {
    const { css } = page(t, id, tag + '<figure><img id="photo"></figure><img class="avatar" style="border-radius:50%"><video></video>');
    // QF-185 gives LinkedIn feed cards 18px corners; other social posts keep 22px.
    assert.equal(css('#post').borderRadius, id === 'linkedin' ? '18px' : '22px');
    assert.equal(css('#post').marginInline, '12px');
    assert.equal(css('#photo').borderRadius, '14px');
    assert.equal(css('video').borderRadius, '14px');
    assert.equal(css('.avatar').borderRadius, '50%');
    assert.notEqual(css('#photo').objectFit, 'cover');
  });
}
for (const [id, tag] of [
  ['youtube','<ytm-rich-item-renderer>'], ['youtube_music','<ytmusic-two-row-item-renderer>'],
  ['spotify','<a href="/album/a">'], ['netflix','<div class="title-card-container">'],
  ['amazon_prime','<a href="/detail/a">'], ['apple_tv','<a href="/show/a">'],
  ['twitch','<a data-a-target="preview-card-image-link">'], ['tubi','<a href="/movies/a">']
]) {
  test(id + ' artwork and recycled tiles', t => {
    const { $, css } = page(t, id, '');
    $('main').innerHTML = tag + '<img>';
    assert.equal(css('main > *').borderRadius, '16px');
    assert.equal(css('img').borderRadius, '14px');
    $('main').innerHTML = '<dialog><article>Comment</article></dialog>';
    assert.notEqual(css('article').borderRadius, '22px');
  });
}

// QF-175: short-video players stay flush (no rounding) and keep their paging geometry.
test('Reel players stay flush, leave paging geometry alone and stay flush in fullscreen', t => {
  const { w, $, css } = page(t, 'facebook', '<div data-quietfeed-reel-pager><video style="height:100dvh"></video></div>');
  assert.ok(flush(css('video').borderRadius));
  assert.equal(css('video').height, '100dvh');
  $('video').dispatchEvent(new w.Event('webkitbeginfullscreen'));
  assert.ok(css('video').borderRadius === '' || flush(css('video').borderRadius));
  $('video').dispatchEvent(new w.Event('webkitendfullscreen'));
  assert.ok(flush(css('video').borderRadius));
});

test('one stylesheet per document, no cross-host or account styling', t => {
  const { w, $, css, install } = page(t, 'instagram', '<article></article>', '/login/');
  install({id:'instagram',host:'example.com'});
  assert.equal(w.document.querySelectorAll('style[data-qf-rounded]').length, 1);
  assert.notEqual(css('article').borderRadius, '22px');
  $('style').remove();
  install({id:'instagram',host:'other.example.com'});
  assert.equal($('style'), null);
});

test('Instagram Reels stay edge to edge and recover feed margins on Back', t => {
  const {w,css} = page(t,'instagram','<article><video></video></article>', '/reels/77');
  // Instagram feed cards are covered in instagram-cards.test.js; here only the Reel exclusion matters.
  assert.notEqual(css('article').width,'calc(100% - 24px)');
  assert.ok(flush(css('video').borderRadius), 'QF-175: short video stays flush');
  w.history.replaceState({}, '', '/');
  w.dispatchEvent(new w.PopStateEvent('popstate'));
  assert.equal(css('article').width,'calc(100% - 24px)');
  assert.equal(css('article').marginBottom,'14px');
});

test('TikTok keeps the original player geometry', t => {
  const {css} = page(t,'tiktok','<div data-e2e="recommend-list-item-container"><video></video></div>');
  assert.notEqual(css('div').marginInline,'12px');
  assert.ok(flush(css('video').borderRadius), 'QF-175: short video stays flush');
});

test('a password screen and nested replies are excluded', t => {
  const { $, css } = page(t,'x','<article id="post"><article id="reply"></article></article>');
  assert.notEqual(css('#reply').borderRadius,'22px');
  $('main').insertAdjacentHTML('afterbegin','<input type="password">');
  assert.notEqual(css('#post').borderRadius,'22px');
});

test('generic provider shelves retain playback links and do not crop artwork', t => {
  const { $, css } = page(t,'other','<ul><li><a href="/custom/42"><img></a></li></ul>');
  assert.equal(css('img').borderRadius,'14px');
  assert.equal($('a').getAttribute('href'),'/custom/42');
  assert.notEqual(css('img').objectFit,'cover');
});

test('fixed mobile Facebook posts fit the list including the menu and full-width collage', async t => {
  const {w, $, css} = page(t, 'facebook', '<div data-type="vscroller" id="list"></div>');
  const list = $('#list');
  let width = 393;
  Object.defineProperty(list, 'clientWidth', {get: () => width});
  Object.defineProperty(w, 'innerWidth', {get: () => width});
  list.innerHTML = `<div data-tracking-duration-id="p" id="post" style="width:393px;position:relative">
    <div style="width:393px"><button id="menu" style="position:absolute;right:0">More</button></div>
    <div style="width:393px"><img width="196"><img width="197"></div>
    <div data-tracking-duration-id="nested"></div></div>`;
  const post = $('#post');
  const settle = () => new Promise(resolve => setTimeout(resolve, 45));
  await settle();
  const scale = () => Number(post.style.getPropertyValue('--qf-post-scale'));
  assert.ok(Math.abs(scale() * 393 - 369) < 0.1);
  assert.equal(css('#post').marginInline, 'auto');
  assert.equal(css('#post').overflow, 'clip');
  assert.equal(css('#post').borderRadius, '22px');
  assert.equal($('[data-tracking-duration-id="nested"]').style.getPropertyValue('--qf-post-scale'), '');
  assert.equal($('#menu').style.right, '0px');
  width = 375;
  w.dispatchEvent(new w.Event('resize'));
  await settle();
  assert.ok(Math.abs(scale() * 393 - 351) < 0.1);
  post.style.width = '375px';
  await settle();
  assert.ok(Math.abs(scale() * 375 - 351) < 0.1);
  post.removeAttribute('data-tracking-duration-id');
  await settle();
  assert.equal(post.style.getPropertyValue('--qf-post-scale'), '');
});

test('fixed Facebook cards release clipping for open menus and leave Reels untouched', async t => {
  const {w,$,css} = page(t,'facebook','<div data-type="vscroller"><div id="post" data-tracking-duration-id="p" style="width:390px"><button aria-expanded="true">More</button></div></div>');
  Object.defineProperty(w,'innerWidth',{value:390});
  w.dispatchEvent(new w.Event('resize'));
  await new Promise(resolve => setTimeout(resolve,45));
  assert.equal(css('#post').overflow,'visible');
  $('button').setAttribute('aria-expanded','false');
  assert.equal(css('#post').overflow,'clip');
  w.history.replaceState({}, '', '/reel/17/');
  w.dispatchEvent(new w.PopStateEvent('popstate'));
  assert.notEqual(css('#post').overflow,'clip');
  assert.notEqual(css('#post').marginInline,'12px');
});

test('Facebook cards release clipping for an open native dialog', async t => {
  const {w, $, css} = page(t, 'facebook', '<div data-type="vscroller">' +
    '<div id="fixed" data-tracking-duration-id="p" style="width:390px"><dialog></dialog></div>' +
    '<div id="row" data-qf-feed-row><dialog></dialog></div></div>');
  Object.defineProperty(w, 'innerWidth', {value:390});
  w.dispatchEvent(new w.Event('resize'));
  await new Promise(resolve => setTimeout(resolve, 45));
  assert.equal(css('#fixed').overflow, 'clip');
  assert.equal(css('#row').clipPath, 'inset(0 round 22px)');
  for (const dialog of w.document.querySelectorAll('dialog')) dialog.open = true;
  assert.equal(css('#fixed').overflow, 'visible');
  assert.notEqual(css('#row').clipPath, 'inset(0 round 22px)');
  for (const dialog of w.document.querySelectorAll('dialog')) dialog.open = false;
  assert.equal(css('#fixed').overflow, 'clip');
  assert.equal(css('#row').clipPath, 'inset(0 round 22px)');
});

// QF-218: no width fitting while the document is hidden; fitting resumes when it becomes visible.
test('hidden Facebook documents defer width fitting until visible', async t => {
  const {w, $} = page(t, 'facebook', '<div data-type="vscroller" id="list"></div>', '/', { hidden: true });
  Object.defineProperty($('#list'), 'clientWidth', {get: () => 393});
  Object.defineProperty(w, 'innerWidth', {get: () => 393});
  $('#list').innerHTML = '<div data-tracking-duration-id="p" id="post" style="width:393px"></div>';
  const settle = () => new Promise(resolve => setTimeout(resolve, 45));
  await settle();
  assert.equal($('#post').style.getPropertyValue('--qf-post-scale'), '', 'nothing measured while hidden');
  w.setHidden(false);
  await settle();
  assert.ok(Math.abs(Number($('#post').style.getPropertyValue('--qf-post-scale')) * 393 - 369) < 0.1);
});
