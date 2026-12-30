const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');
const script = bundledScript('YouTubeQueueCards');
const home = 'https://m.youtube.com/';
const card = (id, title = 'Video') =>
  '<ytm-media-item><a href="/watch?v=' + id + '&amp;si=discard"><h3>' + title +
  '</h3></a><a href="/@channel">Creator</a><span class="badge-shape-wiz__text">12:34</span></ytm-media-item>';

function read(html, url = home) {
  const {window: w} = new JSDOM(html, {url, runScripts: 'outside-only'});
  try {
    w.HTMLElement.prototype.getClientRects = function () { return this.hidden ? [] : [{}]; };
    w.HTMLElement.prototype.getBoundingClientRect = function () { return {bottom: this.hasAttribute('data-past') ? -10 : 20}; };
    const before = w.document.body.innerHTML;
    const result = w.eval('(function(){' + script + '})()');
    assert.equal(w.document.body.innerHTML, before);
    return JSON.parse(JSON.stringify(result));
  } finally { w.close(); }
}

for (const route of ['', 'results?search_query=test', 'feed/subscriptions', 'watch?v=z1234567890']) {
  test('reads mobile cards in order without sharing tracking parameters on ' + (route || 'Home'), () => {
    const rows = read(card('a1234567890', 'First   story') + card('a1234567890') + card('b_3456789-0'), home + route);
    assert.deepEqual(rows, [
      {id: 'a1234567890', title: 'First story', channel: 'Creator', duration: '12:34'},
      {id: 'b_3456789-0', title: 'Video', channel: 'Creator', duration: '12:34'}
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
