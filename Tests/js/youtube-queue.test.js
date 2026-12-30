const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');
const script = bundledScript('YouTubeQueueCards');
const home = 'https://m.youtube.com/';
const card = (id, title = 'Video') =>
  '<ytm-media-item><a href="/watch?v=' + id + '&amp;si=discard"><h3>' + title +
  '</h3></a><a href="/@channel">Creator</a><span class="badge-shape-wiz__text">12:34</span></ytm-media-item>';

function read(html, url = home, creatorsOnly = false) {
  const {window: w} = new JSDOM(html, {url, runScripts: 'outside-only'});
  try {
    w.HTMLElement.prototype.getClientRects = function () { return this.hidden ? [] : [{}]; };
    w.HTMLElement.prototype.getBoundingClientRect = function () { return {bottom: this.hasAttribute('data-past') ? -10 : 20}; };
    const before = w.document.body.innerHTML;
    const result = w.eval('(function(creatorsOnly){' + script + '})')(creatorsOnly);
    assert.equal(w.document.body.innerHTML, before);
    return JSON.parse(JSON.stringify(result));
  } finally { w.close(); }
}

for (const route of ['', 'results?search_query=test', 'feed/subscriptions', 'watch?v=z1234567890']) {
  test('reads mobile cards in order without sharing tracking parameters on ' + (route || 'Home'), () => {
    const rows = read(card('a1234567890', 'First   story') + card('a1234567890') + card('b_3456789-0'), home + route);
    assert.deepEqual(rows, [
      {id: 'a1234567890', title: 'First story', channel: 'Creator', creator: '@channel', duration: '12:34'},
      {id: 'b_3456789-0', title: 'Video', channel: 'Creator', creator: '@channel', duration: '12:34'}
    ]);
  });
}

test('reads desktop titles and skips the current video', () => {
  const html = '<ytd-compact-video-renderer><a id="video-title" href="/watch?v=abcdef12345">Next</a></ytd-compact-video-renderer>';
  assert.deepEqual(read(html + card('z1234567890'), 'https://www.youtube.com/watch?v=z1234567890'),
    [{id: 'abcdef12345', title: 'Next', channel: '', duration: ''}]);
});

test('ignores hidden, promoted, untitled and ambiguous cards', () => {
  const sample = card('a1234567890');
  for (const html of ['<div hidden>' + sample + '</div>', '<ytm-ad-slot-renderer>' + sample + '</ytm-ad-slot-renderer>',
    card('a1234567890', ' '), card('a1234567890&amp;v=abcdef12345'), card('bad'), card('1234567890!'),
    sample.replace('/watch?', 'https://www.youtube.com.example.org/watch?'), sample.replace('/watch?', '/shorts?')]) {
    assert.deepEqual(read(html), []);
  }
});

test('does not read account screens, other providers or YouTube Music', () => {
  for (const url of [home + 'account', 'https://example.org/', 'https://music.youtube.com/']) {
    assert.deepEqual(read(card('a1234567890'), url), []);
  }
});

test('scrolling past the first dozen videos changes the available queue choices', () => {
  const past = card('a1234567890').replace('<ytm-media-item>', '<ytm-media-item data-past>');
  assert.deepEqual(read(past.repeat(15) + card('b1234567890')).map(row => row.id), ['b1234567890']);
});

test('limits results and title length on long feeds', () => {
  const rows = read(Array.from({length: 20}, (_, i) => card(String(i).padStart(11, '0'), 'a'.repeat(300))).join(''));
  assert.equal(rows.length, 12);
  assert.equal(rows[0].title.length, 180);
});

test('Creators reads watch owner first and strips tracking and channel subpages', () => {
  const owner = '<ytm-slim-owner-renderer><a href="/@owner/videos?si=private">The owner</a></ytm-slim-owner-renderer>';
  const html = owner + card('a1234567890') + card('b1234567890');
  assert.deepEqual(read(html,home+'watch?v=c1234567890',true),[
    {path:'@owner',name:'The owner'}, {path:'@channel',name:'Creator'}
  ]);
});

test('Creators preserves distinct channel identities with identical names', () => {
  const channel = 'channel/UC' + 'a'.repeat(22);
  const html = '<ytm-channel-renderer><a href="/'+channel+'">Creator</a></ytm-channel-renderer>' + card('a1234567890');
  assert.deepEqual(read(html,home+'results?search_query=x',true),[
    {path:channel,name:'Creator'}, {path:'@channel',name:'Creator'}
  ]);
  assert.deepEqual(read('',home+channel+'/playlists',true),[{path:channel,name:channel}]);
});

test('channel pages support Up Next and international handles', () => {
  const url = home + '@సంగీతం/videos';
  assert.equal(read(card('a1234567890'),url).length,1);
  assert.deepEqual(read('<ytm-page-header-renderer><h1>Music</h1></ytm-page-header-renderer>',url,true),
    [{path:'@సంగీతం',name:'Music'}]);
});

test('Creators ignores hidden, ambiguous, external and malformed channel links', () => {
  const html = card('a1234567890');
  for (const href of ['https://youtube.com.example.org/@fake','https://person@youtube.com/@fake',
    '/@fake%2Fsignin','/channel/UCshort','/@handle/checkout','/@bad%ZZ','/account']) {
    assert.deepEqual(read(html.replace('/@channel',href),home,true),[]);
  }
  assert.deepEqual(read(html.replace('</ytm-media-item>','<a href="/@other">Other</a></ytm-media-item>'),home,true),[]);
  assert.deepEqual(read('<div hidden>'+html+'</div>',home,true),[]);
  assert.deepEqual(read(html,home+'account',true),[]);
});
