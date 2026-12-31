const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

// The shipped playback status script (QF-021), exactly as WebKit receives it.
const { bundledScript } = require('./bundled-script');
const SOURCE = '(() => {\n' + bundledScript('ClosedDialog') + '\n' + bundledScript('PlaybackStatus') + '\n})();';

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

function queueFixture(t) {
  const p = playbackPair(t,'https://m.youtube.com/watch?v=abc');
  const {w,first,second,emit,messages} = p;
  const root = w.document.createElement('div');
  root.id = 'movie_player';
  w.document.body.appendChild(root);
  root.appendChild(first);
  second.paused = true;
  for (const [key,value] of Object.entries({ended:false,duration:90,currentSrc:'blob:original'}))
    Object.defineProperty(first,key,{value,writable:true});
  emit(first,'playing');
  return {...p, finish() {
    first.currentTime = 90;
    first.ended = true;
    emit(first,'ended');
    return messages.find(m=>m.queueCompletion)?.queueCompletion;
  }};
}

test('queue completion is emitted once for a finished YouTube watch owner and never for pause', t=>{
  const {w,first,emit,finish,messages} = queueFixture(t);
  first.paused = true;
  emit(first,'pause');
  assert.equal(messages.some(m=>m.queueCompletion),false);
  const token = finish();
  assert.ok(token);
  assert.equal(w.__quietfeedQueueReady(token),true);
  assert.equal(w.__quietfeedQueueReady('wrong'),false);
  emit(first,'timeupdate');
  emit(first,'ended');
  assert.equal(messages.filter(m=>m.queueCompletion).length,1);
});

for (const reason of ['replay','replacement','source','navigation','competing playback','reload','pagehide','dialog','PiP']) {
  test('queued advance is invalidated by '+reason,t=>{
    const {w,first,second,emit,finish} = queueFixture(t);
    const token = finish();
    assert.equal(w.__quietfeedQueueReady(token),true);
    if(reason==='replay'){ first.ended=false; first.currentTime=0; emit(first,'playing'); }
    if(reason==='replacement') first.remove();
    if(reason==='source') first.currentSrc='blob:new';
    if(reason==='navigation') w.history.pushState({},'','/watch?v=next');
    if(reason==='competing playback') second.paused=false;
    if(reason==='reload') emit(first,'loadstart');
    if(reason==='pagehide') w.dispatchEvent(new w.Event('pagehide'));
    if(reason==='dialog') w.document.body.appendChild(w.document.createElement('dialog')).open=true;
    if(reason==='PiP') w.document.pictureInPictureElement=first;
    assert.equal(w.__quietfeedQueueReady(token),false);
  });
}

for (const reason of ['ad','live','loop','preview','wrong route','outside watch player']) {
  test('no queue countdown for '+reason,t=>{
    const {w,first,finish} = queueFixture(t);
    if(reason==='ad') first.parentElement.className='ad-showing';
    if(reason==='live') first.duration=Infinity;
    if(reason==='loop') first.loop=true;
    if(reason==='preview') first.dataset.preview='true';
    if(reason==='wrong route') w.history.pushState({},'','/shorts/abc');
    if(reason==='outside watch player') first.parentElement.removeAttribute('id');
    assert.equal(finish(),undefined);
  });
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
  w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc,invalidated:false};
  emit(second,'playing');
  emit(second,'timeupdate');
  assert.equal(messages.length,1);
  delete w.__quietFeedMiniVideo;
  first.remove();
  emit(second,'timeupdate');
  assert.equal(messages.at(-1).position,71);
});

function routeFlags(video, {wireless = true, width = 640, height = 360} = {}) {
  Object.defineProperties(video, {
    videoWidth: {value: width, configurable: true},
    videoHeight: {value: height, configurable: true},
    webkitCurrentPlaybackTargetIsWireless: {value: wireless, writable: true, configurable: true}
  });
}

test('an actual routed video reports eligibility and clears it on wireless disconnect',t=>{
  const {first,messages,emit}=playbackPair(t,'https://m.youtube.com/watch?v=abc');
  routeFlags(first);
  emit(first,'playing');
  assert.equal(messages.at(-1).airPlayVideoRouted,true);
  first.webkitCurrentPlaybackTargetIsWireless=false;
  emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
  assert.equal(messages.at(-1).available,true);
  assert.equal(messages.at(-1).type,'airPlayVideoStatus'); assert.equal(messages.at(-1).routed,false);
});

test('unrouted, zero-dimension, disabled and preview media cannot report routed video',t=>{
  const {first,messages,emit}=playbackPair(t,'https://music.youtube.com/watch?v=abc');
  routeFlags(first,{wireless:false});
  emit(first,'playing');
  assert.equal(messages.at(-1).airPlayVideoRouted,false);
  assert.equal(messages.at(-1).airPlayVideoAvailable,true);
  routeFlags(first,{width:0});
  emit(first,'playing');
  assert.equal(messages.at(-1).airPlayVideoAvailable,false);
  assert.equal(messages.at(-1).airPlayVideoRouted,false);
  routeFlags(first);
  first.disableRemotePlayback=true;
  emit(first,'playing');
  assert.equal(messages.at(-1).airPlayVideoRouted,false);
  first.disableRemotePlayback=false;
  first.dataset.preview='true';
  emit(first,'playing');
  assert.equal(messages.at(-1).airPlayVideoRouted,false);
});

test('delayed wireless and reload events from a previous video cannot change current route',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://www.primevideo.com/detail/example');
  routeFlags(first);
  routeFlags(second);
  emit(first,'playing');
  emit(second,'playing');
  const count=messages.length;
  emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
  emit(first,'emptied');
  assert.equal(messages.length,count);
  emit(second,'loadstart');
  assert.equal(messages.at(-1).available,false);
  assert.equal(messages.at(-1).type,'airPlayVideoStatus'); assert.equal(messages.at(-1).routed,false);
  emit(second,'playing');
  assert.equal(messages.at(-1).airPlayVideoRouted,true);
  emit(second,'ended');
  assert.equal(messages.at(-1).type,'airPlayVideoStatus'); assert.equal(messages.at(-1).routed,false);
});

test('pagehide expires the active video route without publishing a media URL',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  routeFlags(first);
  emit(first,'playing');
  w.dispatchEvent(new w.Event('pagehide'));
  assert.equal(messages.at(-1).type,'airPlayVideoStatus'); assert.equal(messages.at(-1).routed,false);
});

for (const [provider,url] of [
  ['Instagram','https://www.instagram.com/reel/example/'],
  ['TikTok','https://www.tiktok.com/@example/video/123'],
  ['Reddit','https://www.reddit.com/r/example/comments/abc/post/']
]) {
  test(provider+' ignores stale sibling events after the owning video pauses',t=>{
    const {first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    emit(second,'playing');
    second.paused=true;
    emit(second,'pause');
    first.paused=true;
    for (const event of ['pause','waiting','stalled','error','timeupdate']) emit(first,event);
    assert.deepEqual(messages.map(m=>[m.status,m.position]),[
      ['playing',14],['playing',71],['paused',71]
    ]);
    first.paused=false;
    emit(first,'playing');
    assert.equal(messages.at(-1).position,14,'an actual playing event can take ownership');
  });

  test(provider+' adopts a running replacement on progress and rejects delayed previous-player events',t=>{
    const {first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    first.paused=true;
    emit(first,'pause');
    emit(first,'timeupdate'); // consume the previous player's reporting interval
    routeFlags(second);
    emit(second,'timeupdate');
    assert.equal(messages.at(-1).position,71,'replacement gets its own reporting interval');
    assert.equal(messages.at(-1).airPlayVideoRouted,true,'replacement is the current owner in the bridge');
    assert.ok(messages.at(-1).metadata,'ownership change refreshes metadata even on the same page');
    const count=messages.length;
    first.paused=false;
    emit(first,'waiting');
    emit(first,'timeupdate');
    emit(first,'error');
    assert.equal(messages.length,count);
  });

  test(provider+' refreshes progress and metadata after the active element reloads',t=>{
    const {first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    emit(first,'timeupdate');
    const count=messages.length;
    emit(second,'emptied');
    emit(first,'timeupdate');
    assert.equal(messages.length,count,'unrelated reload must not reset throttling');
    emit(first,'loadstart');
    first.currentTime=0;
    emit(first,'playing');
    assert.ok(messages.at(-1).metadata,'same-element reload gets a fresh metadata snapshot');
    const after=messages.length;
    first.currentTime=1;
    emit(first,'timeupdate');
    assert.equal(messages.length,after+1);
    assert.equal(messages.at(-1).position,1);
  });
}

test('a sole replacement can still report startup buffering and errors after the old player is removed',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://m.youtube.com/watch?v=example');
  emit(first,'playing');
  first.remove();
  second.paused=true;
  emit(second,'waiting');
  emit(second,'error');
  assert.deepEqual(messages.slice(-2).map(m=>[m.status,m.position]),[['buffering',71],['error',71]]);
  second.paused=false;
  emit(second,'playing');
  assert.equal(messages.at(-1).status,'playing');
});

test('initial paused seek on a sole player still reports its position',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://m.youtube.com/watch?v=example');
  second.remove();
  first.paused=true;
  first.currentTime=30;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,30);
  assert.equal(messages.at(-1).status,'paused');
});

for (const [provider, url, nextPath] of [
  ['X', 'https://x.com/example/status/123', '/example/status/456'],
  ['Threads', 'https://www.threads.com/@example/post/abc', '/@example/post/def'],
  ['LinkedIn', 'https://www.linkedin.com/feed/update/urn:li:activity:123/', '/feed/update/urn:li:activity:456/']
]) {
  test(provider+' rejects retained playback after post navigation until fresh playback', t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',nextPath);
    w.document.title='New post';
    emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
    for (const event of ['timeupdate','waiting','stalled','pause','error']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1,'old events must not be attributed to the new post');
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    assert.equal(messages.at(-1).metadata.title,'New post');
    assert.equal(messages.at(-1).position,71);
    second.currentTime=72;
    emit(second,'timeupdate');
    assert.equal(messages.at(-1).position,72);
  });

  test(provider+' ignores hidden retained players without blocking a visible dialog', t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    const wrapper=w.document.createElement('div');
    wrapper.hidden=true;
    second.replaceWith(wrapper);
    wrapper.append(second);
    emit(second,'playing');
    assert.equal(messages.length,1);
    wrapper.hidden=false;
    wrapper.setAttribute('inert','');
    emit(second,'playing');
    assert.equal(messages.length,1);
    wrapper.removeAttribute('inert');
    wrapper.style.display='none';
    emit(second,'playing');
    assert.equal(messages.length,1);
    wrapper.style.display='';
    wrapper.setAttribute('role','dialog');
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' permits a reused player to establish a new post and ignores fragment navigation', t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',nextPath);
    emit(first,'loadstart');
    first.currentTime=0;
    emit(first,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    assert.equal(messages.at(-1).position,0);
    w.history.replaceState({},'',nextPath+'#details');
    first.currentTime=1;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,1);
  });
}

test('YouTube retains same-element progress across watch URL changes',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://m.youtube.com/watch?v=first');
  emit(first,'playing');
  w.history.pushState({},'','/watch?v=second');
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
});

test('Facebook rejects the retained reel pause and progress after returning Home', t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://m.facebook.com/reel/123/');
  emit(first,'playing');
  w.history.pushState({},'','/');
  first.paused=true;
  emit(first,'pause');
  emit(first,'timeupdate');
  assert.equal(messages.length,1);
  emit(second,'playing');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
  assert.equal(messages.at(-1).position,71);
});

test('Facebook rejects inline playback status from Home after entering Reels',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.facebook.com/');
  emit(first,'playing');
  w.history.pushState({},'','/reel/456/');
  emit(first,'timeupdate');
  emit(first,'waiting');
  second.hidden=true;
  emit(second,'playing');
  assert.equal(messages.length,1);
  second.hidden=false;
  emit(second,'playing');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
  assert.equal(messages.at(-1).position,71);
});

for (const url of ['https://m.youtube.com/watch?v=abc','https://music.youtube.com/watch?v=abc']) {
  test(new URL(url).hostname+' ignores a marked preview attempting to take playback ownership',t=>{
    const {first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    second.dataset.preview='true';
    emit(second,'playing');
    emit(second,'timeupdate');
    assert.equal(messages.length,1);
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
  });

  test(new URL(url).hostname+' releases an invalidated or recycled mini-player pin',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    Object.defineProperty(first,'currentSrc',{value:'original',writable:true});
    emit(first,'playing');
    w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc,invalidated:false};
    emit(second,'playing');
    assert.equal(messages.length,1);
    w.__quietFeedMiniVideo.invalidated=true;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
    w.__quietFeedMiniVideo.invalidated=false;
    first.currentSrc='replacement';
    second.currentTime=72;
    emit(second,'timeupdate');
    assert.equal(messages.at(-1).position,72);
  });
}

