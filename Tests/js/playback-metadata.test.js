const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// The shipped playback status script (QF-021), exactly as WebKit receives it.
const { bundledScript } = require('./bundled-script');
const SOURCE = bundledScript('PlaybackStatus');

// Runs the script on `url` and returns the metadata sent with the first playing event.
function firstMetadata({ url, title, session }) {
  const dom = new JSDOM(`<!doctype html><html><head><title>${title}</title></head><body><video></video></body></html>`, {
    url, runScripts: 'outside-only'
  });
  const w = dom.window;
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: m => messages.push(m) } } };
  if (session) Object.defineProperty(w.navigator, 'mediaSession', { value: { metadata: session }, configurable: true });
  w.eval(SOURCE);
  w.document.querySelector('video').dispatchEvent(new w.Event('playing'));
  const sent = messages.find(m => m.metadata);
  dom.window.close();
  return sent ? sent.metadata : null;
}

test('YouTube Music takes the track from the Media Session, not the platform title', () => {
  const meta = firstMetadata({
    url: 'https://music.youtube.com/watch?v=abc', title: 'YouTube Music',
    session: { title: 'Quiet', artist: 'Feeder', artwork: [{ src: 'https://img.example/s.jpg' }, { src: 'https://img.example/l.jpg' }] }
  });
  assert.equal(meta.title, 'Quiet');
  assert.equal(meta.creator, 'Feeder');
  assert.equal(meta.thumbnail, 'https://img.example/l.jpg', 'the largest artwork is used');
});

test('without a Media Session, YouTube Music falls back to the page metadata', () => {
  const meta = firstMetadata({ url: 'https://music.youtube.com/watch?v=abc', title: 'Quiet - YouTube Music' });
  assert.equal(meta.title, 'Quiet - YouTube Music');
});

test('other sites keep the page metadata even when a Media Session exists', () => {
  const meta = firstMetadata({
    url: 'https://www.example.com/watch?v=abc', title: 'Page title',
    session: { title: 'Session title', artist: 'Session artist', artwork: [{ src: 'https://img.example/l.jpg' }] }
  });
  assert.equal(meta.title, 'Page title');
  assert.equal(meta.creator, '');
});

test('YouTube Music sends the Media Session album, trimmed', () => {
  const meta = firstMetadata({
    url: 'https://music.youtube.com/watch?v=abc', title: 'YouTube Music',
    session: { title: 'Quiet', artist: 'Feeder', album: '  Comfort in Sound  ', artwork: [{ src: 'https://img.example/l.jpg' }] }
  });
  assert.equal(meta.album, 'Comfort in Sound');
});

test('a Media Session without an album sends an empty album, not a placeholder', () => {
  const meta = firstMetadata({
    url: 'https://music.youtube.com/watch?v=abc', title: 'YouTube Music',
    session: { title: 'Quiet', artist: 'Feeder', artwork: [] }
  });
  assert.equal(meta.album, '');
});

test('other sites never send an album, even when a Media Session has one', () => {
  const meta = firstMetadata({
    url: 'https://www.example.com/watch?v=abc', title: 'Page title',
    session: { title: 'Session title', album: 'Should not leak' }
  });
  assert.equal(meta.album, '');
});

function playbackPair(t, url) {
  const {window:w}=new JSDOM('<video></video><video></video>', {url,runScripts:'outside-only'});
  t.after(()=>w.close());
  const messages=[];
  w.webkit={messageHandlers:{stillfeed:{postMessage:m=>messages.push(m)}}};
  w.eval(SOURCE);
  const [first,second]=w.document.querySelectorAll('video');
  for (const v of [first,second]) Object.defineProperty(v,'paused',{value:false,writable:true});
  first.currentTime=14;
  second.currentTime=71;
  const emit=(video,type)=>video.dispatchEvent(new w.Event(type));
  return {w,first,second,messages,emit};
}

for (const url of ['https://www.instagram.com/reel/abc/','https://m.youtube.com/watch?v=abc','https://www.twitch.tv/example']) {
  test(new URL(url).hostname+' ignores late events from the previous player', t=>{
    const {first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    emit(second,'playing');
    first.paused=true;
    for (const event of ['pause','waiting','stalled','error','timeupdate']) emit(first,event);
    assert.deepEqual(messages.map(m=>m.position),[14,71]);
    second.currentTime=72;
    emit(second,'timeupdate');
    assert.equal(messages.at(-1).position,72);
    emit(second,'waiting');
    emit(second,'error');
    second.paused=true;
    emit(second,'pause');
    assert.deepEqual(messages.slice(-3).map(m=>m.status),['buffering','error','paused']);
    first.paused=false;
    emit(first,'playing');
    assert.equal(messages.at(-1).position,14);
  });
}

test('a pinned video keeps reporting while a second player starts, then releases ownership',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.twitch.tv/example');
  emit(first,'playing');
  w.__quietFeedMiniVideo={element:new w.WeakRef(first)};
  emit(second,'playing');
  emit(second,'timeupdate');
  assert.equal(messages.length,1);
  delete w.__quietFeedMiniVideo;
  first.remove();
  emit(second,'timeupdate');
  assert.equal(messages.at(-1).position,71);
});
