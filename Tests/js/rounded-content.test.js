const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');
const source = '(function(options){' + bundledScript('RoundedContent') + '})';

function page(t, id, html, path = '/') {
  const { window: w } = new JSDOM('<main>' + html + '</main>', {
    url: 'https://m.example.com' + path, runScripts: 'outside-only'
  });
  t.after(() => w.close());
  const install = w.eval(source);
  const $ = selector => w.document.querySelector(selector);
  const css = selector => w.getComputedStyle($(selector));
  install({id, host: 'www.example.com'});
  return { w, $, css, install };
}

for (const [id, tag] of [
  ['facebook', '<div data-type="vscroller"><div data-tracking-duration-id="2" id="post">'],
  ['instagram', '<article id="post">'], ['threads', '<div role="article" id="post">'],
  ['reddit', '<shreddit-post id="post">'], ['linkedin', '<div class="feed-shared-update-v2" id="post">'],
  ['x', '<article id="post">']
]) {
  test(id + ' post margins, media and avatar', t => {
    const { css } = page(t, id, tag + '<figure><img id="photo"></figure><img class="avatar" style="border-radius:50%"><video></video>');
    assert.equal(css('#post').borderRadius, '22px');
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

test('rounded Reel corners leave paging geometry alone and clear in fullscreen', t => {
  const { w, $, css } = page(t, 'facebook', '<div data-quietfeed-reel-pager><video style="height:100dvh"></video></div>');
  assert.equal(css('video').borderRadius, '16px');
  assert.equal(css('video').height, '100dvh');
  $('video').dispatchEvent(new w.Event('webkitbeginfullscreen'));
  assert.notEqual(css('video').borderRadius, '16px');
  $('video').dispatchEvent(new w.Event('webkitendfullscreen'));
  assert.equal(css('video').borderRadius, '16px');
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
  assert.notEqual(css('article').marginInline,'12px');
  assert.ok(['14px','16px'].includes(css('video').borderRadius));
  w.history.replaceState({}, '', '/');
  w.dispatchEvent(new w.PopStateEvent('popstate'));
  assert.equal(css('article').marginInline,'12px');
});

test('TikTok keeps the original player geometry', t => {
  const {css} = page(t,'tiktok','<div data-e2e="recommend-list-item-container"><video></video></div>');
  assert.notEqual(css('div').marginInline,'12px');
  assert.ok(['14px','16px'].includes(css('video').borderRadius));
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