for (const [provider,url,next] of [
  ['Netflix','https://www.netflix.com/watch/123','/watch/456'],
  ['Prime Video','https://www.primevideo.com/detail/series?episodeId=one','/detail/series?episodeId=two'],
  ['Disney+','https://www.disneyplus.com/play/123','/play/456']
]) {
  test(provider+' rejects old episode events after a content route change',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
    for(const event of ['timeupdate','waiting','pause','error']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1);
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' rejects marked and hidden retained player takeover',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    second.dataset.preview='true';
    emit(second,'playing');
    delete second.dataset.preview;
    second.hidden=true;
    emit(second,'playing');
    assert.equal(messages.length,1);
    second.hidden=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' expires an owner recycled into a marked preview',t=>{
    const {first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    first.dataset.testid='preview';
    emit(first,'timeupdate');
    emit(first,'waiting');
    assert.equal(messages.filter(m=>m.type==='playbackStatus').length,1);
    assert.equal(messages.at(-1).type,'airPlayVideoStatus');
    assert.equal(messages.at(-1).available,false);
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' keeps startup diagnostics after a detached owner and ignores tracking changes',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    const updated=new w.URL(url);
    updated.searchParams.set('ref','test');
    updated.hash='details';
    w.history.replaceState({},'',updated.href);
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    first.remove();
    w.history.pushState({},'',next);
    second.paused=true;
    emit(second,'waiting');
    emit(second,'error');
    assert.deepEqual(messages.slice(-2).map(m=>m.status),['buffering','error']);
    second.paused=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
}

test('Prime Video on an allowed Amazon host treats asin changes as content changes',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.amazon.com/gp/video/detail?asin=one');
  emit(first,'playing');
  w.history.pushState({},'','/gp/video/detail?asin=two');
  emit(first,'timeupdate');
  assert.equal(messages.length,1);
  emit(second,'playing');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
});

test('Prime Video distinguishes an episode ID from an equal ASIN query value',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.primevideo.com/detail/series?asin=same');
  emit(first,'playing');
  w.history.pushState({},'','/detail/series?episodeId=same');
  emit(first,'timeupdate');
  assert.equal(messages.length,1);
  emit(first,'loadstart');
  first.currentTime=0;
  emit(first,'playing');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
  assert.equal(messages.at(-1).position,0);
});

test('a Netflix owner can continue reporting when its presentation becomes hidden on the same route',t=>{
  const {first,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  emit(first,'playing');
  first.hidden=true;
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
});

test('streaming startup can report a sole hidden video without a competing player',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://www.disneyplus.com/play/123');
  second.remove();
  first.hidden=true;
  emit(first,'playing');
  assert.equal(messages.at(-1).status,'playing');
});

for (const [provider,url,next] of [
  ['Hulu','https://www.hulu.com/watch/123','/watch/456'],
  ['HBO Max','https://www.hbomax.com/video/123','/video/456'],
  ['Max alias','https://play.max.com/video/123','/video/456'],
  ['Paramount+','https://www.paramountplus.com/video/123','/video/456'],
  ['Peacock','https://www.peacocktv.com/watch/playback/123','/watch/playback/456']
]) {
  test(provider+' retained episode events cannot report against a new route',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
    for (const event of ['pause','waiting','timeupdate','error']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1);
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' rejects marked preview and hidden competitor while preserving subtitle dialog owner',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    const dialog=w.document.createElement('div');
    dialog.setAttribute('role','dialog');
    dialog.setAttribute('aria-label','Audio and subtitles');
    w.document.body.append(dialog);
    second.dataset.preview='true';
    emit(second,'playing');
    delete second.dataset.preview;
    second.hidden=true;
    emit(second,'playing');
    assert.equal(messages.length,1);
    first.paused=true;
    emit(first,'pause');
    assert.equal(messages.at(-1).status,'paused');
    assert.equal(messages.at(-1).position,14);
    dialog.remove();
    second.hidden=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' recovers status from a pinned video recycled into a preview',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc,invalidated:false};
    emit(second,'playing');
    assert.equal(messages.length,1,'a valid pin still owns playback');
    first.dataset.testid='preview';
    // The provider can recycle the media without emitting an event on it.
    // The replacement reports progress before a new playing event arrives.
    emit(second,'timeupdate');
    assert.equal(messages.at(-1).type,'playbackStatus');
    assert.equal(messages.at(-1).position,71);
    assert.equal(messages.filter(m=>m.type==='airPlayVideoStatus').length,1);
    emit(first,'pause');
    assert.equal(messages.at(-1).position,71);
    assert.equal(messages.filter(m=>m.type==='airPlayVideoStatus').length,1);
  });

  test(provider+' preserves same-route controls, fragment changes and replacement startup diagnostics',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.replaceState({},'',url+'?ref=example#audio');
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
    first.remove();
    w.history.pushState({},'',next);
    second.paused=true;
    emit(second,'waiting');
    emit(second,'error');
    assert.deepEqual(messages.slice(-2).map(m=>m.status),['buffering','error']);
    second.paused=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
}

test('Netflix also releases a recycled preview pin on replacement progress',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  emit(first,'playing');
  w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc,invalidated:false};
  first.dataset.preview='true';
  emit(second,'timeupdate');
  assert.equal(messages.at(-1).position,71);
});

for (const [provider,url,next] of [
  ['Tubi movie','https://tubitv.com/movies/123/first','/movies/456/second'],
  ['Tubi series','https://tubitv.com/tv-shows/123/first','/tv-shows/456/second'],
  ['Pluto live','https://pluto.tv/us/live-tv/channel-one','/us/live-tv/channel-two'],
  ['Pluto on demand','https://pluto.tv/us/on-demand/movies/first','/us/on-demand/episodes/second']
]) {
  test(provider+' rejects retained status and route signals after changing content identity',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
    for (const event of ['timeupdate','pause','waiting','error']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1);
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    assert.equal(messages.at(-1).position,71);
  });
}

for (const [provider,url] of [
  ['Tubi','https://tubitv.com/movies/123/title'],
  ['Pluto TV','https://pluto.tv/us/live-tv/channel-one']
]) {
  test(provider+' rejects an explicitly marked preview or hidden competing player',t=>{
    const {first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    second.dataset.preview='true';
    emit(second,'playing');
    delete second.dataset.preview;
    second.hidden=true;
    emit(second,'playing');
    assert.equal(messages.length,1);
    second.hidden=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' permits running replacement recovery after the pinned owner becomes a preview',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc,invalidated:false};
    emit(second,'playing');
    assert.equal(messages.length,1);
    first.dataset.testid='preview';
    emit(second,'timeupdate');
    assert.equal(messages.at(-1).type,'playbackStatus');
    assert.equal(messages.at(-1).position,71);
    assert.equal(messages.filter(m=>m.type==='airPlayVideoStatus').length,1);
  });
}

test('Pluto live guide navigation leaves current playback active but retains the channel identity',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://pluto.tv/us/live-tv/channel-one');
  emit(first,'playing');
  w.history.pushState({},'','/us/live-tv?guide=1');
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
  emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
  assert.equal(messages.at(-1).type,'airPlayVideoStatus');
  w.history.pushState({},'','/us/live-tv/channel-one#guide');
  emit(first,'waiting');
  assert.equal(messages.at(-1).status,'buffering');
  w.history.pushState({},'','/us/live-tv?guide=1');
  emit(first,'playing');
  const count=messages.length;
  w.history.pushState({},'','/us/live-tv/channel-two');
  emit(first,'pause');
  assert.equal(messages.length,count,'a guide must not erase the previously owned channel');
  emit(second,'playing');
  assert.equal(messages.at(-1).position,71);
});

test('Tubi live guide and tracking navigation do not interrupt a continuous player',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://tubitv.com/live');
  emit(first,'playing');
  w.history.pushState({},'','/live/guide?ref=example#channels');
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
  emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
  assert.equal(messages.at(-1).type,'airPlayVideoStatus');
});

test('Tubi movie slug changes preserve the same content owner',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://tubitv.com/movies/123/original');
  emit(first,'playing');
  w.history.pushState({},'','/movies/123/renamed?ref=guide#details');
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
});

test('Pluto on-demand replacement still reports startup diagnostics after detachment',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://pluto.tv/us/on-demand/movies/first');
  emit(first,'playing');
  first.remove();
  w.history.pushState({},'','/us/on-demand/movies/second');
  second.paused=true;
  emit(second,'waiting');
  emit(second,'error');
  assert.deepEqual(messages.slice(-2).map(m=>m.status),['buffering','error']);
  second.paused=false;
  emit(second,'playing');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
});

for (const [provider,url,next] of [
  ['aha','https://www.aha.video/episode/series-one/episode-1','/episode/series-two/episode-1'],
  ['ETV Win','https://www.etvwin.com/shows/series-one/episode-1','/shows/series-two/episode-1'],
  ['Sun NXT','https://www.sunnxt.com/episode/series-one/episode-1','/episode/series-two/episode-1'],
  ['ZEE5','https://www.zee5.com/tv-shows/series-one/episode-1','/tv-shows/series-two/episode-1'],
  ['Apple TV','https://tv.apple.com/us/episode/episode-1/umc.cmc.first','/us/episode/episode-1/umc.cmc.second'],
  ['Crunchyroll','https://www.crunchyroll.com/watch/first/episode-1','/watch/second/episode-1']
]) {
  test(provider+' rejects late episode events even when the episode slug is reused by another series',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
    for (const event of ['timeupdate','pause','waiting','stalled','error']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1);
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' rejects late episode events on return to the catalog',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'','/');
    emit(first,'pause');
    emit(first,'timeupdate');
    emit(first,'error');
    assert.equal(messages.length,1);
  });

  test(provider+' preserves the owner behind provider control panels and rejects preview/hidden contenders',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    const panel=w.document.createElement('div');
    panel.setAttribute('role','dialog');
    panel.setAttribute('aria-label','Audio and subtitles');
    w.document.body.append(panel);
    second.setAttribute('data-preview','true');
    emit(second,'playing');
    second.removeAttribute('data-preview');
    second.style.visibility='hidden';
    emit(second,'playing');
    assert.equal(messages.length,1);
    first.paused=true;
    emit(first,'pause');
    assert.equal(messages.at(-1).status,'paused');
    assert.equal(messages.at(-1).position,14);
    panel.remove();
    second.style.visibility='';
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });

  test(provider+' releases a retained pin when the owner becomes a preview',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc,invalidated:false};
    emit(second,'playing');
    assert.equal(messages.length,1,'the valid pin is still respected');
    first.dataset.testid='preview';
    emit(second,'timeupdate');
    assert.equal(messages.at(-1).type,'playbackStatus');
    assert.equal(messages.at(-1).position,71);
    assert.equal(messages.filter(m=>m.type==='airPlayVideoStatus').length,1);
    const count=messages.length;
    emit(first,'playing');
    assert.equal(messages.length,count);
  });

  test(provider+' permits real playback on a reused element and preserves tracking and fragment navigation',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(first,'loadstart');
    first.currentTime=0;
    emit(first,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
    assert.equal(messages.at(-1).position,0);
    w.history.replaceState({},'',next+'/?ref=example#captions');
    first.currentTime=1;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,1);
  });

  test(provider+' preserves sole replacement startup diagnostics after navigation',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    first.remove();
    w.history.pushState({},'',next);
    second.paused=true;
    emit(second,'waiting');
    emit(second,'error');
    assert.deepEqual(messages.slice(-2).map(m=>m.status),['buffering','error']);
    second.paused=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
}

test('Crunchyroll preserves playback across a changed slug for the same watch ID',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.crunchyroll.com/watch/episode-one/old-title');
  emit(first,'playing');
  w.history.pushState({},'','/watch/episode-one/new-title?ref=example#captions');
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
  emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
  assert.equal(messages.at(-1).type,'airPlayVideoStatus');
});

test('Crunchyroll rejects retained playback when leaving a watch ID for a series ID',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.crunchyroll.com/watch/shared/episode');
  emit(first,'playing');
  w.history.pushState({},'','/series/shared/title');
  emit(first,'timeupdate');
  assert.equal(messages.length,1,'watch and series routes are distinct');
});

test('Apple TV scope does not change continuous playback on other Apple hosts',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://music.apple.com/us/album/first');
  emit(first,'playing');
  w.history.pushState({},'','/us/album/second');
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
});

for (const [label,url,next] of [
  ['live channel','https://www.twitch.tv/channel_one','/channel_two'],
  ['VOD','https://m.twitch.tv/videos/123','/videos/456'],
  ['channel clip','https://www.twitch.tv/channel_one/clip/first','/channel_one/clip/second'],
  ['standalone clip','https://clips.twitch.tv/first','/second'],
  ['catalog return','https://www.twitch.tv/channel_one','/directory']
]) {
  test('Twitch '+label+' rejects status from the retained previous owner',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
    for(const event of ['timeupdate','pause','waiting','stalled','error']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1);
    if(label!=='catalog return'){
      emit(second,'playing');
      assert.equal(messages.at(-1).metadata.url,w.location.href);
      assert.equal(messages.at(-1).position,71);
    }
  });
}

test('Twitch ignores clearly marked previews and hidden contenders without pausing playback',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://www.twitch.tv/channel_one');
  first.pause=second.pause=()=>assert.fail('must not pause provider media');
  first.play=second.play=()=>assert.fail('must not start provider media');
  emit(first,'playing');
  second.dataset.preview='true';
  emit(second,'playing');
  delete second.dataset.preview;
  second.hidden=true;
  emit(second,'playing');
  assert.equal(messages.length,1);
  second.hidden=false;
  emit(second,'playing');
  assert.equal(messages.at(-1).position,71);
});

test('Twitch releases a recycled preview pin when a running replacement reports progress',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.twitch.tv/channel_one');
  emit(first,'playing');
  w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc,invalidated:false};
  emit(second,'playing');
  assert.equal(messages.length,1);
  first.dataset.testid='preview';
  emit(second,'timeupdate');
  assert.equal(messages.at(-1).type,'playbackStatus');
  assert.equal(messages.at(-1).position,71);
  assert.equal(messages.filter(m=>m.type==='airPlayVideoStatus').length,1);
});

test('Twitch live owner reports through chat overlay, tracking and background presentation changes',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.twitch.tv/channel_one');
  emit(first,'playing');
  w.history.pushState({},'','/channel_one/?ref=example#chat');
  first.hidden=true;
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
  emit(first,'webkitcurrentplaybacktargetiswirelesschanged');
  assert.equal(messages.at(-1).type,'airPlayVideoStatus');
  first.paused=true;
  emit(first,'pause');
  assert.equal(messages.at(-1).status,'paused');
});

test('Twitch same clip ID navigation preserves current playback',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.twitch.tv/channel_one/clip/first');
  emit(first,'playing');
  w.history.pushState({},'','/channel_two/clip/first?ref=example');
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
});

test('Twitch permits fresh playback after a reused live element changes channel',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.twitch.tv/channel_one');
  emit(first,'playing');
  w.history.pushState({},'','/channel_two');
  emit(first,'loadstart');
  first.currentTime=0;
  emit(first,'playing');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
  assert.equal(messages.at(-1).position,0);
});

test('Twitch reports startup diagnostics for a sole detached-owner replacement',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.twitch.tv/channel_one');
  emit(first,'playing');
  first.remove();
  w.history.pushState({},'','/videos/123');
  second.paused=true;
  emit(second,'waiting');
  emit(second,'error');
  assert.deepEqual(messages.slice(-2).map(m=>m.status),['buffering','error']);
  second.paused=false;
  emit(second,'playing');
  assert.equal(messages.at(-1).metadata.url,w.location.href);
});

function metadataPage(t,url,session,html='') {
  const {window:w}=new JSDOM('<title>Page title</title>'+html+'<video></video>',{url,runScripts:'outside-only'});
  t.after(()=>w.close());
  const messages=[];
  w.webkit={messageHandlers:{stillfeed:{postMessage:m=>messages.push(m)}}};
  if(session) Object.defineProperty(w.navigator,'mediaSession',{value:{metadata:session},configurable:true});
  w.eval(SOURCE);
  const video=w.document.querySelector('video');
  const emit=(event='playing')=>video.dispatchEvent(new w.Event(event));
  return {w,messages,emit};
}

const priorPage='<meta property="og:title" content="Old track"><meta property="og:image" content="https://img.example/old.jpg"><meta name="author" content="Old artist">';
test('QF-160 Music does not borrow creator or artwork from the page for a partial current track',t=>{
  const {messages,emit}=metadataPage(t,'https://music.youtube.com/watch?v=new',
    {title:'New track',artist:'  ',artwork:[]},priorPage);
  emit();
  assert.equal(messages.at(-1).metadata.title,'New track');
  assert.equal(messages.at(-1).metadata.creator,'');
  assert.equal(messages.at(-1).metadata.thumbnail,'');
});

test('QF-160 Music without a session title uses page fields rather than mixing sources',t=>{
  const {messages,emit}=metadataPage(t,'https://music.youtube.com/watch?v=existing',
    {title:'   ',artist:'Unidentified artist',album:'Unidentified album',artwork:[{src:'https://img.example/wrong.jpg'}]},priorPage);
  emit();
  const meta=messages.at(-1).metadata;
  assert.deepEqual([meta.title,meta.creator,meta.thumbnail,meta.album],
    ['Old track','Old artist','https://img.example/old.jpg','']);
});

test('QF-160 Music keeps available artwork when the last artwork slot is empty',t=>{
  const {messages,emit}=metadataPage(t,'https://music.youtube.com/watch?v=new',
    {title:'New track',artwork:[{src:'https://img.example/current.jpg'},{src:''}]},priorPage);
  emit();
  assert.equal(messages.at(-1).metadata.thumbnail,'https://img.example/current.jpg');
});

test('QF-160 Music metadata fields with literal separators do not collide',t=>{
  const session={title:'Track',artist:'Artist|Live',album:'Album',artwork:[]};
  const {messages,emit}=metadataPage(t,'https://music.youtube.com/watch?v=one',session);
  emit();
  session.artist='Artist';
  session.album='Live|Album';
  emit();
  assert.equal(messages.at(-1).metadata.creator,'Artist');
  assert.equal(messages.at(-1).metadata.album,'Live|Album');
  emit();
  assert.equal(messages.at(-1).metadata,null,'unchanged metadata remains deduplicated');
});

for(const url of ['https://m.youtube.com/watch?v=one','https://music.youtube.com/watch?v=one']){
  test('QF-160 '+new URL(url).hostname+' retries metadata after a bridge send fails',t=>{
    const {w,messages,emit}=metadataPage(t,url,{title:'Track'});
    const handler=w.webkit.messageHandlers.stillfeed;
    handler.postMessage=()=>{throw Error('bridge unavailable');};
    emit();
    handler.postMessage=m=>messages.push(m);
    emit();
    assert.ok(messages.at(-1).metadata);
    emit();
    assert.equal(messages.at(-1).metadata,null);
  });
}

test('QF-160 YouTube with explicitly stale watch Open Graph identity does not publish old title or artwork',t=>{
  const {w,messages,emit}=metadataPage(t,'https://m.youtube.com/watch?v=new',null,
    '<meta property="og:url" content="https://www.youtube.com/watch?v=old">'+priorPage);
  emit();
  const old=messages.at(-1).metadata;
  assert.deepEqual([old.title,old.creator,old.thumbnail],['','','']);
  w.document.querySelector('meta[property="og:url"]').content='https://www.youtube.com/watch?v=new&feature=share';
  w.document.querySelector('meta[property="og:title"]').content='Current video';
  w.document.querySelector('meta[property="og:image"]').content='https://img.example/current.jpg';
  w.document.querySelector('meta[name="author"]').content='Current creator';
  emit();
  const current=messages.at(-1).metadata;
  assert.deepEqual([current.title,current.creator,current.thumbnail],['Current video','Current creator','https://img.example/current.jpg']);
});

test('Resume label: a lagging YouTube title or artwork is not saved under the next video',t=>{
  // Home's Resume showed one video's title and opened another after the URL changed first.
  const {w,messages,emit}=metadataPage(t,'https://m.youtube.com/watch?v=one',null,priorPage);
  emit();
  assert.deepEqual([messages.at(-1).metadata.title,messages.at(-1).metadata.thumbnail],
    ['Old track','https://img.example/old.jpg']);
  w.history.pushState({},'','/watch?v=two');
  emit();
  const lagging=messages.at(-1).metadata;
  assert.equal(lagging.url,'https://m.youtube.com/watch?v=two');
  assert.deepEqual([lagging.title,lagging.thumbnail],['',''],'the previous video still described the page');
  w.document.querySelector('meta[property="og:title"]').content='Second video';
  emit();
  const titled=messages.at(-1).metadata;
  assert.deepEqual([titled.title,titled.thumbnail],['Second video',''],'the artwork is withheld until it changes too');
  w.document.querySelector('meta[property="og:image"]').content='https://img.example/two.jpg';
  emit();
  assert.equal(messages.at(-1).metadata.thumbnail,'https://img.example/two.jpg');
  w.history.pushState({},'','/watch?v=one');
  emit();
  assert.deepEqual([messages.at(-1).metadata.title,messages.at(-1).metadata.thumbnail],['',''],
    'returning to the first video waits for its own details');
});

test('Resume label: the first described YouTube video keeps its title',t=>{
  const {messages,emit}=metadataPage(t,'https://m.youtube.com/watch?v=one',null,priorPage);
  emit();
  assert.equal(messages.at(-1).metadata.title,'Old track');
});

test('QF-160 YouTube accepts same explicit watch ID with different host and tracking parameters',t=>{
  const {messages,emit}=metadataPage(t,'https://m.youtube.com/watch?v=one&list=playlist#details',null,
    '<meta property="og:url" content="https://www.youtube.com/watch?v=one&feature=share">'+priorPage);
  emit();
  const meta=messages.at(-1).metadata;
  assert.equal(meta.title,'Old track');
  assert.equal(meta.creator,'Old artist');
  assert.equal(meta.thumbnail,'https://img.example/old.jpg');
});

for(const [name,url,next] of [
  ['Facebook watch query','https://m.facebook.com/watch?v=123','/watch?v=456'],
  ['Facebook video.php query','https://www.facebook.com/video.php?v=123','/video.php?v=456'],
  ['Instagram reel','https://www.instagram.com/reel/first/','/reel/second/'],
  ['Instagram post','https://www.instagram.com/p/first/','/p/second/'],
  ['Instagram TV','https://www.instagram.com/tv/first/','/tv/second/'],
  ['Instagram route kind','https://www.instagram.com/p/shared/','/reel/shared/'],
  ['Instagram catalog return','https://www.instagram.com/reel/first/','/']
]){
  test('QF-161 '+name+' rejects old progress until new playback',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    for(const event of ['timeupdate','waiting','pause','error','webkitcurrentplaybacktargetiswirelesschanged']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1,'old status must not be relabeled as the new content');
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
}

for(const [name,url,alias] of [
  ['Facebook canonical video alias','https://m.facebook.com/reel/123/','/watch?v=123&ref=share'],
  ['Instagram canonical reel alias','https://www.instagram.com/reel/first/','/example/reel/first/?igsh=tracking']
]){
  test('QF-161 '+name+' preserves progress for the same identity',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',alias);
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
  });
}

for(const [name,url,oldURL,currentURL] of [
  ['Facebook','https://m.facebook.com/watch?v=456','https://www.facebook.com/reel/123/','https://www.facebook.com/example/videos/456/'],
  ['Instagram','https://www.instagram.com/reel/second/','https://www.instagram.com/reel/first/','https://www.instagram.com/example/reel/second/?igsh=tracking']
]){
  test('QF-161 '+name+' does not attach descriptive fields with an explicitly different identity',t=>{
    const {w,messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+oldURL+'">'+priorPage);
    emit();
    const stale=messages.at(-1).metadata;
    assert.deepEqual([stale.title,stale.creator,stale.thumbnail],['','','']);
    w.document.querySelector('meta[property="og:url"]').content=currentURL;
    w.document.querySelector('meta[property="og:title"]').content='Current content';
    w.document.querySelector('meta[property="og:image"]').content='https://img.example/current.jpg';
    w.document.querySelector('meta[name="author"]').content='Current creator';
    emit();
    const current=messages.at(-1).metadata;
    assert.deepEqual([current.title,current.creator,current.thumbnail],['Current content','Current creator','https://img.example/current.jpg']);
  });
}

test('QF-161 Instagram rejects a hidden retained player on a new post',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.instagram.com/p/first/');
  emit(first,'playing');
  w.history.pushState({},'','/p/second/');
  second.hidden=true;
  emit(second,'playing');
  assert.equal(messages.length,1);
  second.hidden=false;
  emit(second,'playing');
  assert.equal(messages.at(-1).position,71);
});

for(const declared of ['https://www.facebook.com/reel/123/','https://www.instagram.com/','https://www.instagram.com/reel/']){
  test('QF-161 Instagram retains page fallback for unrelated or unresolved OG identity '+declared,t=>{
    const {messages,emit}=metadataPage(t,'https://www.instagram.com/reel/current/',null,
      '<meta property="og:url" content="'+declared+'">'+priorPage);
    emit();
    assert.equal(messages.at(-1).metadata.title,'Old track');
    assert.equal(messages.at(-1).metadata.creator,'Old artist');
  });
}

for(const [name,url,next] of [
  ['Reddit post','https://www.reddit.com/r/a/comments/first/title/','/r/a/comments/second/title/'],
  ['Reddit catalog return','https://www.reddit.com/r/a/comments/first/title/','/r/a/'],
  ['TikTok video','https://www.tiktok.com/@example/video/123','/@example/video/456'],
  ['TikTok video/photo kind','https://www.tiktok.com/@example/video/123','/@example/photo/123']
]){
  test('QF-162 '+name+' rejects retained playback after identity changes',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    for(const event of ['timeupdate','waiting','pause','error','webkitcurrentplaybacktargetiswirelesschanged']) emit(first,event);
    emit(second,'timeupdate');
    assert.equal(messages.length,1);
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
}

for(const [name,url,alias] of [
  ['X status alias','https://x.com/example/status/123','/i/statuses/123?ref=share'],
  ['Threads post alias','https://www.threads.com/@old/post/abc','/@new/post/abc?ref=share'],
  ['LinkedIn encoded activity alias','https://www.linkedin.com/feed/update/urn:li:activity:123/','/feed/update/urn%3Ali%3Aactivity%3A123/?ref=share'],
  ['Reddit comment route','https://www.reddit.com/r/a/comments/first/old/','/r/a/comments/first/new/commentid/?ref=share'],
  ['TikTok video alias','https://www.tiktok.com/@old/video/123','/@new/video/123?ref=share']
]){
  test('QF-162 '+name+' preserves ongoing status for the same library identity',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',alias);
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
  });
}

for(const [name,url,oldURL,currentURL] of [
  ['X','https://x.com/example/status/456','https://twitter.com/example/status/123','https://twitter.com/example/statuses/456'],
  ['Threads','https://www.threads.com/@example/post/second','https://www.threads.net/@example/post/first','https://www.threads.net/@other/post/second'],
  ['Reddit','https://www.reddit.com/r/a/comments/second/title/','https://www.reddit.com/r/a/comments/first/title/','https://redd.it/second'],
  ['TikTok','https://www.tiktok.com/@example/video/456','https://www.tiktok.com/@example/video/123','https://www.tiktok.com/@other/video/456'],
  ['LinkedIn','https://www.linkedin.com/feed/update/urn:li:activity:456/','https://www.linkedin.com/feed/update/urn:li:activity:123/','https://www.linkedin.com/feed/update/urn%3Ali%3Aactivity%3A456/']
]){
  test('QF-162 '+name+' withholds mismatched descriptive metadata until same-ID OG arrives',t=>{
    const {w,messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+oldURL+'">'+priorPage);
    emit();
    const old=messages.at(-1).metadata;
    assert.deepEqual([old.title,old.creator,old.thumbnail],['','','']);
    w.document.querySelector('meta[property="og:url"]').content=currentURL;
    w.document.querySelector('meta[property="og:title"]').content='Current content';
    w.document.querySelector('meta[property="og:image"]').content='https://img.example/current.jpg';
    w.document.querySelector('meta[name="author"]').content='Current creator';
    emit();
    const current=messages.at(-1).metadata;
    assert.deepEqual([current.title,current.creator,current.thumbnail],['Current content','Current creator','https://img.example/current.jpg']);
  });
}

for(const [name,url,next] of [
  ['Reddit','https://www.reddit.com/r/a/comments/first/title/','/r/a/comments/second/title/'],
  ['TikTok','https://www.tiktok.com/@example/video/123','/@example/video/456']
]){
  test('QF-162 '+name+' cannot acquire playback from a hidden retained element',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    second.hidden=true;
    emit(second,'playing');
    assert.equal(messages.length,1);
    second.hidden=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });
}

for (const [name,url,alias] of [
  ['Netflix watch/title alias','https://www.netflix.com/watch/123','/title/123?ref=share'],
  ['Prime detail slug','https://www.primevideo.com/detail/Old-Title/ABCDEFGHIJ','/detail/New-Title/ABCDEFGHIJ'],
  ['Prime episode alias','https://www.primevideo.com/detail/series?episodeId=episode1','/detail/other-slug?episodeId=episode1'],
  ['Prime detail/ASIN alias','https://www.amazon.com/gp/video/detail/ABCDEFGHIJ','/gp/video/detail?asin=ABCDEFGHIJ'],
  ['Disney localized alias','https://www.disneyplus.com/play/123','/en-us/play/123']
]) {
  test('QF-164 '+name+' preserves progress for the same recognized content',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',alias);
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
}

for (const [name,url,oldURL,currentURL] of [
  ['Netflix','https://www.netflix.com/watch/456','https://www.netflix.com/title/123','https://www.netflix.com/title/456'],
  ['Prime slug','https://www.primevideo.com/detail/current/ABCDEFGHIJ','https://www.primevideo.com/detail/old/KLMNOPQRST','https://www.primevideo.com/detail/alias/ABCDEFGHIJ'],
  ['Prime episode','https://www.primevideo.com/detail/series?episodeId=two','https://www.primevideo.com/detail/series?episodeId=one','https://www.primevideo.com/detail/series?episodeId=two&ref=share'],
  ['Prime regional ASIN','https://www.amazon.co.uk/gp/video/detail?asin=two','https://www.primevideo.com/detail/old?asin=one','https://www.amazon.com/gp/video/detail?asin=two'],
  ['Disney series parent','https://www.disneyplus.com/play/series-two/episode1','https://www.disneyplus.com/play/series-one/episode1','https://www.disneyplus.com/en-us/play/series-two/episode1']
]) {
  test('QF-164 '+name+' withholds mismatched descriptive metadata until it catches up',t=>{
    const {w,messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+oldURL.replaceAll('&','&amp;')+'">'+priorPage);
    emit();
    const stale=messages.at(-1).metadata;
    assert.deepEqual([stale.title,stale.creator,stale.thumbnail],['','','']);
    assert.equal(messages.at(-1).status,'playing');
    w.document.querySelector('meta[property="og:url"]').content=currentURL;
    w.document.querySelector('meta[property="og:title"]').content='Current episode';
    w.document.querySelector('meta[property="og:image"]').content='https://img.example/current.jpg';
    w.document.querySelector('meta[name="author"]').content='Current creator';
    emit();
    const current=messages.at(-1).metadata;
    assert.deepEqual([current.title,current.creator,current.thumbnail],['Current episode','Current creator','https://img.example/current.jpg']);
  });
}

test('QF-164 Prime repeated episode query cannot mask a changed ambiguous route',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.primevideo.com/detail/series?episodeId=one&episodeId=two');
  emit(first,'playing');
  w.history.pushState({},'','/detail/series?episodeId=one&episodeId=three');
  emit(first,'timeupdate');
  assert.equal(messages.length,1);
  emit(second,'playing');
  assert.equal(messages.at(-1).position,71);
});

test('QF-164 Amazon Music is not a Prime episode owner; playback continues during catalog navigation',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://music.amazon.com/tracks/one');
  emit(first,'playing');
  w.history.pushState({},'','/albums/two');
  first.currentTime=15;
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).position,15);
});

for (const [name,url,next] of [
  ['Netflix catalog','https://www.netflix.com/watch/123','/browse'],
  ['Prime catalog','https://www.primevideo.com/detail/ABCDEFGHIJ','/search'],
  ['Disney distinct parents','https://www.disneyplus.com/play/series-one/episode1','/play/series-two/episode1']
]) {
  test('QF-164 '+name+' still requires a new playback owner',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(first,'timeupdate');
    assert.equal(messages.length,1);
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });
}

for (const [name,url,declared] of [
  ['Prime music host','https://www.amazon.com/gp/video/detail?asin=one','https://music.amazon.com/detail/two'],
  ['Prime duplicate episode ID','https://www.primevideo.com/detail/series?episodeId=one','https://www.primevideo.com/detail/series?episodeId=two&episodeId=three'],
  ['Prime episode versus series','https://www.primevideo.com/detail/series?episodeId=one','https://www.primevideo.com/detail/series'],
  ['Disney play versus series','https://www.disneyplus.com/play/episode1','https://www.disneyplus.com/series/parent'],
  ['Netflix unrelated domain','https://www.netflix.com/watch/123','https://example.org/watch/456'],
  ['Netflix auth route','https://www.netflix.com/watch/123','https://www.netflix.com/login/watch/456'],
  ['Netflix unresolved ID','https://www.netflix.com/watch/123','https://www.netflix.com/watch/']
]) {
  test('QF-164 '+name+' does not establish contradictory metadata identity',t=>{
    const {messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+declared.replaceAll('&','&amp;')+'">'+priorPage);
    emit();
    assert.equal(messages.at(-1).metadata.title,'Old track');
  });
}

for (const [name,url,alias] of [
  ['Hulu watch ID','https://www.hulu.com/watch/123/old-slug','/watch/123/new-slug?ref=share'],
  ['HBO Max episode tail','https://www.hbomax.com/episode/series1/123','/en-us/episode/series1/123'],
  ['Max video tail','https://play.max.com/video/series1/123','/en-us/video/series1/123'],
  ['Paramount+ video ID','https://www.paramountplus.com/shows/old/video/123','/shows/new/video/123/slug'],
  ['Peacock full playback path','https://www.peacocktv.com/watch/playback/series1/123','/en-us/watch/playback/series1/123']
]) {
  test('QF-165 '+name+' retains progress across recognized aliases',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',alias);
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
}

for (const [name,url,next] of [
  ['Hulu kind','https://www.hulu.com/watch/123','/series/123'],
  ['HBO Max parent','https://www.hbomax.com/episode/series1/123','/episode/series2/123'],
  ['Paramount+ new video','https://www.paramountplus.com/shows/show/video/123','/shows/show/video/456'],
  ['Peacock parent','https://www.peacocktv.com/watch/playback/series1/123','/watch/playback/series2/123']
]) {
  test('QF-165 '+name+' still rejects late progress on different content',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',next);
    for(const event of ['timeupdate','waiting','pause','error']) emit(first,event);
    assert.equal(messages.length,1);
    second.hidden=true;
    emit(second,'playing');
    assert.equal(messages.length,1);
    second.hidden=false;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });
}

for (const [name,url,oldURL,currentURL] of [
  ['Hulu','https://www.hulu.com/watch/456','https://www.hulu.com/watch/123','https://www.hulu.com/watch/456/new-slug'],
  ['HBO Max','https://www.hbomax.com/episode/series2/123','https://play.max.com/episode/series1/123','https://play.max.com/episode/series2/123'],
  ['Max','https://play.max.com/video/series2/123','https://www.hbomax.com/video/series1/123','https://www.hbomax.com/en-us/video/series2/123'],
  ['Paramount+','https://www.paramountplus.com/shows/show/video/456','https://www.paramountplus.com/shows/show/video/123','https://www.paramountplus.com/shows/new-slug/video/456'],
  ['Peacock','https://www.peacocktv.com/watch/playback/series2/123','https://www.peacocktv.com/watch/playback/series1/123','https://www.peacocktv.com/en-us/watch/playback/series2/123']
]) {
  test('QF-165 '+name+' withholds unrelated metadata until the same identity arrives',t=>{
    const {w,messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+oldURL+'">'+priorPage);
    emit();
    const stale=messages.at(-1).metadata;
    assert.deepEqual([stale.title,stale.creator,stale.thumbnail],['','','']);
    assert.equal(messages.at(-1).status,'playing');
    w.document.querySelector('meta[property="og:url"]').content=currentURL;
    w.document.querySelector('meta[property="og:title"]').content='Current episode';
    w.document.querySelector('meta[property="og:image"]').content='https://img.example/current.jpg';
    w.document.querySelector('meta[name="author"]').content='Current creator';
    emit();
    const current=messages.at(-1).metadata;
    assert.deepEqual([current.title,current.creator,current.thumbnail],['Current episode','Current creator','https://img.example/current.jpg']);
  });
}

for (const [name,url,declared] of [
  ['Hulu series metadata','https://www.hulu.com/watch/123','https://www.hulu.com/series/456'],
  ['Hulu affiliate','https://www.hulu.com/watch/123','https://www.disneyplus.com/watch/456'],
  ['Max invalid parent','https://play.max.com/episode/series1/123','https://play.max.com/episode/series%2Ftwo/123'],
  ['Paramount+ CBS affiliate','https://www.paramountplus.com/video/123','https://www.cbs.com/video/456'],
  ['Peacock NBC affiliate','https://www.peacocktv.com/watch/playback/123','https://www.nbc.com/watch/playback/456'],
  ['Peacock account path','https://www.peacocktv.com/watch/playback/123','https://www.peacocktv.com/login/watch/playback/456'],
  ['HBO Max movie metadata','https://www.hbomax.com/episode/series1/123','https://www.hbomax.com/movie/456']
]) {
  test('QF-165 '+name+' is not an explicit same-kind contradiction',t=>{
    const {messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+declared+'">'+priorPage);
    emit();
    assert.equal(messages.at(-1).metadata.title,'Old track');
  });
}

test('QF-165 Peacock malformed identity still uses pathname ownership',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.peacocktv.com/watch/playback/one%2Ftwo');
  emit(first,'playing');
  w.history.pushState({},'','/watch/playback/one%2Fthree');
  emit(first,'timeupdate');
  assert.equal(messages.length,1);
  emit(second,'playing');
  assert.equal(messages.at(-1).position,71);
});

for (const [name,host,marker] of [
  ['aha','www.aha.video','episode'],
  ['ETV Win','www.etvwin.com','episodes'],
  ['Sun NXT','www.sunnxt.com','episode'],
  ['ZEE5','www.zee5.com','tv-shows']
]) {
  const base='https://'+host;
  const route='/'+marker+'/series1/123';
  test('QF-166 regional '+name+' preserves progress across localized aliases',t=>{
    const {w,first,messages,emit}=playbackPair(t,base+route);
    emit(first,'playing');
    w.history.pushState({},'','/en'+route+'?ref=share');
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
    assert.equal(messages.at(-1).metadata.url,w.location.href);
  });
  test('QF-166 regional '+name+' rejects retained playback across different parents',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,base+route);
    emit(first,'playing');
    w.history.pushState({},'',route.replace('series1','series2'));
    emit(first,'timeupdate');
    assert.equal(messages.length,1);
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });
  test('QF-166 regional '+name+' withholds stale descriptive metadata',t=>{
    const {w,messages,emit}=metadataPage(t,base+route,null,
      '<meta property="og:url" content="'+base+route.replace('series1','series2')+'">'+priorPage);
    emit();
    const stale=messages.at(-1).metadata;
    assert.deepEqual([stale.title,stale.creator,stale.thumbnail],['','','']);
    assert.equal(messages.at(-1).status,'playing');
    w.document.querySelector('meta[property="og:url"]').content=base+'/en'+route;
    w.document.querySelector('meta[property="og:title"]').content='Current episode';
    emit();
    assert.equal(messages.at(-1).metadata.title,'Current episode');
  });
}

for (const [name,base,route,other] of [
  ['Apple TV','https://tv.apple.com','/episode/series1/123','/episode/series2/123'],
  ['Crunchyroll','https://www.crunchyroll.com','/watch/123/title','/watch/456/title'],
  ['Tubi','https://tubitv.com','/movies/123/title','/movies/456/title'],
  ['Pluto TV','https://pluto.tv','/live-tv/channel1','/live-tv/channel2'],
  ['Twitch','https://www.twitch.tv','/videos/123','/videos/456']
]) {
  test('QF-167 streaming '+name+' withholds contradictory same-kind metadata',t=>{
    const {w,messages,emit}=metadataPage(t,base+route,null,
      '<meta property="og:url" content="'+base+other+'">'+priorPage);
    emit();
    const stale=messages.at(-1).metadata;
    assert.deepEqual([stale.title,stale.creator,stale.thumbnail],['','','']);
    assert.equal(messages.at(-1).status,'playing');
    w.document.querySelector('meta[property="og:url"]').content=base+route;
    w.document.querySelector('meta[property="og:title"]').content='Current content';
    emit();
    assert.equal(messages.at(-1).metadata.title,'Current content');
  });
}
for (const [name,url,alias] of [
  ['Apple TV','https://tv.apple.com/episode/series1/123','/us/episode/series1/123'],
  ['Crunchyroll','https://www.crunchyroll.com/watch/123/old','/watch/123/new'],
  ['Twitch VOD','https://www.twitch.tv/videos/123','/videos/123?ref=share']
]) {
  test('QF-167 streaming '+name+' preserves progress across aliases',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.history.pushState({},'',alias);
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
  });
}

for (const [name,url,declared] of [
  ['YouTube credentialed OG','https://m.youtube.com/watch?v=123','https://example:placeholder@www.youtube.com/watch?v=456'],
  ['YouTube nonstandard port','https://m.youtube.com/watch?v=123','https://www.youtube.com:8443/watch?v=456'],
  ['YouTube authentication host','https://m.youtube.com/watch?v=123','https://accounts.youtube.com/watch?v=456'],
  ['YouTube sensitive query','https://m.youtube.com/watch?v=123','https://www.youtube.com/watch?v=456&token=fixture'],
  ['Music cross-provider reference','https://music.youtube.com/watch?v=123','https://www.youtube.com/watch?v=456'],
  ['YouTube cross-provider reference','https://m.youtube.com/watch?v=123','https://music.youtube.com/watch?v=456'],
  ['Facebook auth path','https://m.facebook.com/watch?v=123','https://www.facebook.com/login/reel/456/'],
  ['Instagram auth host','https://www.instagram.com/reel/123','https://accounts.instagram.com/reel/456'],
  ['X sensitive query','https://x.com/example/status/123','https://x.com/example/status/456?access_token=fixture'],
  ['Threads encoded auth path','https://www.threads.com/@example/post/123','https://www.threads.net/%61uth/@example/post/456'],
  ['Reddit callback route','https://www.reddit.com/r/example/comments/123/title','https://www.reddit.com/callback/r/example/comments/456/title'],
  ['TikTok sensitive query','https://www.tiktok.com/@example/video/123','https://www.tiktok.com/@example/video/456?code=fixture'],
  ['LinkedIn sign-in route','https://www.linkedin.com/feed/update/urn:li:activity:123','https://www.linkedin.com/sign-in/feed/update/urn:li:activity:456']
]) {
  test('QF-221 '+name+' is not independent content identity evidence',t=>{
    const {messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+declared.replaceAll('&','&amp;')+'">'+priorPage);
    emit();
    const meta=messages.at(-1).metadata;
    assert.deepEqual([meta.title,meta.creator,meta.thumbnail],['Old track','Old artist','https://img.example/old.jpg']);
  });
}

for (const [name,url,declared] of [
  ['YouTube','https://m.youtube.com/watch?v=123','https://www.youtube.com/watch?v=456'],
  ['YouTube Music without session title','https://music.youtube.com/watch?v=123','https://music.youtube.com/watch?v=456'],
  ['Facebook','https://m.facebook.com/watch?v=123','https://www.facebook.com/reel/456'],
  ['X','https://x.com/example/status/123','https://twitter.com/example/status/456'],
  ['Netflix','https://www.netflix.com/watch/123','https://www.netflix.com/title/456'],
  ['ZEE5','https://www.zee5.com/tv-shows/series1/123','https://www.zee5.com/tv-shows/series2/123'],
  ['Twitch','https://www.twitch.tv/videos/123','https://www.twitch.tv/videos/456']
]) {
  test('QF-221 '+name+' still rejects a definite secure same-provider mismatch',t=>{
    const {messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+declared+'">'+priorPage);
    emit();
    assert.deepEqual([messages.at(-1).metadata.title,messages.at(-1).metadata.creator,messages.at(-1).metadata.thumbnail],['','','']);
  });
}

for (const declared of [
  'https:///www.netflix.com/title/456',
  'https:////www.netflix.com/title/456',
  '/title/456',
  '//www.netflix.com/title/456',
  'http://www.netflix.com/title/456'
]) {
  test('QF-221 Netflix ignores malformed or non-explicit secure OG '+declared,t=>{
    const {messages,emit}=metadataPage(t,'https://www.netflix.com/watch/123',null,
      '<meta property="og:url" content="'+declared+'">'+priorPage);
    emit();
    assert.equal(messages.at(-1).metadata.title,'Old track');
  });
}

for(const provider of require('../../QuietFeed/Filtering/rules.json').platforms){
  test('QF-226 '+provider.id+' rejects ambiguous startup failure events before playback ownership',t=>{
    const {first,second,messages,emit}=playbackPair(t,provider.base_url);
    first.hidden=true;
    first.paused=true;
    for(const event of ['waiting','stalled','error']) emit(first,event);
    emit(second,'waiting');
    assert.equal(messages.length,0,'no selected media owner yet');
    emit(second,'playing');
    emit(first,'error');
    emit(second,'waiting');
    Object.defineProperty(second,'error',{value:{code:2,get message(){assert.fail('private error message read');}}});
    emit(second,'error');
    assert.deepEqual(messages.map(m=>m.status),['playing','buffering','error']);
    assert.equal(messages.at(-1).errorCode,2);
  });
}
for(const [name,url,marker] of [
  ['Spotify preview','https://open.spotify.com/','data-preview'],
  ['Facebook preview','https://m.facebook.com/','data-preview'],
  ['YouTube ad','https://m.youtube.com/watch?v=abc','ad-showing'],
  ['Prime ad','https://www.primevideo.com/detail/abc','ad-interrupting']
]){
  test('QF-226 '+name+' cannot publish programme failure diagnostics',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    second.remove();
    const wrapper=w.document.createElement('div');
    first.replaceWith(wrapper);
    wrapper.append(first);
    emit(first,'playing');
    if(marker==='data-preview') wrapper.dataset.preview='true';
    else wrapper.classList.add(marker);
    const count=messages.length;
    for(const event of ['waiting','stalled','error']) emit(first,event);
    if(name==='Spotify preview') {
      // Recycling the owner clears its AirPlay state, not a programme failure.
      assert.deepEqual(messages.slice(count).map(m=>[m.type,m.available,m.routed]),
        [['airPlayVideoStatus',false,false]]);
    } else assert.equal(messages.length,count);
    wrapper.removeAttribute('data-preview');
    wrapper.className='';
    emit(first,'waiting');
    assert.equal(messages.at(-1).status,'buffering');
  });
}
test('QF-226 valid pinned startup owner and sole hidden startup preserve diagnostics',t=>{
  const {w,first,second,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc};
  emit(first,'waiting');
  assert.equal(messages.at(-1).status,'buffering');
  delete w.__quietFeedMiniVideo;
  first.remove();
  second.hidden=true;
  emit(second,'waiting');
  emit(second,'error');
  assert.deepEqual(messages.slice(-2).map(m=>[m.status,m.position]),[['buffering',71],['error',71]]);
});
for(const [code,expected] of [[1,1],[2,2],[3,3],[4,4],[0,0],[5,0],[2.5,0],['2',0],['private value',0],[null,0]]){
  test('QF-226 media error code '+String(code)+' is constrained to the standard code set',t=>{
    const {first,second,messages,emit}=playbackPair(t,'https://m.youtube.com/watch?v=abc');
    second.remove();
    Object.defineProperty(first,'error',{value:{code,get message(){assert.fail('private error text read');}}});
    emit(first,'error');
    assert.equal(messages.at(-1).errorCode,expected);
    assert.ok(!JSON.stringify(messages).includes('private value'));
  });
}
test('QF-226 late progress and buffering cannot mask an explicit owner error',t=>{
  const {first,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  emit(first,'playing');
  Object.defineProperty(first,'error',{value:{code:3},writable:true});
  emit(first,'error');
  const count=messages.length;
  emit(first,'timeupdate');
  first.paused=true;
  emit(first,'timeupdate');
  emit(first,'waiting');
  emit(first,'stalled');
  assert.equal(messages.length,count);
  first.error=null;
  first.paused=false;
  emit(first,'playing');
  assert.equal(messages.at(-1).status,'playing');
});
test('QF-226 ended owner cannot be reported as buffering by delayed events',t=>{
  const {first,messages,emit}=playbackPair(t,'https://www.twitch.tv/example');
  emit(first,'playing');
  Object.defineProperty(first,'ended',{value:true});
  emit(first,'ended');
  const count=messages.length;
  emit(first,'waiting');
  emit(first,'stalled');
  assert.equal(messages.length,count);
});

for(const provider of require('../../QuietFeed/Filtering/rules.json').platforms){
  test('QF-227 '+provider.id+' reports final owner position once as stopped playback',t=>{
    const {first,second,messages,emit}=playbackPair(t,provider.base_url);
    Object.defineProperty(first,'ended',{value:false,writable:true});
    Object.defineProperty(first,'duration',{value:90});
    emit(first,'playing');
    emit(first,'timeupdate');
    first.currentTime=89.75;
    first.ended=true;
    // Some media implementations still report paused=false at end, and the
    // final timeupdate may arrive within the ordinary 5-second throttle.
    emit(first,'timeupdate');
    emit(first,'pause');
    emit(first,'ended');
    const statuses=messages.filter(m=>m.type==='playbackStatus');
    assert.deepEqual(statuses.slice(-1).map(m=>[m.status,m.position,m.duration,m.paused]),[['paused',89.75,90,true]]);
    assert.equal(statuses.length,3,'completion is not throttled or duplicated');
    assert.equal(messages.at(-1).type,'airPlayVideoStatus');
    assert.equal(messages.at(-1).routed,false);
    first.ended=false;
    first.currentTime=0;
    emit(first,'playing');
    first.currentTime=1;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,1,'replay has a fresh progress interval');
    assert.equal(messages.at(-1).paused,false);
    first.ended=true;
    first.currentTime=89.75;
    emit(first,'ended');
    assert.equal(messages.filter(m=>m.type==='playbackStatus').at(-1).position,89.75);
    assert.equal(messages.filter(m=>m.type==='playbackStatus').at(-1).paused,true);
    second.currentTime=70;
    Object.defineProperty(second,'ended',{value:true});
    const count=messages.length;
    emit(second,'ended');
    emit(second,'timeupdate');
    assert.equal(messages.length,count,'unowned completion cannot overwrite history');
  });
}
test('QF-227 ended event alone reports actual position even without prior final timeupdate',t=>{
  const {first,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  emit(first,'playing');
  first.currentTime=42;
  Object.defineProperty(first,'duration',{value:100});
  Object.defineProperty(first,'ended',{value:true});
  emit(first,'ended');
  const status=messages.filter(m=>m.type==='playbackStatus').at(-1);
  assert.deepEqual([status.status,status.position,status.duration,status.paused],['paused',42,100,true]);
});
test('QF-227 stale route completion cannot write final history on the next episode',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  emit(first,'playing');
  w.history.pushState({},'','/watch/456');
  first.currentTime=99;
  Object.defineProperty(first,'ended',{value:true});
  emit(first,'timeupdate');
  emit(first,'pause');
  emit(first,'ended');
  assert.equal(messages.filter(m=>m.type==='playbackStatus').length,1);
});
test('QF-227 unowned, marked or invalid completion never publishes false history',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://m.youtube.com/watch?v=abc');
  second.remove();
  Object.defineProperty(first,'ended',{value:true,writable:true});
  emit(first,'ended');
  emit(first,'timeupdate');
  assert.equal(messages.length,0);
  first.ended=false;
  emit(first,'playing');
  first.ended=true;
  first.dataset.preview='true';
  const count=messages.filter(m=>m.type==='playbackStatus').length;
  emit(first,'ended');
  emit(first,'timeupdate');
  emit(first,'pause');
  assert.equal(messages.filter(m=>m.type==='playbackStatus').length,count);
});
test('QF-227 completion retries after failed delivery and resets after same-element reload',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.netflix.com/watch/123');
  Object.defineProperty(first,'ended',{value:false,writable:true});
  emit(first,'playing');
  first.ended=true;
  first.currentTime=60;
  let refused=false;
  w.webkit.messageHandlers.stillfeed.postMessage=m=>{
    if(m.type==='playbackStatus' && !refused){refused=true;throw new Error('transient delivery failure');}
    messages.push(m);
  };
  emit(first,'ended');
  assert.equal(messages.filter(m=>m.type==='playbackStatus').length,1);
  emit(first,'timeupdate');
  assert.equal(messages.filter(m=>m.type==='playbackStatus').at(-1).position,60);
  emit(first,'loadstart');
  first.ended=false;
  first.currentTime=0;
  emit(first,'playing');
  first.ended=true;
  first.currentTime=60;
  emit(first,'ended');
  const terminal=messages.filter(m=>m.type==='playbackStatus' && m.status==='paused');
  assert.equal(terminal.length,2);
  assert.ok(terminal.every(m=>m.position===60 && m.paused===true));
});

for(const [name,url,og] of [
  ['Shorts','https://m.youtube.com/shorts/new','https://www.youtube.com/watch?v=old'],
  ['live','https://www.youtube.com/live/new','https://youtu.be/old'],
  ['embed','https://www.youtube.com/embed/new','https://www.youtube.com/shorts/old'],
  ['watch with short-link OG','https://m.youtube.com/watch?v=new','https://youtu.be/old'],
  ['music embed','https://music.youtube.com/embed/new','https://music.youtube.com/watch?v=old']
]){
  test('QF-228 '+name+' with contradictory explicit video identity withholds stale descriptions',t=>{
    const {messages,emit}=metadataPage(t,url,null,'<meta property="og:url" content="'+og+'">'+priorPage);
    emit();
    const meta=messages.at(-1).metadata;
    assert.deepEqual([meta.title,meta.creator,meta.thumbnail],['','','']);
  });
}
for(const [name,url,og] of [
  ['same video alias','https://m.youtube.com/shorts/one','https://youtu.be/one?si=tracking'],
  ['same live alias','https://m.youtube.com/live/one','https://www.youtube.com/watch?v=one'],
  ['cross-provider short-link','https://music.youtube.com/watch?v=one','https://youtu.be/other'],
  ['sensitive short-link','https://m.youtube.com/shorts/one','https://youtu.be/other?token=fixture'],
  ['malformed encoded ID','https://m.youtube.com/shorts/one','https://www.youtube.com/embed/bad%2Fid']
]){
  test('QF-228 '+name+' is not contradictory identity evidence',t=>{
    const {messages,emit}=metadataPage(t,url,null,'<meta property="og:url" content="'+og+'">'+priorPage);
    emit();
    const meta=messages.at(-1).metadata;
    assert.equal(meta.title,'Old track');
    assert.equal(meta.creator,'Old artist');
  });
}
for(const [name,url,next] of [
  ['YouTube watch','https://m.youtube.com/watch?v=first','/watch?v=second'],
  ['YouTube Shorts','https://m.youtube.com/shorts/first','/shorts/second'],
  ['YouTube live','https://www.youtube.com/live/first','/watch?v=second'],
  ['YouTube Music','https://music.youtube.com/watch?v=first','/watch?v=second']
]){
  test('QF-228 '+name+' does not attribute a retained previous video completion to a different recognized ID',t=>{
    const {w,first,messages,emit}=playbackPair(t,url);
    Object.defineProperty(first,'ended',{value:false,writable:true});
    emit(first,'playing');
    w.history.pushState({},'',next);
    // Continuous progress is an existing provider behavior, not proof that the
    // retained element's previous completion belongs to the new URL.
    emit(first,'timeupdate');
    const count=messages.filter(m=>m.type==='playbackStatus').length;
    first.currentTime=99;
    first.ended=true;
    emit(first,'timeupdate');
    emit(first,'pause');
    emit(first,'ended');
    assert.equal(messages.filter(m=>m.type==='playbackStatus').length,count);
    first.ended=false;
    first.currentTime=0;
    emit(first,'playing');
    first.ended=true;
    first.currentTime=42;
    emit(first,'ended');
    const final=messages.filter(m=>m.type==='playbackStatus').at(-1);
    assert.deepEqual([final.status,final.position,final.paused],['paused',42,true]);
  });
}
test('QF-228 same-ID alias and tracking changes preserve a confirmed terminal position',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://m.youtube.com/watch?v=one');
  emit(first,'playing');
  w.history.pushState({},'','/shorts/one?feature=share');
  first.currentTime=35;
  Object.defineProperty(first,'ended',{value:true});
  emit(first,'ended');
  assert.equal(messages.filter(m=>m.type==='playbackStatus').at(-1).position,35);
});

for (const [name,url,oldURL,currentURL] of [
  ['Spotify track','https://open.spotify.com/track/two','https://open.spotify.com/track/one','https://open.spotify.com/intl-de/track/two?si=share'],
  ['Spotify episode','https://open.spotify.com/episode/two','https://open.spotify.com/episode/one','https://open.spotify.com/episode/two'],
  ['Pandora parent path','https://www.pandora.com/artist/two/track/song','https://www.pandora.com/artist/one/track/song','https://pandora.com/artist/two/track/song'],
  ['Amazon Music track ASIN','https://music.amazon.com/albums/album?trackAsin=two','https://music.amazon.com/albums/album?trackAsin=one','https://music.amazon.com/tracks/two']
]) {
  test('QF-229 '+name+' rejects contradictory catalog descriptions without stopping progress',t=>{
    const {w,messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+oldURL+'">'+priorPage);
    emit();
    const stale=messages.at(-1).metadata;
    assert.deepEqual([stale.title,stale.creator,stale.thumbnail],['','','']);
    assert.equal(messages.at(-1).status,'playing');
    w.document.querySelector('meta[property="og:url"]').content=currentURL;
    w.document.querySelector('meta[property="og:title"]').content='Current catalog page';
    emit();
    assert.equal(messages.at(-1).metadata.title,'Current catalog page');
  });
}

for (const [name,url,declared] of [
  ['Spotify album versus track','https://open.spotify.com/track/two','https://open.spotify.com/album/one'],
  ['Spotify foreign host','https://open.spotify.com/track/two','https://example.org/track/one'],
  ['Spotify credentials','https://open.spotify.com/track/two','https://user@open.spotify.com/track/one'],
  ['Pandora invalid part','https://pandora.com/artist/two','https://pandora.com/artist/one%20two'],
  ['Amazon Music repeated ASIN','https://music.amazon.com/tracks/two','https://music.amazon.com/albums/album?trackAsin=one&trackAsin=three'],
  ['Amazon Music album versus track','https://music.amazon.com/tracks/two','https://music.amazon.com/albums/one'],
  ['Amazon Music same ASIN','https://music.amazon.com/tracks/two','https://music.amazon.com/albums/album?trackAsin=two']
]) {
  test('QF-229 '+name+' is not contradictory metadata evidence',t=>{
    const {messages,emit}=metadataPage(t,url,null,
      '<meta property="og:url" content="'+declared.replaceAll('&','&amp;')+'">'+priorPage);
    emit();
    assert.equal(messages.at(-1).metadata.title,'Old track');
  });
}

for(const [name,url,next] of [
  ['Spotify','https://open.spotify.com/track/one','/album/two'],
  ['Pandora','https://www.pandora.com/artist/one','/artist/two'],
  ['Amazon Music','https://music.amazon.com/tracks/one','/albums/two']
]){
  test('QF-229 '+name+' marked preview cannot displace continuous music playback',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    second.dataset.preview='true';
    emit(second,'playing');
    assert.equal(messages.length,0);
    emit(first,'playing');
    w.history.pushState({},'',next);
    emit(second,'playing');
    emit(second,'timeupdate');
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.deepEqual(messages.map(m=>m.position),[14,15]);
    // An unmarked real player can still take over.
    delete second.dataset.preview;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });
}

for(const [name,url] of [
  ['Spotify','https://open.spotify.com/track/one'],
  ['Pandora','https://www.pandora.com/artist/one'],
  ['Amazon Music','https://music.amazon.com/tracks/one']
]){
  test('QF-229 '+name+' recycled preview releases even a stale mini-player pin',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,url);
    emit(first,'playing');
    w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc};
    first.dataset.testid='preview';
    emit(second,'playing');
    emit(first,'timeupdate');
    assert.deepEqual(messages.filter(m=>m.type==='playbackStatus').map(m=>m.position),[14,71]);
    assert.equal(messages.filter(m=>m.type==='airPlayVideoStatus').some(m=>!m.available&&!m.routed),true);
  });
}

const streaming232=['aha','etv_win','sun_nxt','zee5','apple_tv','crunchyroll','tubi','pluto_tv','twitch'];
for(const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if(!streaming232.includes(id)) continue;
  test('QF-232 '+id+' rejects a new ARIA-hidden player without stopping the retained owner',t=>{
    const {w,first,second,messages,emit}=playbackPair(t,base_url);
    const wrapper=w.document.createElement('div');
    wrapper.setAttribute('aria-hidden','true');
    second.replaceWith(wrapper);
    wrapper.append(second);
    first.pause=second.pause=()=>assert.fail('must not pause provider media');
    first.play=second.play=()=>assert.fail('must not start provider media');
    // At startup an explicitly hidden competitor is not an owner.
    emit(second,'playing');
    assert.equal(messages.length,0);
    emit(first,'playing');
    emit(second,'playing');
    emit(second,'timeupdate');
    assert.deepEqual(messages.map(m=>m.position),[14]);
    first.paused=true;
    emit(second,'timeupdate');
    assert.deepEqual(messages.map(m=>m.position),[14]);
    first.paused=false;
    // Existing owners can keep reporting from hidden presentation.
    first.setAttribute('aria-hidden','true');
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
    wrapper.setAttribute('aria-hidden','false');
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });

  test('QF-232 '+id+' keeps explicit failure until the player actually recovers',t=>{
    const {first,second,messages,emit}=playbackPair(t,base_url);
    emit(first,'playing');
    Object.defineProperty(first,'error',{value:{code:3},writable:true});
    emit(first,'error');
    const count=messages.length;
    first.paused=true;
    emit(first,'pause');
    emit(first,'timeupdate');
    first.paused=false;
    emit(first,'playing');
    emit(first,'waiting');
    assert.equal(messages.length,count);
    assert.equal(messages.at(-1).status,'error');
    first.error=null;
    emit(first,'playing');
    assert.equal(messages.at(-1).status,'playing');
    // Delayed playing on a second failed element cannot seize ownership.
    Object.defineProperty(second,'error',{value:{code:2},writable:true});
    emit(second,'playing');
    assert.equal(messages.at(-1).position,14);
    first.currentTime=15;
    emit(first,'timeupdate');
    assert.equal(messages.at(-1).position,15);
    second.error=null;
    emit(second,'playing');
    assert.equal(messages.at(-1).position,71);
  });
}

test('QF-232 streaming startup preserves sole ARIA-hidden audio/video reporting',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://www.twitch.tv/channel');
  second.remove();
  first.setAttribute('aria-hidden','true');
  emit(first,'playing');
  assert.equal(messages.at(-1).status,'playing');
});

test('QF-232 valid pinned owner preserves ARIA-hidden presentation',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://pluto.tv/us/live-tv/channel');
  first.setAttribute('aria-hidden','true');
  w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc};
  emit(first,'playing');
  assert.equal(messages.at(-1).position,14);
});

test('QF-232 social post competitor respects explicit ARIA hiding without changing controls',t=>{
  const {first,second,messages,emit}=playbackPair(t,'https://www.instagram.com/reel/abc/');
  emit(first,'playing');
  second.setAttribute('aria-hidden','true');
  emit(second,'playing');
  assert.equal(messages.length,1);
  second.removeAttribute('aria-hidden');
  emit(second,'playing');
  assert.equal(messages.at(-1).position,71);
});

test('QF-232 a pinned player cannot mask its explicit failure with late transport events',t=>{
  const {w,first,messages,emit}=playbackPair(t,'https://www.crunchyroll.com/watch/episode');
  w.__quietFeedMiniVideo={element:new w.WeakRef(first),url:w.location.href,source:first.currentSrc};
  emit(first,'playing');
  Object.defineProperty(first,'error',{value:{code:2},writable:true});
  emit(first,'error');
  const count=messages.length;
  emit(first,'playing');
  emit(first,'pause');
  assert.equal(messages.length,count);
  first.error=null;
  emit(first,'playing');
  assert.equal(messages.at(-1).status,'playing');
});

test('Shorts swipe rejects old progress, pause and buffering until fresh playback', t => {
  const {w, first, second, messages, emit} = playbackPair(t, 'https://m.youtube.com/shorts/first');
  const states = () => messages.filter(m => m.type === 'playbackStatus');
  emit(first, 'playing');
  w.history.pushState({}, '', '/shorts/second');
  for (const event of ['timeupdate', 'pause', 'waiting', 'stalled']) emit(first, event);
  assert.equal(states().length, 1);
  first.setAttribute('aria-hidden', 'true');
  emit(second, 'playing');
  emit(first, 'playing');
  emit(first, 'pause');
  assert.deepEqual(states().map(m => m.position), [14, 71]);
  emit(second, 'pause');
  assert.equal(states().at(-1).status, 'paused');
});

test('Shorts reused player reports new clip immediately even at the same duration', t => {
  const {w, first, messages, emit} = playbackPair(t, 'https://m.youtube.com/shorts/first');
  Object.defineProperty(first, 'ended', {value:false, writable:true});
  for (const clip of ['first', 'second']) {
    w.history.replaceState({}, '', '/shorts/' + clip);
    first.ended = false;
    first.currentTime = 0;
    emit(first, 'playing');
    first.currentTime = 1;
    emit(first, 'timeupdate');
    first.currentTime = 10;
    first.ended = true;
    emit(first, 'ended');
  }
  assert.deepEqual(messages.filter(m => m.type === 'playbackStatus').map(m => m.position), [0,1,10,0,1,10]);
});

for (const change of ['route', 'source', 'hidden', 'other playing', 'pagehide', 'before exit', 'unchanged']) {
  test('Shorts fullscreen exit checks the original clip on late pause — ' + change, t => {
    const {w, first, second, emit} = playbackPair(t, 'https://m.youtube.com/shorts/first');
    w.eval(bundledScript('YoutubePresentation'));
    let plays = 0;
    first.play = () => { plays++; return Promise.resolve(); };
    second.paused = true;
    Object.defineProperty(first, 'currentSrc', {value:'blob:first', writable:true});
    emit(first, 'webkitbeginfullscreen');
    if (change === 'before exit') w.history.pushState({}, '', '/shorts/second');
    emit(first, 'webkitendfullscreen');
    if (change === 'route') w.history.pushState({}, '', '/shorts/second');
    if (change === 'source') first.currentSrc = 'blob:second';
    if (change === 'hidden') first.hidden = true;
    if (change === 'other playing') second.paused = false;
    if (change === 'pagehide') w.dispatchEvent(new w.Event('pagehide'));
    first.paused = true;
    emit(first, 'pause');
    assert.equal(plays, change === 'unchanged' ? 1 : 0);
  });
}

for (const reason of ['eligible','wrong token','navigation','source','ad','other player','hidden','no start','denied']) {
  test('repeat one checks completed media and consumes its token once — '+reason, async t=>{
    const {w,first,second,finish}=queueFixture(t);
    const token=finish();
    Object.defineProperty(w.document,'hidden',{value:reason==='hidden'});
    Object.defineProperty(first,'seekable',{value:{length:1,start:()=>reason==='no start'?5:0,end:()=>90}});
    let calls=0;
    first.play=async()=>{ calls++; if(reason==='denied') throw Error('declined'); };
    if(reason==='navigation') w.history.pushState({},'','/watch?v=other');
    if(reason==='source') first.currentSrc='blob:next';
    if(reason==='ad') first.parentElement.className='ad-showing';
    if(reason==='other player') second.paused=false;
    const id=reason==='wrong token'?'stale':token;
    assert.equal(await w.__quietfeedReplayEnded(id),reason==='eligible');
    assert.equal(await w.__quietfeedReplayEnded(id),false);
    const attempted=['eligible','denied'].includes(reason);
    assert.equal(calls,attempted?1:0);
    assert.equal(first.currentTime,attempted?0:90);
  });
}

test('retained YouTube sheets allow completion, but an opened sheet stops advancement', t=>{
  const {w,finish}=queueFixture(t);
  const sheet=w.document.createElement('bottom-sheet-container');
  sheet.setAttribute('aria-modal','true');
  sheet.setAttribute('aria-hidden','true');
  w.document.body.appendChild(sheet);
  const token=finish();
  assert.ok(token);
  assert.equal(w.__quietfeedQueueReady(token),true);
  sheet.setAttribute('aria-hidden','false');
  assert.equal(w.__quietfeedQueueReady(token),false);
});

test('a visible YouTube sheet still prevents queue completion alongside a hidden one', t=>{
  const {w,finish}=queueFixture(t);
  w.document.body.insertAdjacentHTML('beforeend',
    '<div hidden><div aria-modal="true"></div></div><div aria-modal="true"></div>');
  assert.equal(finish(),undefined);
});

function fullscreenQueueFixture(t) {
  const p=queueFixture(t), {w,first}=p;
  first.parentElement.className='html5-video-player';
  Object.defineProperty(w.document,'hidden',{value:false,configurable:true});
  w.__qfInWindowVideo=true;
  w.eval(bundledScript('InWindowFullscreen'));
  return {...p,api:w.__quietfeedInWindowFullscreen};
}

test('in-window queue accepts its ended player and invalidates on fullscreen exit and reentry',t=>{
  const {w,api,finish}=fullscreenQueueFixture(t);
  assert.equal(api.enter(),true);
  const token=finish();
  assert.ok(token);
  assert.equal(w.__quietfeedQueueReady(token),true);
  api.exit();
  api.enter();
  assert.equal(w.__quietfeedQueueReady(token),false);
});

test('unrelated fullscreen never advances the queue',async t=>{
  const {w,second,finish}=fullscreenQueueFixture(t);
  const other=w.document.createElement('section');
  w.document.body.appendChild(other);
  other.appendChild(second);
  await other.requestFullscreen();
  assert.equal(finish(),undefined);
});

for (const reason of ['playing','paused','modal','ad','stale page','PiP','competing media','hidden','ambiguous']) {
  test('queued fullscreen restoration checks the new playing owner — '+reason,t=>{
    const {w,first,second,api}=fullscreenQueueFixture(t);
    const page=w.location.href;
    let plays=0;
    first.play=()=>{ plays++; };
    if(reason==='paused') first.paused=true;
    if(reason==='modal') w.document.body.insertAdjacentHTML('beforeend','<dialog open></dialog>');
    if(reason==='ad') first.parentElement.classList.add('ad-showing');
    if(reason==='stale page') w.history.pushState({},'', '/watch?v=another');
    if(reason==='PiP') w.document.pictureInPictureElement=first;
    if(reason==='competing media') second.paused=false;
    if(reason==='hidden') Object.defineProperty(w.document,'hidden',{value:true});
    if(reason==='ambiguous') first.parentElement.appendChild(second);
    assert.equal(w.__quietfeedRestoreQueueFullscreen(page),reason==='playing');
    assert.equal(api.ownsQueueVideo(first),reason==='playing');
    assert.equal(w.__quietfeedRestoreQueueFullscreen(page),false);
    assert.equal(plays,0);
  });
}

for (const change of ['manual exit','restored then exited','PiP round trip','pagehide','background','source replaced','native exit']) {
  test('late queue restore respects a changed presentation — '+change,t=>{
    const {w,first,api,emit}=fullscreenQueueFixture(t);
    const page=w.location.href;
    if (change==='manual exit') { assert.equal(api.enter(),true); api.exit(); }
    if (change==='restored then exited') {
      assert.equal(w.__quietfeedRestoreQueueFullscreen(page),true);
      api.exit();
    }
    if (change==='PiP round trip') {
      emit(first,'enterpictureinpicture');
      emit(first,'leavepictureinpicture');
    }
    if (change==='pagehide') w.dispatchEvent(new w.Event('pagehide'));
    if (change==='background') {
      Object.defineProperty(w.document,'hidden',{value:true,configurable:true});
      w.document.dispatchEvent(new w.Event('visibilitychange'));
      Object.defineProperty(w.document,'hidden',{value:false});
    }
    if (change==='source replaced') first.currentSrc='blob:replacement';
    if (change==='native exit') emit(first,'webkitendfullscreen');
    assert.equal(w.__quietfeedRestoreQueueFullscreen(page),false);
    assert.equal(api.ownsQueueVideo(first),false);
  });
}

test('PiP during a fullscreen countdown revokes the old token even after returning',async t=>{
  const {w,first,api,finish,emit}=fullscreenQueueFixture(t);
  api.enter();
  const token=finish();
  assert.ok(token);
  emit(first,'enterpictureinpicture');
  emit(first,'leavepictureinpicture');
  assert.equal(w.__quietfeedQueueReady(token),false);
  assert.equal(await w.__quietfeedReplayEnded(token),false);
});

for (const stage of ['progress','pre-roll','no source','another player','preview']) {
  test('queued fullscreen waits for the main playing event after '+stage,t=>{
    const {w,first,second,emit,messages,api}=fullscreenQueueFixture(t);
    messages.length=0;
    if(stage==='pre-roll') first.parentElement.classList.add('ad-showing');
    if(stage==='no source') first.currentSrc='';
    if(stage==='another player') second.paused=false;
    if(stage==='preview') first.dataset.preview='true';
    emit(first,stage==='progress'?'timeupdate':'playing');
    assert.equal(messages.some(m=>m.queueFullscreenReady),false);
    first.parentElement.classList.remove('ad-showing');
    second.paused=true;
    delete first.dataset.preview;
    first.currentSrc='blob:programme';
    emit(first,'playing');
    const ready=messages.filter(m=>m.queueFullscreenReady===true);
    assert.equal(ready.length,1);
    assert.equal(JSON.stringify(ready).includes('blob:programme'),false);
    assert.equal(w.__quietfeedRestoreQueueFullscreen(w.location.href),true);
    assert.equal(api.ownsQueueVideo(first),true);
  });
}

for (const reason of ['source swap','reload','pre-roll','preview']) {
  test('an ended event needs matching programme playback before countdown — '+reason,t=>{
    const {first,emit,finish}=queueFixture(t);
    if(reason==='source swap') first.currentSrc='blob:replacement';
    if(reason==='reload') emit(first,'loadstart');
    if(reason==='pre-roll') first.parentElement.classList.add('ad-showing');
    if(reason==='preview') first.dataset.preview='true';
    if(reason==='pre-roll'||reason==='preview') emit(first,'playing');
    first.parentElement.classList.remove('ad-showing');
    delete first.dataset.preview;
    assert.equal(finish(),undefined);
    first.ended=false;
    first.currentTime=1;
    emit(first,'playing');
    assert.ok(finish());
  });
}

test('a secondary embedded player cannot request fullscreen or start the main queue',t=>{
  const {first,emit,finish,messages}=fullscreenQueueFixture(t);
  first.parentElement.removeAttribute('id');
  messages.length=0;
  emit(first,'playing');
  assert.equal(messages.some(m=>m.queueFullscreenReady),false);
  assert.equal(finish(),undefined);
});

function queuePreRollFixture(t) {
  const p=playbackPair(t,'https://m.youtube.com/watch?v=abc');
  const {w,first,second}=p;
  const player=w.document.body.appendChild(w.document.createElement('div'));
  player.id='movie_player';
  player.className='ad-showing';
  player.appendChild(first);
  second.paused=true;
  Object.defineProperty(first,'currentSrc',{value:'blob:private',writable:true});
  Object.defineProperty(w.document,'hidden',{value:false,configurable:true});
  w.__qfInWindowVideo=true;
  w.eval(bundledScript('InWindowFullscreen'));
  return {...p,player};
}

test('a long pre-roll sends only a wait signal until the queued programme plays',t=>{
  const {w,first,player,messages,emit}=queuePreRollFixture(t);
  let now=100000;
  w.Date.now=()=>now;
  emit(first,'playing');
  for(let i=0;i<9;i++) {
    now+=5000;
    first.currentTime+=5;
    emit(first,'timeupdate');
  }
  const updates=messages.filter(m=>m.type==='playbackStatus');
  assert.equal(updates.length,10);
  assert.ok(updates.every(m=>m.queuePreRoll===true && !m.queueFullscreenReady && !m.queueCompletion));
  assert.equal(JSON.stringify(updates).includes('blob:private'),false);
  player.className='';
  first.currentSrc='blob:programme';
  emit(first,'playing');
  assert.equal(messages.at(-1).queueFullscreenReady,true);
  assert.equal(messages.at(-1).queuePreRoll,undefined);
  assert.equal(w.__quietfeedRestoreQueueFullscreen(w.location.href),true);
  assert.equal(w.__quietfeedRestoreQueueFullscreen(w.location.href),false);
});

for (const reason of ['paused','hidden','manual exit','PiP','preview','other media','modal','mid-roll','detached player']) {
  test('queue wait does not extend for '+reason,t=>{
    const {w,first,second,player,emit,messages}=queuePreRollFixture(t);
    if(reason==='paused') first.paused=true;
    if(reason==='hidden') Object.defineProperty(w.document,'hidden',{value:true});
    if(reason==='manual exit') {
      const api=w.__quietfeedInWindowFullscreen;
      assert.ok(api.enter());
      api.exit();
    }
    if(reason==='PiP') w.document.pictureInPictureElement=first;
    if(reason==='preview') first.dataset.preview='true';
    if(reason==='other media') second.paused=false;
    if(reason==='modal') w.document.body.insertAdjacentHTML('beforeend','<dialog open></dialog>');
    if(reason==='mid-roll') {
      player.className='';
      emit(first,'playing');
      player.className='ad-showing';
    }
    if(reason==='detached player') player.removeAttribute('id');
    messages.length=0;
    emit(first,'playing');
    assert.equal(messages.some(m=>m.queuePreRoll || m.queueFullscreenReady),false);
  });
}

test('stalled or repeated pre-roll events never renew the wait without forward progress',t=>{
  const {w,first,messages,emit}=queuePreRollFixture(t);
  let now=100000;
  w.Date.now=()=>now;
  function report(type,position) {
    now+=5000;
    first.currentTime=position;
    emit(first,type);
    return messages.at(-1).queuePreRoll===true;
  }
  assert.equal(report('playing',3),true);
  assert.equal(report('timeupdate',3),false);
  assert.equal(report('playing',3),false);
  assert.equal(report('timeupdate',2),false);
  assert.equal(report('timeupdate',3),false);
  assert.equal(report('timeupdate',4),true);
  assert.equal(report('timeupdate',4),false);
  first.currentSrc='blob:second';
  assert.equal(report('timeupdate',12),false);
  assert.equal(report('playing',0),true);
  assert.equal(report('timeupdate',5),true);
});

test('a pre-roll timeupdate without a playing event cannot start a wait',t=>{
  const {first,messages,emit}=queuePreRollFixture(t);
  emit(first,'timeupdate');
  assert.equal(messages.at(-1).type,'playbackStatus');
  assert.equal(messages.at(-1).queuePreRoll,undefined);
});

for (const event of ['popstate','yt-navigate-finish','playing']) {
  test('switching watch videos permanently cancels pending return — '+event,t=>{
    const {w,first,player,messages,emit}=queuePreRollFixture(t);
    const original=w.location.href;
    emit(first,'playing');
    w.history.pushState({},'', '/watch?v=other');
    if(event==='playing') emit(first,'playing');
    else if(event==='popstate') w.dispatchEvent(new w.Event(event));
    else w.document.dispatchEvent(new w.Event(event));
    w.history.replaceState({},'',original);
    messages.length=0;
    player.className='';
    first.currentSrc='blob:programme';
    emit(first,'playing');
    assert.equal(messages.at(-1).queueFullscreenReady,undefined);
    assert.equal(w.__quietfeedRestoreQueueFullscreen(original),false);
  });
}

test('leaving and returning to a watch URL cannot revive a completed queue token',t=>{
  const {w,finish}=queueFixture(t);
  const original=w.location.href;
  const token=finish();
  assert.equal(w.__quietfeedQueueReady(token),true);
  w.history.pushState({},'', '/watch?v=next');
  w.document.dispatchEvent(new w.Event('yt-navigate-finish'));
  w.history.replaceState({},'',original);
  assert.equal(w.__quietfeedQueueReady(token),false);
});

for (const reason of ['autoplay','navigation start','replay','seek','reload','fullscreen exit','PiP']) {
  test('cancel Up Next immediately without waiting for a new playback status — '+reason,async t=>{
    const {w,first,second,emit,finish,messages,api}=fullscreenQueueFixture(t);
    api.enter();
    const id=finish();
    assert.ok(id);
    if(reason==='autoplay') {
      first.parentElement.appendChild(second);
      second.paused=false;
      emit(second,'play');
      second.paused=true;
      w.document.body.appendChild(second);
    }
    if(reason==='navigation start') w.document.dispatchEvent(new w.Event('yt-navigate-start'));
    if(reason==='replay') emit(first,'play');
    if(reason==='seek') emit(first,'seeking');
    if(reason==='reload') emit(first,'emptied');
    if(reason==='fullscreen exit') api.exit();
    if(reason==='PiP') emit(first,'enterpictureinpicture');
    assert.equal(w.__quietfeedQueueReady(id),false);
    assert.equal(await w.__quietfeedReplayEnded(id),false);
    emit(first,'seeking');
    const notices=messages.filter(m=>m.type==='queueCancelled');
    assert.deepEqual(JSON.parse(JSON.stringify(notices)),[{type:'queueCancelled',token:id}]);
  });
}

test('an unrelated preview or a sibling seek leaves the current countdown alone',t=>{
  const {w,first,second,emit,finish,messages}=queueFixture(t);
  const id=finish();
  first.parentElement.appendChild(second);
  emit(second,'seeking');
  second.dataset.preview='true';
  emit(second,'play');
  w.document.body.appendChild(second);
  delete second.dataset.preview;
  emit(second,'play');
  assert.equal(w.__quietfeedQueueReady(id),true);
  assert.equal(messages.some(m=>m.type==='queueCancelled'),false);
});

test('a cancelled countdown does not suppress a later completion of the same player',t=>{
  const {w,first,emit,finish,messages}=queueFixture(t);
  const old=finish();
  emit(first,'play');
  first.ended=false;
  first.currentTime=0;
  emit(first,'playing');
  first.currentTime=90;
  first.ended=true;
  emit(first,'ended');
  const next=messages.filter(m=>m.queueCompletion).at(-1).queueCompletion;
  assert.notEqual(old,next);
  assert.equal(w.__quietfeedQueueReady(old),false);
  assert.equal(w.__quietfeedQueueReady(next),true);
  assert.deepEqual(messages.filter(m=>m.type==='queueCancelled').map(m=>m.token),[old]);
});

test('an unavailable bridge cannot leave a cancelled completion eligible',t=>{
  const {w,first,emit,finish}=queueFixture(t);
  const id=finish();
  w.webkit.messageHandlers.stillfeed.postMessage=()=>{throw Error('detached');};
  emit(first,'seeking');
  assert.equal(w.__quietfeedQueueReady(id),false);
});

function queueTrackFixture(t,pointer) {
  const p=fullscreenQueueFixture(t);
  const {w,first}=p;
  const player=first.parentElement;
  // The isolated presentation script sees the shared DOM marker. Present the
  // player itself so its root also matches in this single-world fixture.
  Object.defineProperty(w,'PointerEvent',{value:pointer?w.Event:undefined});
  w.eval(bundledScript('FullscreenPresentation'));
  player.requestFullscreen();
  const track=player.appendChild(w.document.createElement('div'));
  track.className='ytPlayerProgressBarHost';
  const dot=track.appendChild(w.document.createElement('span'));
  const press=(node,primary=true)=>{
    const event=new w.Event(pointer?'pointerdown':'touchstart',{bubbles:true,cancelable:true});
    Object.defineProperty(event,'isPrimary',{value:primary});
    return node.dispatchEvent(event);
  };
  return {...p,player,track,dot,press};
}

for(const pointer of [true,false]) {
  test('timeline press cancels Up Next before media seeks and preserves the drag — '+(pointer?'pointer':'touch'),async t=>{
    const {w,first,finish,press,dot,messages}=queueTrackFixture(t,pointer);
    const id=finish();
    assert.ok(id);
    let received=0;
    dot.addEventListener(pointer?'pointerdown':'touchstart',()=>received++);
    assert.equal(press(dot),true);
    assert.equal(received,1);
    assert.equal(w.__qfReadPresentation().seeking,true);
    assert.equal(first.currentTime,90);
    assert.equal(w.__quietfeedQueueReady(id),false);
    assert.equal(await w.__quietfeedReplayEnded(id),false);
    dot.dispatchEvent(new w.Event(pointer?'pointercancel':'touchcancel',{bubbles:true}));
    assert.equal(w.__qfReadPresentation().seeking,false);
    assert.equal(w.__quietfeedQueueReady(id),false);
    assert.deepEqual(messages.filter(m=>m.type==='queueCancelled').map(m=>m.token),[id]);
  });
}

test('secondary fingers, unrelated tracks and non-seek controls leave Up Next alone',t=>{
  const {w,finish,press,dot,track,player}=queueTrackFixture(t,true);
  const id=finish();
  assert.ok(id);
  press(dot,false);
  press(w.document.body.appendChild(track.cloneNode(true)));
  const volume=player.appendChild(w.document.createElement('input'));
  volume.type='range';
  volume.setAttribute('aria-label','Volume');
  press(volume);
  assert.equal(w.__qfReadPresentation().seeking,false);
  assert.equal(w.__quietfeedQueueReady(id),true);
});
