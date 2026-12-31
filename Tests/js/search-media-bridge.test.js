// Exercise the actual scripts passed to WebKit, without network access.
const test = require('node:test');
const assert = require('node:assert/strict');
const {JSDOM} = require('jsdom');
const { bundledScript } = require('./bundled-script');
const source = require('node:fs').readFileSync(require('node:path').resolve(__dirname, '../../QuietFeed/Web/WebModel.swift'), 'utf8');
function extract(anchor) {
  const start = source.indexOf(anchor);
  assert.ok(start !== -1, anchor);
  // The app interpolates the shared closed-dialog rule into these Swift-embedded scripts.
  return source.slice(start).split('"""')[1].replaceAll('\\(Self.closedDialogSource)',bundledScript('ClosedDialog'));
}
const pageNavigation = bundledScript('ClosedDialog')+'\n'+bundledScript('PageDraft');
const search = pageNavigation+'\n'+bundledScript('WebsiteSearch');
function miniScript(enabled,streaming) {
  return extract('func setMiniPlayerMode')
    .replaceAll('\\(enabled ? "true" : "false")',String(enabled))
    .replaceAll('\\(streaming ? "true" : "false")',String(streaming));
}
const mini = miniScript(true,false);
const miniStatus = (w,toggle=false,skipSeconds=0) =>
  w.eval('(async function(toggle,skipSeconds){'+bundledScript('ClosedDialog')+'\n'+bundledScript('MiniVideoStatus')+'})')(toggle,skipSeconds);
const rememberFor = twitch => extract('func notePlaybackBeforeBackground').replaceAll('\\(twitch ? "true" : "false")',String(twitch)).replaceAll('\\(backgroundGeneration)', '7');
const remember = rememberFor(false);
const resume = extract('func continuePlaybackInBackground').replaceAll('\\(generation)', '7');
function page(html, url = 'https://example.org/') {
  const {window} = new JSDOM(html, {runScripts:'outside-only',url});
  window.HTMLElement.prototype.getBoundingClientRect = () => ({width:200,height:100,left:0,right:200,top:0,bottom:100});
  window.document.querySelectorAll('input,button,video,a').forEach(el => { el.style.opacity = '1'; });
  return window;
}
const handoff = (w,q) => w.eval('(async function(expectedHost,query,requestID){'+search+'})')('example.org',q,'test-id');
test('website search signals the provider once without submitting its form', async () => {
  const w = page('<form role="search"><input type="search"></form>');
  const field = w.document.querySelector('input');
  let updates = 0;
  field.addEventListener('input',()=>updates++);
  w.document.querySelector('form').onsubmit=()=>assert.fail('submitted');
  assert.equal(await handoff(w,'a/b ? & "你好"'), true);
  assert.equal(field.value,'a/b ? & "你好"');
  assert.equal(updates,1);
  assert.equal(w.document.activeElement,field);
});
test('empty query hands off without overwriting provider text', async () => {
  const w = page('<input role="searchbox" value="existing">');
  assert.equal(await handoff(w,''),true);
  assert.equal(w.document.activeElement.value,'existing');
});
test('explicit search trigger can reveal a delayed provider field',async()=>{
  const w = page('<button aria-label="Open search"></button><input hidden type="search">');
  w.document.querySelector('button').onclick=()=>w.document.querySelector('input').hidden=false;
  assert.equal(await handoff(w,'test'),true);
  assert.equal(w.document.activeElement.value,'test');
});
test('no handoff to sign-in pages, hidden controls, other hosts or password forms', async () => {
  for(const w of [
    page('<input type="search">','https://example.org/login'),
    page('<input type="search">','https://wrong.example.org/'),
    page('<input type="search">','http://example.org/'),
    page('<div hidden><input type="search"></div>'),
    page('<input type="password" aria-label="Search">'),
    page('<form><input type="search"><input type="password"></form>'),
    page('<input type="search" readonly>'),page('<input type="text">')
  ]) {
    assert.equal(await handoff(w,'secret'),false);
    assert.equal(w.document.querySelector('input').value,'');
  }
});
function media(el,paused=false) {
  for(const [key,value] of Object.entries({paused,currentSrc:'sample',readyState:3,videoWidth:600}))
    Object.defineProperty(el,key,{value,writable:true});
  return el;
}
function pinnedYouTube(t, paused=false, url='https://m.youtube.com/watch?v=abc') {
  const w=page('<main><video></video></main>',url);
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'),paused);
  v.currentTime=30;
  Object.defineProperties(v,{
    duration:{value:120,writable:true},
    seekable:{value:{length:2,start:i=>[5,60][i],end:i=>[45,115][i]},writable:true}
  });
  v.play=v.pause=()=>assert.fail('seeking must preserve playback intent');
  assert.equal(w.eval(mini),true);
  return {w,v};
}

for (const paused of [true,false]) {
  test('YouTube mini skips stay on the pinned player and preserve paused='+paused,async t=>{
    const {w,v}=pinnedYouTube(t,paused);
    assert.equal(await miniStatus(w,false,10),true);
    assert.equal(v.currentTime,40);
    assert.equal(await miniStatus(w,false,-10),true);
    assert.equal(v.currentTime,30);
    assert.equal(v.paused,paused);
  });
}

test('mini skips never jump gaps or fall through to another video',async t=>{
  const {w,v}=pinnedYouTube(t);
  const other=media(w.document.body.appendChild(w.document.createElement('video')));
  for(const [start,skip,expected] of [[42,10,45],[62,-10,60],[110,10,115],[6,-10,5],[50,10,50],[45,10,45]]) {
    v.currentTime=start;
    assert.equal(await miniStatus(w,false,skip),start!==expected);
    assert.equal(v.currentTime,expected);
    assert.equal(other.currentTime,0);
  }
});

for(const reason of ['source','page','reload','fullscreen','PiP','ad','live','no range','preview','unsupported command','other provider']) {
  test('mini skips refuse '+reason,async t=>{
    const {w,v}=pinnedYouTube(t,false,reason==='other provider'?'https://example.org/watch?v=abc':undefined);
    if(reason==='source') v.currentSrc='replacement';
    if(reason==='page') w.history.pushState({},'','/watch?v=new');
    if(reason==='reload') v.dispatchEvent(new w.Event('loadstart'));
    if(reason==='fullscreen') v.webkitPresentationMode='fullscreen';
    if(reason==='PiP') v.webkitPresentationMode='picture-in-picture';
    if(reason==='ad') v.parentElement.className='ad-showing';
    if(reason==='live') v.duration=Infinity;
    if(reason==='no range') v.seekable={length:0};
    if(reason==='preview') v.dataset.preview='true';
    assert.equal(await miniStatus(w,false,reason==='unsupported command'?20:10),false);
    assert.equal(v.currentTime,30);
  });
}

test('visible audible player wins over a muted preview and an offscreen player',()=>{
  const w = page('<video></video><video muted></video><video></video>');
  const [outside,preview,target] = [...w.document.querySelectorAll('video')].map(v=>media(v));
  outside.getBoundingClientRect=()=>({left:0,right:500,top:-800,bottom:-20});
  preview.muted=true;
  assert.equal(w.eval(mini),true);
  assert.equal(w.document.querySelector('.quietfeed-mini-player-video'),target);
});
test('hidden or ended media stays in full view',()=>{
  const w=page('<video hidden></video><video></video>');
  const [hidden,ended]=[...w.document.querySelectorAll('video')].map(v=>media(v));
  Object.defineProperty(ended,'ended',{value:true});
  assert.equal(w.eval(mini),false);
  assert.equal(w.document.documentElement.classList.contains('quietfeed-mini-player'),false);
});
function enter(w,allow=false) {
  return w.eval(resume.replaceAll('\\(mayResume ? "true" : "false")',String(allow)));
}
test('provider-controlled music stays paused and playback snapshots are single use',()=>{
  const w=page('<audio></audio>');
  const song=media(w.document.querySelector('audio'));
  song.play=()=>assert.fail('must not force playback');
  w.eval(remember);
  song.paused=true;
  assert.equal(enter(w),0);
  song.paused=false;
  assert.equal(enter(w),0);
  w.eval(remember);
  assert.equal(enter(w),1);
  assert.equal(enter(w),0);
});
test('no background restart for stale, muted, paused or switched sources',()=>{
  for(const kind of ['muted','paused','source','stale']) {
    const w=page('<audio></audio>');
    const song=media(w.document.querySelector('audio'),kind==='paused');
    song.play=()=>assert.fail('unexpected play');
    w.eval(remember);
    if(kind==='source') song.currentSrc='other';
    if(kind==='stale') song.__quietfeedWasPlaying.generation=6;
    if(kind==='muted') song.muted=true;
    song.paused=true;
    assert.equal(enter(w,true),0);
  }
});
test('a search button that leads to login never receives the query', async () => {
  const w=page('<button aria-label="Search"></button><input hidden type="search">');
  const field=w.document.querySelector('input');
  w.document.querySelector('button').onclick=()=>{
    w.history.replaceState(null,'','/signin');
    field.hidden=false;
  };
  assert.equal(await handoff(w,'example'),false);
  assert.equal(field.value,'');
});
test('a supported same-source player resumes once and never restarts a replacement',()=>{
  const w=page('<video></video>');
  const video=media(w.document.querySelector('video'));
  let plays=0;
  video.play=()=>{plays++;return Promise.resolve();};
  w.eval(remember);
  video.paused=true;
  assert.equal(enter(w,true),1);
  assert.equal(enter(w,true),0);
  assert.equal(plays,1);
});

test('pending suggestions stop when navigation changes the route or the user cancels',async()=>{
  for(const cancel of [w=>w.history.pushState({},'', '/other'), w=>w.__quietFeedSearchRequest=null]){
    const w=page('<button aria-label="Open search"></button><input hidden type="search">');
    const field=w.document.querySelector('input');
    w.document.querySelector('button').onclick=()=>{cancel(w); field.hidden=false};
    assert.equal(await handoff(w,'sample'),false);
    assert.equal(field.value,'');
  }
});

const startPiP=(w,music=false,id='pip-1')=>w.eval('(async function(music,requestID){'+extract('func startPictureInPicture')+'})')(music,id);
const stopPiP=(w,shouldPause,id='pip-1')=>w.eval('(async function(shouldPause,requestID){'+extract('func pictureInPictureDidStop')+'})')(shouldPause,id);

test('Picture in Picture selects active video and respects provider denial',async()=>{

  const w=page('<video></video><video></video>');
  const [preview,player]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  preview.muted=true;
  let calls=0;
  preview.requestPictureInPicture=async()=>assert.fail('preview selected');
  player.requestPictureInPicture=async()=>{calls++;w.document.pictureInPictureElement=player};
  const start=()=>startPiP(w);
  assert.equal(await start(),true);
  assert.equal(calls,1);
  w.document.pictureInPictureElement=null;
  player.setAttribute('disablepictureinpicture','');
  assert.equal(await start(),false);
  assert.equal(calls,1);
  player.removeAttribute('disablepictureinpicture');
  player.requestPictureInPicture=async()=>{throw Error('provider declined')};
  assert.equal(await start(),false);
});

const controls = bundledScript('ClosedDialog')+'\n'+bundledScript('PlayerAction');
const command = (w, service, action, value=0, token='') =>
  w.eval('(async function(service,action,value,token){'+controls+'})')(service,action,value,token);
const siteSearch = (w,q) => w.eval('(async function(expectedHost,query,requestID){'+search+'})')(w.location.hostname,q,'q2');

test('YouTube speed changes only the primary player and rejects invalid rates and unavailable media',async()=>{
  const w=page('<video></video><div id="movie_player"><video class="html5-main-video"></video></div>','https://m.youtube.com/watch?v=a');
  const [preview,video]=[...w.document.querySelectorAll('video')].map(v=>media(v));
  Object.defineProperty(video,'duration',{value:300});
  assert.equal(await command(w,'youtube','speed',1.5),'ok');
  assert.equal(video.playbackRate,1.5);
  assert.equal(preview.playbackRate,1);
  assert.equal(await command(w,'youtube','speed',10),null);
  video.parentElement.className='ad-showing';
  assert.equal(await command(w,'youtube','speed',2),null);
  assert.equal(video.playbackRate,1.5);
});
test('YouTube Music dock reads track details and validates seek range and track identity',async()=>{
  const w=page('<ytmusic-player-bar><b class="title">Track</b><span class="byline">Artist</span><button id="play-pause-button"></button><button class="next-button"></button></ytmusic-player-bar><ytmusic-player><video></video></ytmusic-player>','https://music.youtube.com/');
  const v=media(w.document.querySelector('video'));
  Object.defineProperties(v,{duration:{value:210},seekable:{value:{length:1,start:()=>5,end:()=>200}}});
  const run=(...args)=>command(w,'youtube_music',...args);
  const snap=JSON.parse(await run('inspect'));
  assert.equal(snap.playing,true);
  assert.equal(snap.artist,'Artist');
  assert.equal(snap.next,true);
  assert.equal(snap.previous,false);
  assert.equal(await run('seek',4,snap.token),null);
  assert.equal(await run('seek',75,snap.token),'ok');
  assert.equal(v.currentTime,75);
  w.document.querySelector('.title').textContent='Next song';
  assert.equal(await run('seek',170,snap.token),null);
  assert.equal(v.currentTime,75);
});
test('Spotify dock uses only available provider buttons and shows read-only time',async()=>{
  const w=page('<div data-testid="now-playing-bar"><span data-testid="context-item-info-title">Track</span><span data-testid="playback-position">1:02</span><span data-testid="playback-duration">4:00</span><button data-testid="control-button-playpause" aria-label="Pause"></button><button data-testid="control-button-skip-back" disabled></button><button data-testid="control-button-skip-forward"></button></div>','https://open.spotify.com/');
  const run=(...args)=>command(w,'spotify',...args);
  const snap=JSON.parse(await run('inspect'));
  assert.equal(snap.position,62);
  assert.equal(snap.duration,240);
  assert.equal(snap.seekable,false);
  let clicks=0;
  w.document.addEventListener('click',()=>clicks++);
  for (const action of ['next','toggle']) assert.equal(await run(action,0,snap.token),'ok');
  for (const action of ['previous','seek']) assert.equal(await run(action,0,snap.token),null);
  assert.equal(clicks,2);
});
test('Spotify search accepts its own Search link without submitting or leaving the site',async()=>{
  const w=page('<a href="/search">Search</a><input type="text" data-testid="search-input" hidden>','https://open.spotify.com/');
  const field=w.document.querySelector('input');
  w.document.querySelector('a').onclick=e=>{e.preventDefault(); w.history.pushState({},'','/search'); field.hidden=false};
  assert.equal(await siteSearch(w,'hello'),true);
  assert.equal(field.value,'hello');
});
test('YouTube and Music temporarily reveal provider search and clean up after blur',async()=>{
  for (const [host,tag] of [['music.youtube.com','ytmusic-search-box'],['m.youtube.com','ytm-searchbox']]){
    const w=page('<'+tag+'><input type="text"></'+tag+'>','https://'+host+'/');
    const input=w.document.querySelector('input');
    assert.equal(await siteSearch(w,'new song'),true);
    assert.equal(input.value,'new song');
    assert.ok(w.document.querySelector('style'));
    input.blur();
    await new Promise(resolve=>setTimeout(resolve,300));
    assert.equal(w.document.querySelector('style'),null);
  }
});
test('queue and lyrics use available tabs and reject account pages',async()=>{
  const w=page('<ytmusic-player-page><button role="tab">Up next</button><button role="tab">Lyrics</button></ytmusic-player-page>','https://music.youtube.com/');
  const selected=[];
  w.document.addEventListener('click',e=>selected.push(e.target.textContent));
  for(const action of ['queue','lyrics']) assert.equal(await command(w,'youtube_music',action),'ok');
  w.history.pushState({},'','/login');
  assert.equal(await command(w,'youtube_music','lyrics'),null);
  assert.deepEqual(selected,['Up next','Lyrics']);
});
const musicBars = {
  spotify:['open.spotify.com',t=>'<div data-testid="now-playing-bar"><button data-testid="control-button-playpause" aria-label="Pause"></button>'+
    '<button data-testid="control-button-skip-forward"></button><div data-testid="context-item-info-title">'+t+'</div></div>'],
  youtube_music:['music.youtube.com',t=>'<ytmusic-player-bar><button id="play-pause-button" aria-label="Pause"></button>'+
    '<button class="next-button"></button><div class="title">'+t+'</div></ytmusic-player-bar>'],
  pandora:['www.pandora.com',t=>'<div class="Tuner"><button data-qa="pause_button" aria-label="Pause"></button>'+
    '<button data-qa="skip_button"></button><span data-qa="playing_track_title">'+t+'</span></div>'],
  amazon_music:['music.amazon.com',t=>'<div id="transport"><button id="playPauseButton" aria-label="Pause"></button>'+
    '<button id="nextButton"></button><span id="nowPlayingTitle">'+t+'</span></div>']
};
for (const [service,[host,bar]] of Object.entries(musicBars)) {
  test(service+' music controls skip a player copy left in a closed panel',async()=>{
    for (const closing of ['faded','offscreen']) {
      const w=page('<div class="panel"'+(closing==='faded' ? ' style="opacity:0;pointer-events:none"' : '')+'>'+
        bar('Closed copy')+'</div>'+bar('Now playing'),'https://'+host+'/');
      if (closing==='offscreen') w.document.querySelectorAll('.panel *').forEach(el=>{
        el.getBoundingClientRect=()=>({width:200,height:40,top:900,bottom:940,left:0,right:200});
      });
      const pressed=[];
      w.document.addEventListener('click',e=>pressed.push(e.target.closest('.panel') ? 'closed' : 'live'));
      const state=JSON.parse(await command(w,service,'inspect'));
      assert.equal(state.title,'Now playing',closing);
      assert.equal(await command(w,service,'next',0,state.token),'ok',closing);
      assert.deepEqual(pressed,['live'],closing);
      w.close();
    }
  });
}

test('YouTube Music tabs inside a closed player page are not pressed',async()=>{
  const w=page('<ytmusic-player-page><button role="tab">Up next</button><button role="tab">Lyrics</button></ytmusic-player-page>','https://music.youtube.com/');
  const tabs=w.document.querySelectorAll('[role="tab"]');
  const at=top=>tabs.forEach(tab=>{tab.getBoundingClientRect=()=>({width:120,height:40,top,bottom:top+40,left:0,right:120});});
  let clicks=0;
  w.document.addEventListener('click',()=>clicks++);
  // The closed player page slides below the viewport.
  at(w.innerHeight);
  for (const action of ['queue','lyrics']) assert.equal(await command(w,'youtube_music',action),null);
  assert.equal(clicks,0);
  at(300);
  for (const action of ['queue','lyrics']) assert.equal(await command(w,'youtube_music',action),'ok');
  assert.equal(clicks,2);
});

test('Spotify library shortcuts reject external actions and inactive controls',async()=>{
  const w=page('<button aria-label="Your Library"></button><button aria-label="Playlists" disabled></button><button data-testid="control-button-queue"></button>','https://open.spotify.com/');
  assert.equal(await command(w,'spotify','library'),'ok');
  assert.equal(await command(w,'spotify','playlists'),null);
  assert.equal(await command(w,'spotify','queue'),'ok');
  assert.equal(await command(w,'youtube_music','queue'),null);
});

test('YouTube bars return only when both native and HTML fullscreen end',()=>{
  const w=page('<video></video>','https://m.youtube.com/watch?v=one');
  const changes=[];
  w.webkit={messageHandlers:{stillfeed:{postMessage:msg=>changes.push(msg.active)}}};
  w.eval(bundledScript('YoutubePresentation'));
  const video=w.document.querySelector('video');
  video.dispatchEvent(new w.Event('webkitbeginfullscreen'));
  w.document.fullscreenElement=video;
  w.document.dispatchEvent(new w.Event('fullscreenchange'));
  video.dispatchEvent(new w.Event('webkitendfullscreen'));
  assert.deepEqual(changes,[true]);
  w.document.fullscreenElement=null;
  w.document.dispatchEvent(new w.Event('fullscreenchange'));
  w.document.dispatchEvent(new w.Event('webkitfullscreenchange'));
  assert.deepEqual(changes,[true,false]);
});

test('leaving YouTube native fullscreen resumes only the pause the exit caused',()=>{
  const w=page('<video></video>','https://m.youtube.com/watch?v=one');
  w.webkit={messageHandlers:{stillfeed:{postMessage(){}}}};
  w.eval(bundledScript('YoutubePresentation'));
  const video=w.document.querySelector('video');
  let paused=false, plays=0;
  Object.defineProperty(video,'paused',{configurable:true,get:()=>paused});
  Object.defineProperty(video,'ended',{configurable:true,get:()=>false});
  video.play=()=>{ plays++; paused=false; return Promise.resolve(); };
  // Playing, then iOS pauses as its player closes: resumed once.
  video.dispatchEvent(new w.Event('webkitbeginfullscreen',{bubbles:true}));
  paused=true; video.dispatchEvent(new w.Event('pause',{bubbles:true}));
  video.dispatchEvent(new w.Event('webkitendfullscreen',{bubbles:true}));
  assert.equal(plays,1);
  // Paused by the person well before leaving: stays paused.
  video.dispatchEvent(new w.Event('webkitbeginfullscreen',{bubbles:true}));
  paused=true; video.dispatchEvent(new w.Event('pause',{bubbles:true}));
  const realNow=w.Date.now; w.Date.now=()=>realNow()+5000;
  video.dispatchEvent(new w.Event('webkitendfullscreen',{bubbles:true}));
  w.Date.now=realNow;
  assert.equal(plays,1);
  // Playing at exit, and the pause arrives just after the exit event: resumed once.
  paused=false;
  video.dispatchEvent(new w.Event('webkitbeginfullscreen',{bubbles:true}));
  video.dispatchEvent(new w.Event('webkitendfullscreen',{bubbles:true}));
  assert.equal(plays,1);
  paused=true; video.dispatchEvent(new w.Event('pause',{bubbles:true}));
  assert.equal(plays,2);
  // A later pause by the person is left alone.
  paused=true; video.dispatchEvent(new w.Event('pause',{bubbles:true}));
  assert.equal(plays,2);
});

const shortcuts = pageNavigation+'\n'+bundledScript('SiteShortcut');
function siteItems(w,social=false,selection='',id='scan',host=w.location.hostname) {
  return Array.from(w.eval('(function(expectedHost,social,selection,requestID){'+shortcuts+'})')(host,social,selection,id));
}
test('streaming shortcuts discover existing controls without pressing them or changing lists',()=>{
  const w=page('<nav><a href="/my-list">My List</a><button aria-pressed="false">Watchlist</button></nav>'+
    '<button role="tab">Episodes</button><div role="toolbar"><button aria-haspopup="menu" aria-label="Audio &amp; Subtitles"></button></div>'+
    '<button>Add to Watchlist</button><h2>Continue watching</h2><a href="/live">Live TV</a>');
  let hits=0;
  w.document.addEventListener('click',e=>{e.preventDefault();hits++});
  assert.deepEqual(siteItems(w),['Watchlist','Episodes','Audio & Subtitles','Continue Watching','Live TV']);
  assert.equal(hits,0);
  assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),['Audio & Subtitles']);
  assert.equal(hits,1);
  assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),[]);
  w.document.querySelector('h2').scrollIntoView=()=>hits++;
  siteItems(w);
  assert.deepEqual(siteItems(w,false,'Continue Watching'),['Continue Watching']);
  assert.equal(hits,2);
});
test('social shortcuts exclude posts, toggle buttons, unrelated sites and forms',()=>{
  const w=page('<article><a href="/foo">Saved</a></article><nav><button aria-pressed="true">Following</button>'+
    '<button disabled>Alerts</button><a href="https://elsewhere.org/">Messages</a><button hidden>Saved</button></nav>'+
    '<form><button>Messages</button></form><a target="_blank" href="/other">Saved</a>');
  assert.deepEqual(siteItems(w,true),[]);
  w.document.body.innerHTML='<nav><a href="/messages">Inbox</a><a href="/bookmarks">Bookmarks</a>'+
    '<button aria-label="Notifications"></button><button role="tab">Following</button></nav>';
  assert.deepEqual(siteItems(w,true),['Messages','Saved','Notifications','Following']);
  assert.deepEqual(siteItems(w,false),[]);
});
test('page navigation, element replacement, retargeting and modal dialogs invalidate shortcuts',()=>{
  for(const change of [
    (w,a)=>a.replaceWith(a.cloneNode(true)), (w,a)=>a.href='/changed',
    w=>w.history.pushState({},'','/other'),w=>w.document.body.insertAdjacentHTML('beforeend','<dialog open></dialog>')
  ]){
    const w=page('<a href="/list">Watchlist</a>');
    assert.deepEqual(siteItems(w),['Watchlist']);
    w.document.addEventListener('click',()=>assert.fail('stale link pressed'));
    change(w,w.document.querySelector('a'));
    assert.deepEqual(siteItems(w,false,'Watchlist'),[]);
  }
});
test('shortcuts require the original site, session request and a non-auth page',()=>{
  const w=page('<a href="/tv">TV Guide</a>');
  assert.deepEqual(siteItems(w,false,'','a','other.org'),[]);
  assert.deepEqual(siteItems(w),['Live TV']);
  assert.deepEqual(siteItems(w,false,'Live TV','other'),[]);
  w.history.pushState({},'','/sign-in');
  assert.deepEqual(siteItems(w),[]);
});
test('website search handles provider launchers, exact search links and dynamic fields',async()=>{
  for(const [url,launcher,field,path] of [
    ['https://www.netflix.com/','<button data-uia="search-box-launcher"></button>','data-uia="search-box-input"','/'],
    ['https://www.instagram.com/','<a href="/explore/search/">Search</a>','placeholder="Search"','/explore/search/'],
    ['https://www.hulu.com/','<a href="/search">Search</a>','aria-label="Search titles"','/search']
  ]){
    const w=page(launcher+'<input hidden '+field+'>',url);
    w.document.querySelector('a,button').onclick=e=>{
      e.preventDefault(); w.history.pushState({},'',path); w.document.querySelector('input').hidden=false;
    };
    assert.equal(await siteSearch(w,'A & B'),true);
    assert.equal(w.document.activeElement.value,'A & B');
  }
});
test('website search ignores credentials, disabled inputs and links that open new windows',async()=>{
  for(const html of ['<input name="search" autocomplete="username">','<input name="search" aria-disabled="true">',
    '<form id="login"><input type="password"></form><input name="search" form="login">',
    '<a href="/search" target="_blank">Search</a>','<dialog open><input type="password"><input placeholder="Search"></dialog>']){
    const w=page(html);
    assert.equal(await siteSearch(w,'private'),false);
    assert.ok(Array.from(w.document.querySelectorAll('input')).every(el=>!el.value));
  }
});
test('episode actions require a player control and a separate deliberate selection',()=>{
  const w=page('<button>Skip Intro</button><div data-testid="video-player">'+
    '<button>Skip Opening</button><button>Skip Recap</button><button aria-label="Next episode"></button>'+
    '<button>Skip Ad</button><button aria-disabled="true">Subtitles</button></div>');
  const taps=[];
  w.document.addEventListener('click',e=>taps.push(e.target.textContent));
  assert.deepEqual(siteItems(w),['Skip Intro','Skip Recap','Next Episode']);
  assert.deepEqual(taps,[]);
  assert.deepEqual(siteItems(w,false,'Skip Intro'),['Skip Intro']);
  assert.deepEqual(taps,['Skip Opening']);
  assert.deepEqual(siteItems(w,true),[]);
});

test('Pandora radio reads the tuner and respects the provider skip limit',async()=>{
  const w=page('<button aria-label="Play"></button><div class="Tuner">'+
    '<span data-qa="playing_track_title">Blue</span><span data-qa="playing_artist_name">Sky</span>'+
    '<button data-qa="pause_button"></button><button data-qa="skip_button" aria-disabled="true"></button></div>',
    'https://www.pandora.com/station/play/1');
  const run=(...args)=>command(w,'pandora',...args);
  const snap=JSON.parse(await run('inspect'));
  assert.deepEqual([snap.title,snap.artist,snap.playing,snap.previous,snap.next,snap.duration,snap.seekable],
    ['Blue','Sky',true,false,false,0,false]);
  const clicks=[];
  w.document.addEventListener('click',e=>clicks.push(e.target.dataset.qa));
  for(const action of ['previous','next','seek','queue']) assert.equal(await run(action,1,snap.token),null);
  assert.equal(await run('toggle',0,snap.token),'ok');
  const skip=w.document.querySelector('[data-qa="skip_button"]');
  skip.removeAttribute('aria-disabled');
  const enabled=JSON.parse(await run('inspect'));
  assert.equal(enabled.next,true);
  assert.equal(await run('next',0,snap.token),null);
  assert.equal(await run('next',0,enabled.token),'ok');
  w.document.querySelector('[data-qa="playing_track_title"]').textContent='Changed';
  assert.equal(await run('next',0,enabled.token),null);
  assert.deepEqual(clicks,['pause_button','skip_button']);
});
test('Amazon Music uses the active transport and ignores stale pause commands and non-player buttons',async()=>{
  const w=page('<button aria-label="Play"></button><div id="transport">'+
    '<span id="nowPlayingTitle">Album song</span><span id="nowPlayingSubtitle">Artist</span>'+
    '<span id="currentTime">1:02:03</span><span id="totalTime">1:10:00</span>'+
    '<button id="playPauseButton" aria-label="Play"></button><button id="previousButton"></button>'+
    '<button id="nextButton"></button><button id="queueButton"></button></div>','https://music.amazon.com/');
  const run=(...args)=>command(w,'amazon_music',...args);
  const snap=JSON.parse(await run('inspect'));
  assert.deepEqual([snap.playing,snap.previous,snap.next,snap.position,snap.duration,snap.seekable],
    [false,true,true,3723,4200,false]);
  const clicks=[];
  w.document.addEventListener('click',e=>clicks.push(e.target.id));
  for(const action of ['previous','next','queue','toggle']) assert.equal(await run(action,0,snap.token),'ok');
  assert.equal(await run('seek',100,snap.token),null);
  w.document.querySelector('#playPauseButton').setAttribute('aria-label','Pause');
  assert.equal(await run('toggle',0,snap.token),null);
  assert.equal(JSON.parse(await run('inspect')).playing,true);
  assert.deepEqual(clicks,['previousButton','nextButton','queueButton','playPauseButton']);
});
test('music controls require a known provider player and reject auth, modals and mismatched hosts',async()=>{
  for(const [provider,origin] of [['pandora','https://www.pandora.com'],['amazon_music','https://music.amazon.com']]){
    const html='<button aria-label="Play"></button><span data-qa="playing_track_title" id="nowPlayingTitle">Title</span>';
    assert.equal(await command(page(html,origin),provider,'inspect'),null);
    const player='<div class="Tuner" id="transport">'+html+'</div>';
    for(const url of [origin+'/signin','https://example.org/',origin+'/checkout',origin+'/ap/signin']){
      assert.equal(await command(page(player,url),provider,'inspect'),null);
    }
    for(const barrier of ['<dialog open></dialog>','<div aria-modal="true"></div>']){
      assert.equal(await command(page(barrier+player,origin),provider,'inspect'),null);
    }
    const w=page('<div hidden>'+player+'</div>',origin);
    assert.equal(await command(w,provider,'inspect'),null);
  }
});
test('collection and playlist actions use existing same-window destinations only',async()=>{
  for(const [service,url,path,action] of [['pandora','https://www.pandora.com/','/collection/stations','stations'],
      ['amazon_music','https://music.amazon.com/','/library/playlists','playlists']]){
    const w=page('<a href="'+path+'">Open</a>',url);
    let count=0;
    const a=w.document.querySelector('a');
    a.onclick=e=>{e.preventDefault();count++};
    assert.equal(await command(w,service,action),'ok');
    a.target='_blank';
    assert.equal(await command(w,service,action),null);
    a.target='_self';
    a.setAttribute('download','');
    assert.equal(await command(w,service,action),null);
    assert.equal(count,1);
  }
});
test('Amazon Music can read a custom transport while honoring hidden and disabled controls',async()=>{
  const w=page('<music-transport></music-transport>','https://music.amazon.com/');
  const root=w.document.querySelector('music-transport');
  const shadow=root.attachShadow({mode:'open'});
  shadow.innerHTML='<span slot="title">Radio</span><music-button icon-name="pause"></music-button>'+
    '<music-button icon-name="next" disabled></music-button><span id="totalTime">2:80</span>';
  const snap=JSON.parse(await command(w,'amazon_music','inspect'));
  assert.deepEqual([snap.title,snap.playing,snap.next,snap.duration],['Radio',true,false,0]);
  root.hidden=true;
  assert.equal(await command(w,'amazon_music','toggle',0,snap.token),null);
});

test('a transient PiP status miss recovers on the same inline video without touching playback', async () => {
  const w = page('<video></video>', 'https://www.youtube.com/watch?v=abc');
  try {
    const v = media(w.document.querySelector('video'));
    v.currentTime = 47;
    let commands = 0;
    v.play = v.pause = () => { commands++; };
    assert.equal(w.eval(mini), true);
    const pin = w.__quietFeedMiniVideo;
    v.webkitPresentationMode = 'picture-in-picture';
    assert.equal(await miniStatus(w), false);
    v.webkitPresentationMode = 'inline';
    assert.equal(await miniStatus(w), true);
    assert.equal(w.__quietFeedMiniVideo, pin);
    assert.equal(v.currentTime, 47);
    assert.equal(commands, 0);
  } finally { w.close(); }
});

test('streaming mini-player uses the same element and restores the original layout',async()=>{
  const w=page('<main class="original"><video></video></main>','https://www.netflix.com/watch/123');
  const v=media(w.document.querySelector('video'));
  v.currentTime=47;
  let taps=0;
  v.pause=()=>{v.paused=true;taps++};
  v.play=async()=>{v.paused=false;taps++};
  assert.equal(w.eval(miniScript(true,true)),true);
  assert.equal(await miniStatus(w),true);
  assert.equal(await miniStatus(w,true),true);
  assert.equal(v.paused,true);
  assert.equal(await miniStatus(w,true),true);
  assert.equal(taps,2);
  assert.equal(w.eval(miniScript(false,true)),true);
  assert.equal(await miniStatus(w,true),false);
  assert.equal(taps,2);
  assert.equal(w.document.querySelector('video'),v);
  assert.equal(v.currentTime,47);
  assert.equal(v.parentElement.className,'original');
  assert.equal(w.document.querySelectorAll('#quietfeed-mini-player-style,.quietfeed-mini-player-video,.quietfeed-mini-player-path').length,0);
  assert.equal(w.document.documentElement.classList.contains('quietfeed-mini-player'),false);
});
test('streaming players reject previews, posters, small cards and obstructed pages',()=>{
  for(const change of [
    v=>v.loop=true,v=>v.paused=true,v=>v.parentElement.dataset.preview='true',
    v=>v.parentElement.className='ad-showing',v=>v.webkitDisplayingFullscreen=true,
    v=>v.getBoundingClientRect=()=>({left:0,top:0,right:80,bottom:45}),
    v=>v.parentElement.insertAdjacentHTML('beforeend','<dialog open></dialog>')
  ]){
    const w=page('<main><video></video></main>');
    change(media(w.document.querySelector('video')));
    assert.equal(w.eval(miniScript(true,true)),false);
    assert.equal(w.document.querySelector('style'),null);
  }
});
test('same-document navigation and replaced, ended or hidden videos never transfer play to a preview',async()=>{
  for(const change of [
    (w,v)=>w.history.pushState({},'','/other'),(w,v)=>v.replaceWith(v.cloneNode()),
    (w,v)=>v.currentSrc='next-episode',(w,v)=>v.hidden=true,(w,v)=>Object.defineProperty(v,'ended',{value:true}),
    (w,v)=>v.insertAdjacentHTML('afterend','<div aria-modal="true"></div>')
  ]){
    const w=page('<video></video><video muted></video>');
    const [v,preview]=Array.from(w.document.querySelectorAll('video'),x=>media(x));
    preview.muted=true;
    v.pause=preview.pause=()=>assert.fail('unexpected pause');
    assert.equal(w.eval(miniScript(true,true)),true);
    change(w,v);
    assert.equal(await miniStatus(w,true),false);
    assert.equal(w.eval(miniScript(false,true)),true);
    assert.equal(w.document.querySelector('.quietfeed-mini-player-video'),null);
  }
});
test('a paused in-progress stream can shrink and a rejected play request returns control to the page',async()=>{
  const w=page('<video></video>');
  const v=media(w.document.querySelector('video'),true);
  v.currentTime=22;
  v.play=async()=>{ throw Error('unavailable') };
  assert.equal(w.eval(miniScript(true,true)),true);
  assert.equal(await miniStatus(w,true),false);
  assert.equal(v.currentTime,22);
});

test('YouTube Music PiP uses the visible video player and verifies WebKit presentation',async()=>{
  const w=page('<video></video><ytmusic-player><video></video></ytmusic-player>','https://music.youtube.com/watch?v=abc');
  const [preview,v]=Array.from(w.document.querySelectorAll('video'),x=>media(x));
  preview.requestPictureInPicture=async()=>assert.fail('preview selected');
  const messages=[];
  w.webkit={messageHandlers:{stillfeed:{postMessage:m=>messages.push(m)}}};
  v.webkitSupportsPresentationMode=mode=>mode==='picture-in-picture';
  v.webkitSetPresentationMode=mode=>{
    v.webkitPresentationMode=mode;
    v.dispatchEvent(new w.Event('webkitpresentationmodechanged'));
  };
  assert.equal(await startPiP(w,true),true);
  assert.equal(messages.length,1);
  assert.equal(messages[0].requestID,'pip-1');
  assert.equal(messages[0].active,true);
  w.eval(extract('func exitPictureInPicture'));
  assert.equal(v.webkitPresentationMode,'inline');
  assert.equal(w.__quietFeedPiP,undefined);
  assert.equal(messages.length,1);
});
test('music PiP rejects audio-only, hidden, paused, advertising and unsupported players',async()=>{
  for(const html of ['<audio></audio>','<video></video>','<ytmusic-player hidden><video></video></ytmusic-player>',
    '<ytmusic-player class="ad-showing"><video></video></ytmusic-player>','<ytmusic-player><video disablepictureinpicture></video></ytmusic-player>']){
    const w=page(html,'https://music.youtube.com/');
    for(const v of w.document.querySelectorAll('video')) media(v).requestPictureInPicture=async()=>assert.fail('ineligible');
    assert.equal(await startPiP(w,true),false);
  }
  const w=page('<ytmusic-player><video></video></ytmusic-player>','https://music.youtube.com/');
  const v=media(w.document.querySelector('video'),true);
  v.requestPictureInPicture=async()=>assert.fail('paused');
  assert.equal(await startPiP(w,true),false);
  v.paused=false;
  w.document.pictureInPictureEnabled=false;
  assert.equal(await startPiP(w,true),false);
  w.document.pictureInPictureEnabled=true;
  v.requestPictureInPicture=async()=>{};
  assert.equal(await startPiP(w,true),false);
  assert.equal(w.__quietFeedPiP,undefined);
});
test('a background PiP close affects only the original, unchanged player and request',async()=>{
  for(const variant of ['normal','foreground','switched-before-close','new-source','new-page','different-request','removed','new-pip']){
    const w=page('<video></video><video></video>');
    const [v,other]=Array.from(w.document.querySelectorAll('video'),x=>media(x));
    let pauses=0;
    v.pause=()=>pauses++;
    other.pause=()=>assert.fail('paused unrelated video');
    v.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=v};
    assert.equal(await startPiP(w),true);
    if(variant==='switched-before-close') v.currentSrc='another';
    w.document.pictureInPictureElement=null;
    v.dispatchEvent(new w.Event('leavepictureinpicture'));
    if(variant==='new-source') v.currentSrc='changed';
    if(variant==='new-page') w.history.pushState({},'','/next');
    if(variant==='removed') v.remove();
    if(variant==='new-pip') w.document.pictureInPictureElement=other;
    await stopPiP(w,variant!=='foreground',variant==='different-request'?'prior':'pip-1');
    assert.equal(pauses,variant==='normal'?1:0,variant);
  }
});
test('Twitch only keeps an audible playing stream eligible and never restarts a paused stream',()=>{
  for(const variant of ['playing','paused','muted','hidden','offscreen','preview','audio','new-page','replaced','stopped']){
    const w=page(variant==='audio'?'<audio></audio>':'<video></video>','https://www.twitch.tv/example');
    const v=media(w.document.querySelector('audio,video'),variant==='paused');
    v.play=()=>assert.fail('forced playback');
    if(variant==='muted') v.muted=true;
    if(variant==='hidden') v.hidden=true;
    if(variant==='offscreen') v.getBoundingClientRect=()=>({width:200,height:110,left:0,right:200,top:-300,bottom:-190});
    if(variant==='preview') v.dataset.preview='true';
    w.eval(rememberFor(true));
    if(variant==='new-page') w.history.pushState({},'','/another');
    if(variant==='replaced') v.currentSrc='other';
    if(variant==='stopped') v.paused=true;
    assert.equal(enter(w),variant==='playing'?1:0,variant);
    assert.equal(enter(w),0);
  }
});

const checkSource=pageNavigation+'\n'+bundledScript('PageCheck');
const pageCheck=(w,music=false)=>w.eval('(function(musicVideo){'+checkSource+'})')(music);
test('page check ignores a sheet faded out on its wrapper but not one fading in',()=>{
  const w=page('<div class="wrap" style="opacity:0;pointer-events:none"><div role="dialog" aria-modal="true"></div></div>'+
    '<input type="search">','https://m.youtube.com/');
  assert.equal(pageCheck(w).obstructed,undefined);
  assert.equal(pageCheck(w).search,true);
  w.document.querySelector('.wrap').style.pointerEvents='auto';
  assert.equal(pageCheck(w).obstructed,true);
  w.close();
});
// One closed-dialog rule, in Scripts/ClosedDialog.js, loaded by every caller the way WebModel.swift loads it.
test('the closed-dialog rule has one source and every caller loads it',()=>{
  const fs=require('node:fs'), path=require('node:path');
  const root=path.resolve(__dirname,'../../QuietFeed');
  const files=[];
  const walk=dir=>{for (const e of fs.readdirSync(dir,{withFileTypes:true})) {
    const f=path.join(dir,e.name);
    if (e.isDirectory()) walk(f); else if (/\.(js|swift)$/.test(e.name)) files.push(f);
  }};
  walk(root);
  const defining=files.filter(f=>fs.readFileSync(f,'utf8').includes('function shownModal('));
  assert.deepEqual(defining.map(f=>path.basename(f)),['ClosedDialog.js']);
  const swift=fs.readFileSync(path.join(root,'Web/WebModel.swift'),'utf8');
  assert.ok(swift.includes('pageNavigationSource = closedDialogSource + "\\n" + BundledScript.source("PageDraft")'));
  for (const name of ['SiteShortcut','WebsiteSearch','PageCheck'])
    assert.ok(swift.includes('pageNavigationSource + "\\n" + BundledScript.source("'+name+'")'));
  for (const name of ['PlayerAction','MiniVideoStatus','PlaybackStatus','YouTubeSearchResults'])
    assert.ok(swift.includes('closedDialogSource + "\\n" + BundledScript.source("'+name+'")'),name+' must load ClosedDialog first');
  const quotes='"'.repeat(3);
  for (const fn of ['func setMiniPlayerMode','func startPictureInPicture']) {
    const literal=swift.slice(swift.indexOf(fn)).split(quotes)[1];
    assert.ok(literal.includes('\\(Self.closedDialogSource)'),fn+' must interpolate ClosedDialog');
  }
});

test('shortcuts, the mini-player, Picture in Picture and music controls agree on which dialogs are open',async()=>{
  const cases=[
    ['<div role="dialog" aria-modal="true"></div>',true],
    ['<dialog open></dialog>',true],
    ['<div role="dialog" aria-modal="true" style="opacity:0"></div>',true],
    ['<div role="dialog" aria-modal="true" class="top"></div>',true],
    ['<div role="dialog" aria-modal="true" hidden></div>',false],
    ['<div inert><div role="dialog" aria-modal="true"></div></div>',false],
    ['<div aria-hidden="true"><div role="dialog" aria-modal="true"></div></div>',false],
    ['<div style="display:none"><div role="dialog" aria-modal="true"></div></div>',false],
    ['<div style="opacity:0;pointer-events:none"><div role="dialog" aria-modal="true"></div></div>',false],
    ['<div role="dialog" aria-modal="true" style="visibility:hidden"></div>',false],
    ['<div role="dialog" aria-modal="true" class="offscreen"></div>',false]
  ];
  const place=w=>{
    const top=w.document.querySelector('.top'), off=w.document.querySelector('.offscreen');
    if (top) top.getBoundingClientRect=()=>({width:390,height:0,top:0,bottom:0,left:0,right:390});
    if (off) off.getBoundingClientRect=()=>({width:390,height:500,top:0,bottom:500,left:w.innerWidth,right:w.innerWidth+390});
  };
  for (const [dialog,open] of cases) {
    const w=page('<nav><a href="/live">Live TV</a></nav><video></video>'+dialog,'https://www.netflix.com/');
    place(w);
    const video=media(w.document.querySelector('video'));
    video.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=video;};
    assert.deepEqual(siteItems(w),open ? [] : ['Live TV'],'shortcuts: '+dialog);
    assert.equal(w.eval(miniScript(true,false)),!open,'mini-player: '+dialog);
    if (!open) assert.equal(w.eval(miniScript(false,false)),true);
    assert.equal(await startPiP(w),!open,'Picture in Picture: '+dialog);
    w.close();
    const bar='<div class="Tuner"><button aria-label="Pause"></button><span data-qa="playing_track_title">Title</span></div>';
    const m=page(bar+dialog,'https://www.pandora.com/');
    place(m);
    assert.equal(await command(m,'pandora','inspect')===null,open,'music controls: '+dialog);
    m.close();
  }
});

test('page checks return only fixed boolean flags across the provider registry without changing the page',()=>{
  const registry=JSON.parse(require('node:fs').readFileSync(require('node:path').resolve(__dirname,'../../QuietFeed/Filtering/rules.json'),'utf8'));
  const keys=['audio','banner','launcher','pip','playing','search','shelf','style','video','videoEnded','videoError','videoNotReady','videoPaused'];
  assert.equal(registry.platforms.length,28);
  for(const p of registry.platforms){
    const w=page('<title>private title</title><input type="search" value="personal query">'+
      '<a href="/search">Search</a><style id="stillfeed-style">[data-stillfeed-hidden]{display:none!important}</style><aside data-stillfeed-hidden="block_ad_banners">private</aside>'+
      '<section data-stillfeed-hidden="hide_recommendation_rows">private</section>',p.base_url);
    const before=w.document.documentElement.outerHTML;
    let actions=0;
    for(const event of ['focus','click','input','submit']) w.document.addEventListener(event,()=>actions++,true);
    w.fetch=()=>assert.fail('unexpected request');
    const flags=pageCheck(w,p.id==='youtube_music');
    assert.deepEqual(Object.keys(flags).sort(),keys,p.id);
    assert.ok(Object.values(flags).every(v=>typeof v==='boolean'));
    assert.ok(flags.search && flags.launcher && flags.style && flags.banner && flags.shelf);
    assert.equal(actions,0);
    assert.equal(w.document.documentElement.outerHTML,before);
    w.close();
  }
});
test('sensitive pages and blocking dialogs do not return page details',()=>{
  for (const path of ['/login','/checkout','/account/billing','/oauth/callback','/sign-in','/payment']){
    const w=page('<input type="search">','https://example.org'+path);
    assert.equal(JSON.stringify(pageCheck(w)),'{"restricted":true}');
    w.close();
  }
  for(const html of ['<input type="password">','<input autocomplete="one-time-code">','<input autocomplete="cc-number">']){
    assert.equal(JSON.stringify(pageCheck(page(html))),'{"restricted":true}');
  }
  const w=page('<dialog open style="opacity:1">Hidden detail</dialog><video></video>');
  assert.equal(JSON.stringify(pageCheck(w)),'{"obstructed":true}');
});
test('page health separates playing, paused, muted, provider denial and hidden players without invoking transport',()=>{
  const w=page('<video></video><ytmusic-player><video></video></ytmusic-player>','https://music.youtube.com/watch?v=abc');
  const [other,v]=Array.from(w.document.querySelectorAll('video'),el=>media(el));
  other.muted=true;
  v.requestPictureInPicture=()=>assert.fail('PiP invoked');
  v.pause=v.play=()=>assert.fail('transport invoked');
  assert.ok(pageCheck(w,true).pip && pageCheck(w,true).audio);
  v.disablePictureInPicture=true;
  v.muted=true;
  assert.equal(pageCheck(w,true).pip,false);
  assert.equal(pageCheck(w,true).audio,false);
  v.paused=true;
  assert.equal(pageCheck(w,true).playing,false);
  assert.equal(pageCheck(w,true).video,true);
  v.hidden=true;
  assert.equal(pageCheck(w,true).video,false);
  assert.equal(pageCheck(w).playing,true);
});
test('disabled, read-only and offscreen search controls do not produce a positive observation',()=>{
  const w=page('<input type="search" readonly><input type="search" disabled><button aria-label="Search"></button>');
  w.document.querySelector('button').getBoundingClientRect=()=>({width:40,height:40,top:-80,bottom:-40,left:0,right:40});
  const flags=pageCheck(w);
  assert.equal(flags.search,false);
  assert.equal(flags.launcher,false);
});

test('all registered hosts keep account surfaces out of search, shortcuts and page checks', async () => {
  const {platforms} = require('../../QuietFeed/Filtering/rules.json');
  for (const provider of platforms) {
    const w = page('<input type="search" value="original"><nav><button>My List</button></nav>', provider.base_url);
    try {
      const input = w.document.querySelector('input');
      let events = 0;
      input.oninput = () => events++;
      w.history.replaceState({}, '', '/browse?title=account#billing');
      assert.deepEqual(siteItems(w), ['Watchlist'], provider.id);
      assert.equal(await siteSearch(w, ''), true, provider.id);
      input.blur();
      for (const route of ['/account/billing', '/authorize', '/en/reset-password', '/#/wallet', '/%61ccount', '/oauth2/consent', '/billing', '/bad%/route']) {
        w.history.replaceState({}, '', route);
        assert.equal(await siteSearch(w, 'private'), false, provider.id + route);
        assert.deepEqual(siteItems(w), [], provider.id + route);
        assert.equal(pageCheck(w).restricted, true, provider.id + route);
      }
      assert.equal(events, 0);
      assert.equal(input.value, 'original');
    } finally { w.close(); }
  }
});

test('sensitive forms appearing after discovery invalidate pending shortcut selections', async () => {
  for (const attr of ['type="password"', 'autocomplete="section-login one-time-code"',
    'autocomplete="section-pay billing cc-number"', 'autocomplete="CURRENT-PASSWORD"']) {
    const w = page('<nav><button>My List</button></nav><input type="search">','https://www.netflix.com/browse');
    try {
      let clicks = 0;
      w.document.querySelector('button').onclick = () => clicks++;
      assert.deepEqual(siteItems(w), ['Watchlist']);
      w.document.body.insertAdjacentHTML('beforeend', '<form><input '+attr+'></form>');
      assert.deepEqual(siteItems(w,false,'Watchlist'), []);
      assert.equal(pageCheck(w).restricted, true);
      assert.equal(await siteSearch(w,'private'), false);
      w.document.querySelector('form').remove();
      assert.deepEqual(siteItems(w,false,'Watchlist'), []);
      assert.equal(clicks,0);
    } finally { w.close(); }
  }
});

test('provider focus opening a verification form stops handoff before writing any query',async()=>{
  const w=page('<ytm-searchbox><input type="search"></ytm-searchbox>','https://m.youtube.com/');
  try {
    const field=w.document.querySelector('input');
    field.onfocus=()=>w.document.body.insertAdjacentHTML('beforeend','<input autocomplete="one-time-code">');
    assert.equal(await siteSearch(w,'private'),false);
    assert.equal(field.value,'');
    assert.equal(w.document.querySelector('style'),null);
  } finally { w.close(); }
});

test('social navigation remains available on ordinary pages and stops at account routes', () => {
  for (const host of ['www.instagram.com','www.facebook.com','www.reddit.com']) {
    const w=page('<nav><a href="/messages">Messages</a></nav>', 'https://'+host+'/feed');
    try {
      let clicks=0;
      w.document.querySelector('a').onclick=e=>{ e.preventDefault(); clicks++; };
      assert.deepEqual(siteItems(w,true),['Messages']);
      assert.deepEqual(siteItems(w,true,'Messages'),['Messages']);
      w.history.pushState({},'','/accounts/security');
      assert.deepEqual(siteItems(w,true),[]);
      assert.equal(clicks,1);
    } finally { w.close(); }
  }
});

const dockFixtures = [
  ['spotify', 'open.spotify.com', '<footer data-testid="now-playing-bar"><b data-testid="context-item-info-title">Song</b><button data-testid="control-button-playpause">Play</button></footer>'],
  ['amazon_music', 'music.amazon.com', '<div id="transport"><b id="nowPlayingTitle">Song</b><button id="playPauseButton">Play</button></div>'],
  ['pandora', 'www.pandora.com', '<div class="Tuner"><b data-qa="playing_track_title">Song</b><button data-qa="play_button">Play</button></div>'],
  ['youtube_music', 'music.youtube.com', '<ytmusic-player-bar><b class="title">Song</b><button id="play-pause-button">Play</button></ytmusic-player-bar>']
];
for (const [service,host,html] of dockFixtures) {
  test('QF-243 '+service+' does not use session metadata to resolve competing track titles',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    Object.defineProperty(w.navigator,'mediaSession',{value:{metadata:{title:'Song',artist:'Artist'}}});
    const before=JSON.parse(await command(w,service,'inspect'));
    const current=w.document.body.firstElementChild.querySelector('b');
    const stale=current.cloneNode(true);
    stale.textContent='Previous song';
    current.before(stale);
    let clicks=0;
    w.document.addEventListener('click',()=>clicks++);
    assert.equal(await command(w,service,'toggle',0,before.token),null);
    assert.equal(await command(w,service,'inspect'),null);
    assert.equal(clicks,0);
    stale.hidden=true;
    const recovered=JSON.parse(await command(w,service,'inspect'));
    assert.equal(recovered.title,'Song');
    assert.notEqual(recovered.token,before.token);
    assert.equal(await command(w,service,'toggle',0,recovered.token),'ok');
    assert.equal(clicks,1);
  });
  test('QF-243 '+service+' refuses two simultaneously visible track titles',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const bar=w.document.body.firstElementChild;
    const current=bar.querySelector('b');
    const stale=current.cloneNode(true);
    stale.textContent='Previous song';
    current.before(stale);
    assert.equal(await command(w,service,'inspect'),null);
    stale.hidden=true;
    const state=JSON.parse(await command(w,service,'inspect'));
    assert.equal(state.title,'Song');
  });
}
for (const [service, host, html] of dockFixtures) {
  test(service+' dock rejects a stale command after identical player replacement', async t => {
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const inspect=async()=>JSON.parse(await command(w,service,'inspect')).token;
    let taps=0;
    w.document.addEventListener('click',()=>taps++);
    const token=await inspect();
    assert.equal(await inspect(),token);
    const player=w.document.body.firstElementChild;
    player.replaceWith(player.cloneNode(true));
    assert.equal(await command(w,service,'toggle',0,token),null);
    const fresh=await inspect();
    assert.notEqual(fresh,token);
    assert.equal(await command(w,service,'toggle',0,token),null);
    assert.equal(await command(w,service,'toggle',0,fresh),'ok');
    assert.equal(taps,1);
  });

  test(service+' dock tokens stay local to one page and observed track generation', async t => {
    const w=page(html,'https://'+host+'/');
    const other=page(html,'https://'+host+'/');
    t.after(()=>{w.close(); other.close();});
    const inspect=async win=>JSON.parse(await command(win,service,'inspect')).token;
    const old=await inspect(w);
    await inspect(other);
    assert.equal(await command(other,service,'toggle',0,old),null);
    const title=w.document.querySelector('b');
    title.textContent='Second';
    await inspect(w);
    title.textContent='Song';
    const current=await inspect(w);
    assert.notEqual(current,old);
    assert.equal(await command(w,service,'toggle',0,old),null);
    w.dispatchEvent(new w.Event('pagehide'));
    assert.equal(await command(w,service,'toggle',0,current),null);
  });
}

test('music dock invalidates a snapshot across a blocked page or missing transport', async t => {
  const [service,host,html]=dockFixtures[0];
  const w=page(html,'https://'+host+'/');
  t.after(()=>w.close());
  const inspect=async()=>JSON.parse(await command(w,service,'inspect'));
  const first=await inspect();
  w.history.replaceState({},'','/account/billing');
  assert.equal(await inspect(),null);
  w.history.replaceState({},'','/');
  assert.equal(await command(w,service,'toggle',0,first.token),null);
  const second=await inspect();
  const toggle=w.document.querySelector('button');
  toggle.hidden=true;
  assert.equal(await inspect(),null);
  toggle.hidden=false;
  assert.equal(await command(w,service,'toggle',0,second.token),null);
  const fresh=await inspect();
  assert.equal(await command(w,service,'toggle',0,fresh.token),'ok');
});

for (const skip of ['previous','next']) {
  test('YouTube Music rejects an unfinished seek immediately after '+skip+' before metadata updates', async t => {
    const [service,host,html]=dockFixtures[3];
    const w=page(html+'<ytmusic-player><video></video></ytmusic-player>', 'https://'+host+'/');
    t.after(()=>w.close());
    const bar=w.document.querySelector('ytmusic-player-bar');
    bar.insertAdjacentHTML('beforeend','<button class="'+skip+'-button"></button>');
    const video=media(w.document.querySelector('video'));
    Object.defineProperties(video,{duration:{value:180},seekable:{value:{length:1,start:()=>0,end:()=>180}}});
    const inspect=async()=>JSON.parse(await command(w,service,'inspect')).token;
    const original=await inspect();
    const missing=skip==='previous' ? 'next' : 'previous';
    assert.equal(await command(w,service,missing,0,original),null);
    assert.equal(await inspect(),original);
    assert.equal(await command(w,service,skip,0,original),'ok');
    let lateClicks=0;
    bar.addEventListener('click',()=>lateClicks++);
    assert.equal(await command(w,service,'toggle',0,original),null);
    assert.equal(await command(w,service,skip,0,original),null);
    assert.equal(await command(w,service,'seek',90,original),null);
    assert.equal(lateClicks,0);
    assert.equal(video.currentTime,0);
    const fresh=await inspect();
    assert.notEqual(fresh,original);
    assert.equal(await command(w,service,'seek',32,fresh),'ok');
    assert.equal(video.currentTime,32);
    assert.equal(await command(w,service,'toggle',0,fresh),'ok');
    assert.equal(lateClicks,1);
  });
}

test('YouTube Music rejects a stale seek after video replacement but tolerates clock progress', async t => {
  const [service,host,html]=dockFixtures[3];
  const w=page(html+'<ytmusic-player><video></video></ytmusic-player>','https://'+host+'/');
  t.after(()=>w.close());
  const prepare=v=>Object.defineProperties(media(v),{
    duration:{value:180},seekable:{value:{length:1,start:()=>0,end:()=>180}}
  });
  const first=prepare(w.document.querySelector('video'));
  const inspect=async()=>JSON.parse(await command(w,service,'inspect')).token;
  const token=await inspect();
  first.currentTime=17;
  assert.equal(await inspect(),token);
  const replacement=prepare(first.cloneNode(true));
  first.replaceWith(replacement);
  assert.equal(await command(w,service,'seek',90,token),null);
  assert.equal(replacement.currentTime,0);
  assert.equal(await command(w,service,'seek',90,await inspect()),'ok');
  assert.equal(replacement.currentTime,90);
});

test('pending mini-player play checks the original session again when playback resolves',async()=>{
  for(const change of [
    (w,v)=>v.currentSrc='replacement',
    (w,v)=>v.remove(),
    w=>{w.eval(miniScript(false,false)); w.eval(mini);},
    w=>w.history.pushState({},'','/another'),
    (w,v)=>v.webkitDisplayingFullscreen=true
  ]){
    const w=page('<video></video>','https://m.youtube.com/watch?v=abc');
    try {
      const v=media(w.document.querySelector('video'),true);
      let finish;
      v.play=()=>new Promise(resolve=>{finish=resolve;});
      assert.equal(w.eval(mini),true);
      const pending=miniStatus(w,true);
      change(w,v);
      v.paused=false;
      finish();
      assert.equal(await pending,false);
    } finally { w.close(); }
  }
});

test('mini-player leaves transport to fullscreen, PiP and recycled previews',async()=>{
  for(const change of [
    (w,v)=>v.webkitDisplayingFullscreen=true,
    (w,v)=>v.webkitPresentationMode='picture-in-picture',
    (w,v)=>Object.defineProperty(w.document,'pictureInPictureElement',{value:v}),
    (w,v)=>Object.defineProperty(w.document,'fullscreenElement',{value:v}),
    (w,v)=>v.dataset.preview='true',
    (w,v)=>v.dataset.testid='preview'
  ]){
    const w=page('<video></video>','https://www.twitch.tv/example');
    try {
      const v=media(w.document.querySelector('video'));
      let taps=0;
      v.pause=()=>taps++;
      assert.equal(w.eval(mini),true);
      change(w,v);
      assert.equal(await miniStatus(w,true),false);
      assert.equal(taps,0);
    } finally { w.close(); }
  }
});

test('YouTube background entry only resumes the original pinned video',()=>{
  for(const switchSession of [false,true]){
    const w=page('<video></video><video></video>','https://m.youtube.com/watch?v=abc');
    try {
      const [first,other]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
      const plays=[];
      for (const v of [first,other]) v.play=async()=>{plays.push(v);};
      assert.equal(w.eval(mini),true);
      w.eval(remember);
      if(switchSession){
        w.eval(miniScript(false,false));
        w.eval(mini);
      }
      first.paused=other.paused=true;
      assert.equal(enter(w,true),switchSession?0:1);
      assert.deepEqual(plays,switchSession?[]:[first]);
      assert.equal(enter(w,true),0);
    } finally { w.close(); }
  }
});

test('Twitch background entry drops a stream recycled into a preview',()=>{
  for(const before of [false,true]){
    const w=page('<video></video>','https://www.twitch.tv/example');
    try {
      const v=media(w.document.querySelector('video'));
      if (before) v.dataset.testid='preview';
      w.eval(rememberFor(true));
      if (!before) v.dataset.preview='true';
      assert.equal(enter(w),0);
    } finally { w.close(); }
  }
});

const socialSites = require('../../QuietFeed/Filtering/rules.json').platforms
  .filter(p=>['x','threads','linkedin'].includes(p.id));
for (const {id,base_url} of socialSites) {
  test(id+' website search skips feed fields and offscreen copies of the header',async t=>{
    const w=page('<article><input placeholder="Search people" value="draft"></article>'+
      '<input type="search" id="old"><header><input type="search" id="global"></header>',base_url);
    t.after(()=>w.close());
    const old=w.document.querySelector('#old');
    old.getBoundingClientRect=()=>({left:0,right:200,top:-60,bottom:-20,width:200,height:40});
    const updated=[];
    w.document.addEventListener('input',e=>updated.push(e.target.id));
    assert.equal(await siteSearch(w,'topic'),true);
    assert.deepEqual(updated,['global']);
    assert.equal(w.document.querySelector('article input').value,'draft');
    assert.equal(old.value,'');
  });

  test(id+' social navigation ignores feed links and rechecks a link moved into a feed',t=>{
    // A link inside a non-empty editor is now covered by the unsent-draft test below.
    const w=page('<div role="feed"><a href="/post">Saved</a></div><nav><a href="/alerts">Notifications</a></nav>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    assert.deepEqual(siteItems(w,true),['Notifications']);
    w.document.querySelector('[role="feed"]').append(w.document.querySelector('nav a'));
    assert.deepEqual(siteItems(w,true,'Notifications'),[]);
    assert.equal(clicks,0);
  });

  test(id+' an open post editor blocks search and invalidates a pending shortcut',async t=>{
    const w=page('<nav><a href="/inbox">Messages</a></nav><input type="search">',base_url);
    t.after(()=>w.close());
    assert.deepEqual(siteItems(w,true),['Messages']);
    w.document.body.insertAdjacentHTML('beforeend','<div role="dialog"><textarea>draft</textarea><input placeholder="Search people"></div>');
    assert.equal(await siteSearch(w,'topic'),false);
    assert.deepEqual(siteItems(w,true,'Messages'),[]);
    assert.ok([...w.document.querySelectorAll('input')].every(input=>!input.value));
    assert.equal(w.document.querySelector('textarea').value,'draft');
  });
}

for (const {id,base_url} of socialSites) {
  test(id+' an unsent inline draft hides navigation shortcuts until it is cleared',t=>{
    const w=page('<nav><a href="/messages">Messages</a></nav>'+
      '<div role="textbox" contenteditable="true" id="post"><p>half-written post</p></div>'+
      '<textarea id="reply"></textarea>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    const post=w.document.querySelector('#post'), reply=w.document.querySelector('#reply');
    assert.deepEqual(siteItems(w,true),[]);
    // Empty composers keep only placeholders, line breaks or zero-width characters.
    post.innerHTML='<p><br></p>​';
    assert.deepEqual(siteItems(w,true),['Messages']);
    // Typing after the menu opened must not let the selection navigate away.
    reply.value='reply in progress';
    assert.deepEqual(siteItems(w,true,'Messages'),[]);
    assert.equal(clicks,0);
    assert.equal(reply.value,'reply in progress');
    reply.value='';
    assert.deepEqual(siteItems(w,true),['Messages']);
    assert.deepEqual(siteItems(w,true,'Messages'),['Messages']);
    assert.equal(clicks,1);
  });

  test(id+' website search keeps an unsent draft by not following a search link',async t=>{
    const w=page('<textarea>reply in progress</textarea><nav><a href="/search" aria-label="Search">Search</a></nav>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    assert.equal(await siteSearch(w,'topic'),false);
    assert.equal(clicks,0);
    assert.equal(w.document.querySelector('textarea').value,'reply in progress');
    // A search overlay in the same page leaves the draft where it is.
    w.document.querySelector('nav').innerHTML='<button aria-label="Search"></button><input type="search" hidden>';
    w.document.querySelector('nav button').onclick=()=>{w.document.querySelector('nav input').hidden=false;};
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(w.document.querySelector('nav input').value,'topic');
    assert.equal(w.document.querySelector('textarea').value,'reply in progress');
  });
}

test('a dismissed dialog left hidden in the page does not block media controls',async()=>{
  for (const closed of [
    '<div role="dialog" aria-modal="true" hidden></div>',
    '<div style="display:none"><div role="dialog" aria-modal="true"></div></div>',
    '<div inert><div role="dialog" aria-modal="true"></div></div>',
    '<div aria-hidden="true"><dialog open></dialog></div>'
  ]) {
    const w=page(closed+'<video></video>');
    const v=media(w.document.querySelector('video'));
    v.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=v;};
    assert.equal(w.eval(miniScript(true,false)),true,closed);
    assert.equal(await miniStatus(w),true,closed);
    assert.equal(w.eval(miniScript(false,false)),true);
    w.document.pictureInPictureEnabled=true;
    assert.equal(await startPiP(w),true,closed);
    const player='<div class="Tuner" id="transport"><button aria-label="Play"></button><span data-qa="playing_track_title" id="nowPlayingTitle">Title</span></div>';
    assert.notEqual(await command(page(closed+player,'https://www.pandora.com'),'pandora','inspect'),null,closed);
    w.close();
  }
  // A dialog that is still showing keeps blocking, including one sized only by its fixed content.
  const w=page('<div role="dialog" aria-modal="true" style="height:0"></div><video></video>');
  media(w.document.querySelector('video'));
  assert.equal(w.eval(miniScript(true,false)),false);
});

test('search only writes inside an active provider search dialog',async t=>{
  const w=page('<input type="search"><dialog open aria-label="Search"><input type="search" id="active"></dialog>','https://x.com/');
  t.after(()=>w.close());
  assert.equal(await siteSearch(w,'topic'),true);
  assert.equal(w.document.querySelector('#active').value,'topic');
  assert.equal(w.document.querySelector('input').value,'');
});

test('a search launcher in a feed cannot receive a website handoff',async t=>{
  const w=page('<div role="feed"><button aria-label="Search"></button></div>','https://www.threads.com/');
  t.after(()=>w.close());
  let taps=0;
  w.document.querySelector('button').onclick=()=>taps++;
  assert.equal(await siteSearch(w,'topic'),false);
  assert.equal(taps,0);
});

test('a recipient picker opened during focus cannot receive a pending search',async t=>{
  const w=page('<header><input type="search"></header>','https://www.linkedin.com/');
  t.after(()=>w.close());
  const input=w.document.querySelector('input');
  input.onfocus=()=>{
    const dialog=w.document.createElement('div');
    dialog.setAttribute('role','dialog');
    dialog.setAttribute('aria-label','New message');
    dialog.innerHTML='<input type="search" placeholder="Search people">';
    w.document.body.append(dialog);
  };
  assert.equal(await siteSearch(w,'topic'),false);
  assert.equal(await siteSearch(w,'topic'),false);
  assert.ok([...w.document.querySelectorAll('input')].every(el=>!el.value));
});

test('a hidden draft does not block a visible search or navigation',async t=>{
  const w=page('<div role="dialog" hidden><textarea>draft</textarea></div>'+
    '<header><input type="search"><a href="/activity">Activity</a></header>','https://www.threads.com/');
  t.after(()=>w.close());
  assert.equal(await siteSearch(w,'topic'),true);
  assert.deepEqual(siteItems(w,true),['Notifications']);
  assert.equal(w.document.querySelector('textarea').value,'draft');
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms
  .filter(p=>['facebook','instagram','x','threads','reddit','tiktok','linkedin'].includes(p.id))) {
  test('QF-242 '+id+' ignores a retained draft in a fully transparent composer',t=>{
    const w=page('<div id="composer" style="opacity:0"><textarea>unfinished reply</textarea></div>'+
      '<nav><a href="/messages">Messages</a></nav>',base_url);
    t.after(()=>w.close());
    const wrapper=w.document.querySelector('#composer');
    const draft=w.document.querySelector('textarea');
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    assert.deepEqual(siteItems(w,true),['Messages']);
    wrapper.style.opacity='1';
    assert.deepEqual(siteItems(w,true,'Messages'),[]);
    assert.equal(clicks,0);
    assert.equal(draft.value,'unfinished reply');
  });
}

const playerWrappers = {
  netflix:'data-uia="player"',
  amazon_prime:'class="atvwebplayersdk-player-container"',
  disney_plus:'data-testid="video-player"'
};
for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!Object.hasOwn(playerWrappers,id)) continue;
  const wrap=body=>'<div '+playerWrappers[id]+'>'+body+'</div>';
  const player=wrap('<video></video><div role="toolbar"><button>Next Episode</button></div>');

  for (const transition of ['popstate','pagehide','URL mismatch']) {
    test(id+' expires pending episode controls after '+transition,t=>{
      const w=page(player,base_url);
      t.after(()=>w.close());
      media(w.document.querySelector('video'));
      let clicks=0;
      w.document.onclick=()=>clicks++;
      const original=w.location.href;
      assert.deepEqual(siteItems(w),['Next Episode']);
      if (transition==='URL mismatch') {
        w.history.pushState({},'','/browse');
        assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
        w.history.replaceState({},'',original);
      } else {
        w.dispatchEvent(new w.Event(transition));
      }
      assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
      assert.equal(clicks,0);
      assert.deepEqual(siteItems(w,false,'','new'),['Next Episode']);
      assert.deepEqual(siteItems(w,false,'Next Episode','scan'),[]);
      assert.deepEqual(siteItems(w,false,'Next Episode','new'),['Next Episode']);
      assert.equal(clicks,1);
    });
  }

  test(id+' rejects an episode shortcut after the video changes under the same toolbar',t=>{
    const w=page(player,base_url);
    t.after(()=>w.close());
    const video=media(w.document.querySelector('video'));
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Next Episode']);
    video.currentSrc='second';
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.deepEqual(siteItems(w),['Next Episode']);
    const replacement=media(video.cloneNode());
    replacement.currentSrc='second';
    video.replaceWith(replacement);
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,0);
    assert.deepEqual(siteItems(w),['Next Episode']);
    replacement.currentTime=20;
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks,1);
  });

  test(id+' ignores preview players and offscreen episode buttons',t=>{
    const w=page('<div data-preview="true">'+player+'</div>'+player+player,base_url);
    t.after(()=>w.close());
    const buttons=w.document.querySelectorAll('button');
    buttons[1].getBoundingClientRect=()=>({width:100,height:30,top:-90,bottom:-60,left:0,right:100});
    const clicks=[];
    w.document.onclick=e=>clicks.push(e.target);
    assert.deepEqual(siteItems(w),['Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks.length,1);
    assert.equal(clicks[0]===buttons[2],true);
  });

  test(id+' profile dialog invalidates a pending episode shortcut',t=>{
    const w=page(player,base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Next Episode']);
    w.document.body.insertAdjacentHTML('beforeend','<div role="dialog" aria-label="Profiles">Choose a profile</div>');
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    w.document.querySelector('[role="dialog"]').hidden=true;
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,0);
    assert.deepEqual(siteItems(w),['Next Episode']);
  });

  test(id+' a closed episode panel kept in the player does not hide playback shortcuts',t=>{
    // The site hides the panel, with its trailer, instead of removing it.
    const w=page('<style>.closed{display:none}</style>'+wrap('<video id="main"></video>'+
      '<div role="dialog" aria-label="Episodes" class="panel"><video id="trailer"></video></div>'+
      '<div role="toolbar"><button>Next Episode</button></div>')+
      '<div role="dialog" aria-modal="true" aria-label="Profiles" hidden>Who is watching?</div>',base_url);
    t.after(()=>w.close());
    w.document.querySelectorAll('video').forEach(v=>media(v));
    let clicks=0;
    w.document.onclick=()=>clicks++;
    const panel=w.document.querySelector('.panel');
    // While the panel shows, nothing behind it is offered.
    assert.deepEqual(siteItems(w),[]);
    panel.classList.add('closed');
    assert.deepEqual(siteItems(w),['Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks,1);
    // Reopening it between discovery and selection invalidates the shortcut.
    assert.deepEqual(siteItems(w),['Next Episode']);
    panel.classList.remove('closed');
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,1);
  });

  test(id+' the mini-player and Picture in Picture skip a trailer in a closed panel',async t=>{
    const w=page('<style>.closed{display:none}</style>'+wrap('<video id="main"></video>'+
      '<div role="dialog" aria-modal="true" class="closed"><video id="trailer"></video></div>'),base_url);
    t.after(()=>w.close());
    const [main,trailer]=[...w.document.querySelectorAll('video')].map(v=>media(v));
    trailer.getBoundingClientRect=()=>({width:0,height:0,left:0,right:0,top:0,bottom:0});
    main.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=main;};
    trailer.requestPictureInPicture=async()=>assert.fail('trailer selected');
    assert.equal(w.eval(miniScript(true,true)),true);
    assert.equal(w.document.querySelector('.quietfeed-mini-player-video'),main);
    assert.equal(w.eval(miniScript(false,true)),true);
    assert.equal(await startPiP(w),true);
  });
}

test('moving the same episode toolbar between player roots invalidates its selection',t=>{
  const w=page('<div class="video-player"><div role="toolbar"><button>Skip Recap</button></div></div>'+
    '<div class="video-player"></div>','https://www.disneyplus.com/');
  t.after(()=>w.close());
  const toolbar=w.document.querySelector('[role="toolbar"]');
  const destination=w.document.querySelectorAll('.video-player')[1];
  assert.deepEqual(siteItems(w),['Skip Recap']);
  destination.append(toolbar);
  assert.deepEqual(siteItems(w,false,'Skip Recap'),[]);
  assert.deepEqual(siteItems(w),['Skip Recap']);
  assert.deepEqual(siteItems(w,false,'Skip Recap'),['Skip Recap']);
});

test('ambiguous video ownership suppresses transport without hiding library navigation',t=>{
  const w=page('<nav><a href="/my-list">My List</a></nav><div data-uia="player">'+
    '<video></video><video></video><button>Skip Intro</button></div>','https://www.netflix.com/');
  t.after(()=>w.close());
  assert.deepEqual(siteItems(w),['Watchlist']);
  const [first,second]=w.document.querySelectorAll('video');
  first.hidden=true;
  assert.deepEqual(siteItems(w),['Watchlist','Skip Intro']);
  second.dataset.preview='true';
  assert.deepEqual(siteItems(w,false,'Skip Intro'),[]);
  assert.deepEqual(siteItems(w),['Watchlist']);
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['hulu','hbo_max','paramount_plus','peacock'].includes(id)) continue;

  test(id+' preserves the subtitle filter during catalog search',async t=>{
    const w=page('<div role="tabpanel" aria-label="Audio &amp; Subtitles"><input type="search" value="local"></div>'+
      '<header><input type="search" aria-label="Search titles"></header>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'film'),true);
    assert.equal(w.document.querySelector('input').value,'local');
    assert.equal(w.document.querySelector('header input').value,'film');
  });

  test(id+' cancels a handoff when focus changes to audio language search',async t=>{
    const w=page('<input type="search" placeholder="Search titles">',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    input.onfocus=()=>{input.placeholder='Search audio languages';};
    assert.equal(await siteSearch(w,'film'),false);
    assert.equal(input.value,'');
  });

  test(id+' keeps a subtitle search dialog separate from catalog search',async t=>{
    const w=page('<header><input type="search"></header><div role="dialog" aria-labelledby="title">'+
      '<h2 id="title">Search subtitles</h2><input type="search"></div>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'film'),false);
    assert.ok(Array.from(w.document.querySelectorAll('input')).every(el=>!el.value));
  });

  test(id+' avoids reactivating a subtitle tab selected after inspection',t=>{
    const w=page('<div class="video-player"><video></video><button role="tab" aria-selected="false">Subtitles</button></div>',base_url);
    t.after(()=>w.close());
    media(w.document.querySelector('video'));
    const tab=w.document.querySelector('button');
    let clicks=0;
    tab.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Audio & Subtitles']);
    tab.setAttribute('aria-selected','true');
    assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),['Audio & Subtitles']);
    assert.equal(clicks,0);
    tab.setAttribute('aria-selected','false');
    assert.deepEqual(siteItems(w),['Audio & Subtitles']);
    assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),['Audio & Subtitles']);
    assert.equal(clicks,1);
  });

  test(id+' uses referenced labels for library and subtitle controls and rechecks them',t=>{
    const w=page('<span id="list">My List</span><nav><a href="/list" aria-labelledby="list"></a></nav>'+
      '<span id="audio">Audio and</span><span id="cc">Subtitles</span>'+
      '<div role="toolbar"><button aria-labelledby="audio cc"></button></div>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.addEventListener('click',e=>{e.preventDefault(); clicks++});
    assert.deepEqual(siteItems(w),['Watchlist','Audio & Subtitles']);
    assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),['Audio & Subtitles']);
    siteItems(w);
    w.document.getElementById('list').textContent='Remove from My List';
    w.document.querySelector('a').setAttribute('aria-label','My List');
    assert.deepEqual(siteItems(w,false,'Watchlist'),[]);
    w.document.getElementById('list').remove();
    assert.deepEqual(siteItems(w),['Audio & Subtitles']);
    assert.equal(clicks,1);
  });

  test(id+' excludes checked menu actions from library shortcuts',t=>{
    const w=page('<nav><button role="menuitemcheckbox" aria-checked="false">My Stuff</button></nav>',base_url);
    t.after(()=>w.close());
    assert.deepEqual(siteItems(w),[]);
  });

  test(id+' checks the referenced dialog title before sending a website search',async t=>{
    const w=page('<div role="dialog" aria-labelledby="title" aria-label="Search">'+
      '<h2 id="title">Choose profile</h2><input type="search"></div>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'film'),false);
    assert.equal(w.document.querySelector('input').value,'');
    w.document.querySelector('div').removeAttribute('aria-label');
    w.document.querySelector('h2').textContent='Search titles';
    assert.equal(await siteSearch(w,'film'),true);
    assert.equal(w.document.querySelector('input').value,'film');
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['hulu','hbo_max','paramount_plus','peacock'].includes(id)) continue;

  test(id+' an episode drawer slid out of view releases shortcuts, the mini-player and Picture in Picture',async t=>{
    // Slide-out drawers often stay mounted and move offscreen when closed.
    const w=page('<div class="video-player"><video></video><div role="toolbar"><button>Next Episode</button></div></div>'+
      '<div role="dialog" aria-modal="true" aria-label="Episodes"><button>Season 1</button></div>',base_url);
    t.after(()=>w.close());
    const video=media(w.document.querySelector('video'));
    video.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=video;};
    const drawer=w.document.querySelector('[role="dialog"]');
    const at=left=>{drawer.getBoundingClientRect=()=>({width:320,height:600,top:0,bottom:600,left,right:left+320});};
    let clicks=0;
    w.document.onclick=()=>clicks++;
    at(w.innerWidth-320);
    assert.deepEqual(siteItems(w),[]);
    assert.equal(w.eval(miniScript(true,true)),false);
    at(w.innerWidth);
    assert.deepEqual(siteItems(w),['Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks,1);
    assert.equal(w.eval(miniScript(true,true)),true);
    assert.equal(await miniStatus(w),true);
    // Sliding back in while minimized hands control back to the page.
    at(w.innerWidth-320);
    assert.equal(await miniStatus(w),false);
    assert.equal(w.eval(miniScript(false,true)),true);
    at(-320);
    assert.equal(await startPiP(w),true);
  });

  test(id+' a zero-height modal wrapper at the top still counts as open',t=>{
    const w=page('<div class="video-player"><video></video><div role="toolbar"><button>Next Episode</button></div></div>'+
      '<div role="dialog" aria-modal="true" aria-label="Profiles"></div>',base_url);
    t.after(()=>w.close());
    media(w.document.querySelector('video'));
    w.document.querySelector('[role="dialog"]').getBoundingClientRect=()=>({width:390,height:0,top:0,bottom:0,left:0,right:390});
    assert.equal(w.eval(miniScript(true,true)),false);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['aha','etv_win','sun_nxt','zee5'].includes(id)) continue;

  test(id+' a language sheet faded out after closing releases shortcuts, the mini-player and Picture in Picture',async t=>{
    // Closed sheets stay mounted, transparent and untappable, on the sheet or on its wrapper.
    for (const sheet of [
      '<div role="dialog" aria-modal="true" aria-label="Audio language" class="sheet">',
      '<div class="backdrop"><div role="dialog" aria-modal="true" aria-label="Audio language">'
    ]) {
      const close=sheet.includes('backdrop') ? '</div></div>' : '</div>';
      const w=page('<style>.faded{opacity:0;pointer-events:none}.entering{opacity:0}</style>'+
        '<div class="video-player"><video></video><div role="toolbar"><button>Next Episode</button></div></div>'+
        sheet+'<button>Telugu</button>'+close,base_url);
      const video=media(w.document.querySelector('video'));
      video.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=video;};
      const target=w.document.querySelector(sheet.includes('backdrop') ? '.backdrop' : '.sheet');
      let clicks=0;
      w.document.onclick=()=>clicks++;
      assert.deepEqual(siteItems(w),[],sheet);
      assert.equal(w.eval(miniScript(true,true)),false,sheet);
      // A sheet that is still fading in takes taps and stays open.
      target.className=(target.className+' entering').trim();
      assert.deepEqual(siteItems(w),[],sheet);
      assert.equal(w.eval(miniScript(true,true)),false,sheet);
      target.classList.replace('entering','faded');
      assert.deepEqual(siteItems(w),['Next Episode'],sheet);
      assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode'],sheet);
      assert.equal(clicks,1);
      assert.equal(w.eval(miniScript(true,true)),true,sheet);
      assert.equal(await miniStatus(w),true,sheet);
      assert.equal(w.eval(miniScript(false,true)),true);
      assert.equal(await startPiP(w),true,sheet);
      w.close();
    }
  });


  test(id+' opens a referenced search button and fills its labeled field once',async t=>{
    const w=page('<header><span id="open">Open</span><span id="find">Search</span>'+
      '<button aria-labelledby="open find"></button><input hidden aria-labelledby="find"></header>',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    let events=0;
    w.document.querySelector('button').onclick=()=>{input.hidden=false};
    input.oninput=()=>events++;
    assert.equal(await siteSearch(w,'తెలుగు సినిమా'),true);
    assert.equal(input.value,'తెలుగు సినిమా');
    assert.equal(events,1);
  });

  test(id+' skips a mislabeled profile button and leaves playback navigation available',async t=>{
    const w=page('<span id="name">Switch profile</span><button title="Search" aria-labelledby="name"></button>'+
      '<nav><a href="/list">Watchlist</a></nav><div role="toolbar"><button>Next Episode</button></div>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.querySelector('button').onclick=()=>{clicks++; w.location.hash='/account'};
    assert.equal(await siteSearch(w,'film'),false);
    assert.equal(clicks,0);
    assert.deepEqual(siteItems(w),['Watchlist','Next Episode']);
  });

  test(id+' cancels a text handoff when focus changes the referenced label',async t=>{
    const w=page('<span id="label">Search movies</span><input placeholder="Search" aria-labelledby="label">',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    input.onfocus=()=>{w.document.getElementById('label').textContent='Profile name'};
    assert.equal(await siteSearch(w,'film'),false);
    assert.equal(input.value,'');
  });
}

test('empty and partial label references cannot select unrelated text fields or launchers',async t=>{
  const w=page('<span id="find">Search</span><input aria-labelledby=" "><input aria-labelledby="find missing">'+
    '<button aria-labelledby=""></button><button aria-labelledby="missing find"></button>');
  t.after(()=>w.close());
  let clicks=0;
  w.document.onclick=()=>{clicks++; w.location.hash='/account'};
  assert.equal(await siteSearch(w,'film'),false);
  assert.equal(clicks,0);
  for (const input of w.document.querySelectorAll('input')) assert.equal(input.value,'');
});

test('explicit search fields retain localized accessible names',async t=>{
  const w=page('<span id="local">వెతకండి</span><input type="search" aria-labelledby="local">');
  t.after(()=>w.close());
  assert.equal(await siteSearch(w,'సినిమా'),true);
  assert.equal(w.document.querySelector('input').value,'సినిమా');
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['apple_tv','tubi','pluto_tv'].includes(id)) continue;

  test(id+' refuses mini mode when WebKit already owns the video presentation',t=>{
    const w=page('<video></video>',base_url);
    t.after(()=>w.close());
    const v=media(w.document.querySelector('video'));
    for (const mode of ['picture-in-picture','fullscreen']) {
      v.webkitPresentationMode=mode;
      assert.equal(w.eval(miniScript(true,true)),false);
      assert.equal(w.document.querySelector('style'),null);
    }
  });

  test(id+' drops mini controls when the same video becomes a loop or ad',async t=>{
    const w=page('<main><video></video></main>',base_url);
    t.after(()=>w.close());
    const v=media(w.document.querySelector('video'));
    let taps=0;
    v.pause=()=>taps++;
    assert.equal(w.eval(miniScript(true,true)),true);
    for (const marker of ['ad-showing','ad-interrupting','loop']) {
      v.loop=marker==='loop';
      v.parentElement.classList.add(marker);
      assert.equal(await miniStatus(w,true),false);
      assert.equal(taps,0);
      v.loop=false;
      v.parentElement.classList.remove(marker);
      assert.equal(await miniStatus(w),true);
    }
  });

  test(id+' rejects pending mini play after the provider changes to a loop',async t=>{
    const w=page('<video></video>',base_url);
    t.after(()=>w.close());
    const v=media(w.document.querySelector('video'));
    assert.equal(w.eval(miniScript(true,true)),true);
    v.paused=true;
    v.play=async()=>{v.paused=false; v.loop=true};
    assert.equal(await miniStatus(w,true),false);
  });

  test(id+' navigation leaves search and guide controls available after expansion',async t=>{
    const w=page('<nav><a href="/guide">Channel Guide</a></nav><input type="search"><video></video>',base_url);
    t.after(()=>w.close());
    media(w.document.querySelector('video'));
    assert.equal(w.eval(miniScript(true,true)),true);
    w.history.pushState({},'','/guide');
    assert.equal(await miniStatus(w),false);
    assert.equal(w.eval(miniScript(false,true)),true);
    assert.deepEqual(siteItems(w),['Live TV']);
    assert.equal(await siteSearch(w,'sport'),true);
  });
}

test('a second inline video cannot take over while another is in Picture in Picture',t=>{
  const w=page('<video></video><video></video>');
  t.after(()=>w.close());
  const [first,second]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  first.webkitPresentationMode='picture-in-picture';
  assert.equal(w.eval(miniScript(true,true)),false);
  assert.equal(second.classList.contains('quietfeed-mini-player-video'),false);
  first.webkitPresentationMode='inline';
  assert.equal(w.eval(miniScript(true,true)),true);
});

test('non-streaming mini sessions still allow looping videos',async t=>{
  const w=page('<video loop></video>');
  t.after(()=>w.close());
  media(w.document.querySelector('video'));
  assert.equal(w.eval(mini),true);
  assert.equal(await miniStatus(w),true);
});

for (const [service,host,html] of dockFixtures) {
  test(service+' rejects an old dock token when the title link changes behind a stable album link',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const title=w.document.querySelector('b');
    title.insertAdjacentHTML('beforebegin','<a href="/album">Album</a>');
    title.innerHTML='<a href="/track?id=one">Song</a>';
    const inspect=async()=>JSON.parse(await command(w,service,'inspect'));
    const old=await inspect();
    assert.equal(JSON.stringify(old).includes('/track'),false);
    let clicks=0;
    w.document.onclick=()=>clicks++;
    title.firstElementChild.href='/track?id=two';
    assert.equal(await command(w,service,'toggle',0,old.token),null);
    assert.equal(clicks,0);
    const fresh=await inspect();
    assert.notEqual(fresh.token,old.token);
    assert.equal(await command(w,service,'toggle',0,fresh.token),'ok');
    assert.equal(clicks,1);
  });

  test(service+' invalidates music controls on account routes and credential forms',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const inspect=async()=>JSON.parse(await command(w,service,'inspect'));
    let clicks=0;
    w.document.onclick=()=>clicks++;
    for (const path of ['/#/account','/#!/billing','/%61uthorize','/bad%/route']) {
      w.history.replaceState({},'','/browse?q=account#billing');
      const old=await inspect();
      w.history.replaceState({},'',path);
      assert.equal(await command(w,service,'toggle',0,old.token),null,path);
      assert.equal(await inspect(),null);
      w.history.replaceState({},'','/browse?q=account#billing');
      assert.equal(await command(w,service,'toggle',0,old.token),null);
    }
    for (const attr of ['type="password"','autocomplete="section-auth one-time-code"','autocomplete="billing cc-number"']) {
      const old=await inspect();
      w.document.body.insertAdjacentHTML('beforeend','<input '+attr+'>');
      assert.equal(await command(w,service,'toggle',0,old.token),null);
      w.document.querySelector('input').remove();
      assert.equal(await command(w,service,'toggle',0,old.token),null);
    }
    assert.equal(clicks,0);
  });
}

const skipAttributes={
  spotify:['data-testid="control-button-skip-back"','data-testid="control-button-skip-forward"'],
  amazon_music:['id="previousButton"','id="nextButton"'],
  pandora:['data-qa="previous_button"','data-qa="skip_button"'],
  youtube_music:['class="previous-button"','class="next-button"']
};
for (const [service,host,html] of dockFixtures) {
  test(service+' rechecks the exact previous and next controls before a skip',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const bar=w.document.body.firstElementChild;
    const inspect=async()=>JSON.parse(await command(w,service,'inspect'));
    let clicks=0;
    w.document.onclick=()=>clicks++;
    for (const [i,action] of ['previous','next'].entries()) {
      bar.insertAdjacentHTML('beforeend','<button '+skipAttributes[service][i]+'></button>');
      const old=await inspect();
      assert.equal(old[action],true);
      bar.lastElementChild.replaceWith(bar.lastElementChild.cloneNode(true));
      assert.equal(await command(w,service,action,0,old.token),null);
      const fresh=await inspect();
      assert.notEqual(fresh.token,old.token);
      assert.equal(await command(w,service,action,0,fresh.token),'ok');
      assert.equal(clicks,i+1);
    }
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['twitch','crunchyroll'].includes(id)) continue;
  const label=id==='twitch' ? 'Live TV' : 'Episodes';

  test(id+' website search leaves chat search and drafts untouched',async t=>{
    const w=page('<div role="log"><input type="search" value="draft"></div>'+
      '<header><input type="search"></header>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'series'),true);
    assert.equal(w.document.querySelector('[role="log"] input').value,'draft');
    assert.equal(w.document.querySelector('header input').value,'series');
  });

  test(id+' ignores chat search buttons and navigation links',async t=>{
    const w=page('<div role="log"><button aria-label="Search"></button><a href="/post">'+label+'</a></div>'+
      '<nav><a href="/catalog">'+label+'</a></nav>',base_url);
    t.after(()=>w.close());
    const hits=[];
    w.document.onclick=e=>{e.preventDefault(); hits.push(e.target.pathname)};
    w.document.querySelector('button').onclick=()=>w.history.pushState({},'','/chat');
    assert.equal(await siteSearch(w,'show'),false);
    assert.deepEqual(siteItems(w),[label]);
    assert.deepEqual(siteItems(w,false,label),[label]);
    assert.deepEqual(hits,['/catalog']);
  });

  test(id+' cancels a shortcut moved into a chat log',t=>{
    const w=page('<div role="log"></div><a href="/catalog">'+label+'</a>',base_url);
    t.after(()=>w.close());
    assert.deepEqual(siteItems(w),[label]);
    w.document.querySelector('div').append(w.document.querySelector('a'));
    w.document.onclick=e=>e.preventDefault();
    assert.deepEqual(siteItems(w,false,label),[]);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['apple_tv','tubi','pluto_tv','crunchyroll'].includes(id)) continue;
  const player='<div class="video-player"><video></video><div role="toolbar"><button>Next Episode</button></div></div>';

  test(id+' a panel closed with visibility stays closed in mini mode until the site reopens it',async t=>{
    const w=page('<style>.closed{visibility:hidden}</style>'+player+
      '<div role="dialog" aria-modal="true" aria-label="Episodes" class="panel closed"><button>Season 1</button></div>',base_url);
    t.after(()=>w.close());
    const video=media(w.document.querySelector('video'));
    video.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=video;};
    const panel=w.document.querySelector('.panel');
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks,1);
    assert.equal(w.eval(miniScript(true,true)),true);
    // Mini mode hides the page with visibility as well; the closed panel must not end it.
    assert.equal(await miniStatus(w),true);
    assert.equal(await startPiP(w),true);
    w.document.pictureInPictureElement=null;
    // Reopening while minimized hands control back to the page.
    panel.classList.remove('closed');
    assert.equal(await miniStatus(w),false);
    // Closing it again restores the remembered state, so mini mode can continue.
    panel.classList.add('closed');
    assert.equal(await miniStatus(w),true);
    // A panel closed in a different way than before stays untrusted until mini mode restarts.
    panel.setAttribute('style','visibility:hidden');
    assert.equal(await miniStatus(w),false);
    assert.equal(w.eval(miniScript(false,true)),true);
    assert.equal(w.__quietFeedMiniClosedModals,undefined);
    assert.equal(w.eval(miniScript(true,true)),true);
    assert.equal(await miniStatus(w),true);
  });

  test(id+' hidden, offscreen and faded panels release controls; a visible one blocks',t=>{
    for (const [panel,open] of [
      ['<div role="dialog" aria-modal="true" hidden></div>',false],
      ['<div style="display:none"><div role="dialog" aria-modal="true"></div></div>',false],
      ['<div role="dialog" aria-modal="true" style="opacity:0;pointer-events:none"></div>',false],
      ['<div role="dialog" aria-modal="true" style="opacity:0"></div>',true],
      ['<div role="dialog" aria-modal="true"></div>',true]
    ]) {
      const w=page(player+panel,base_url);
      media(w.document.querySelector('video'));
      assert.deepEqual(siteItems(w),open ? [] : ['Next Episode'],panel);
      assert.equal(w.eval(miniScript(true,true)),!open,panel);
      w.close();
    }
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['youtube','twitch','reddit','facebook','instagram','tiktok'].includes(id)) continue;
  const socialPage=['reddit','facebook','instagram','tiktok'].includes(id);
  const faded='<div class="sheet-wrap" style="opacity:0;pointer-events:none">';

  test(id+' website search works after a comment or chat sheet fades out but stays in the page',async t=>{
    const w=page(faded+'<div role="dialog" aria-label="Comments"><div role="search"><input type="search" id="stale"></div>'+
      '<textarea>unsent reply</textarea></div></div><header><input type="search" id="live"></header>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'lofi'),true);
    assert.equal(w.document.getElementById('live').value,'lofi');
    assert.equal(w.document.getElementById('stale').value,'');
    assert.equal(w.document.querySelector('textarea').value,'unsent reply');
    // A sheet still fading in takes taps and keeps search out of the page behind it.
    w.document.querySelector('.sheet-wrap').style.pointerEvents='auto';
    w.document.getElementById('live').value='';
    assert.equal(await siteSearch(w,'lofi'),false);
    assert.equal(w.document.getElementById('live').value,'');
  });

  test(id+' closed sheets release shortcuts, the mini-player and Picture in Picture',async t=>{
    for (const sheet of [
      faded+'<div role="dialog" aria-modal="true" aria-label="Chat"></div></div>',
      '<div role="dialog" aria-modal="true" aria-label="Description" style="display:none"></div>',
      '<div role="dialog" aria-modal="true" aria-label="Comments" class="slid"></div>'
    ]) {
      const w=page('<nav><a href="/feed/subscriptions">Subscriptions</a><a href="/directory/following">Following</a>'+
        '<a href="/user/me/saved">Saved</a><a href="/live">Live TV</a></nav><main><video></video></main>'+sheet,base_url);
      const slid=w.document.querySelector('.slid');
      if (slid) slid.getBoundingClientRect=()=>({width:390,height:500,top:w.innerHeight,bottom:w.innerHeight+500,left:0,right:390});
      const video=media(w.document.querySelector('video'));
      video.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=video;};
      assert.notDeepEqual(siteItems(w,socialPage),[],sheet);
      assert.equal(w.eval(miniScript(true,false)),true,sheet);
      assert.equal(w.eval(miniScript(false,false)),true);
      assert.equal(await startPiP(w),true,sheet);
      w.close();
    }
  });
}

for (const marker of ['ad-showing','ad-interrupting']) {
  test('Crunchyroll rechecks episode controls during '+marker,t=>{
    const w=page('<nav><a href="/episodes">Episodes</a></nav><div class="video-player">'+
      '<video></video><button>Next Episode</button></div>','https://www.crunchyroll.com/watch/example');
    t.after(()=>w.close());
    let clicks=0;
    w.document.querySelector('button').onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Episodes','Next Episode']);
    const video=w.document.querySelector('video');
    video.classList.add(marker);
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,0);
    video.classList.remove(marker);
    video.parentElement.classList.add(marker);
    assert.deepEqual(siteItems(w),['Episodes']);
    video.parentElement.classList.remove(marker);
    assert.deepEqual(siteItems(w),['Episodes','Next Episode']);
  });
}

for (const before of [true,false]) {
  test('Twitch ignores ad-interrupting '+(before?'before capture':'after capture'),t=>{
    const w=page('<main><video></video></main>','https://www.twitch.tv/example');
    t.after(()=>w.close());
    const v=media(w.document.querySelector('video'));
    v.play=()=>assert.fail('forced playback');
    if (before) v.parentElement.classList.add('ad-interrupting');
    w.eval(rememberFor(true));
    v.parentElement.classList.toggle('ad-interrupting',!before);
    assert.equal(enter(w),0);
    assert.equal(v.paused,false);
  });
}

for (const host of ['m.youtube.com','music.youtube.com','www.reddit.com']) {
  for (const event of ['pagehide','popstate']) {
    test(host+' cancels delayed search on '+event+' even at the same URL',async t=>{
      const w=page('<button aria-label="Search"></button><input hidden type="search">','https://'+host+'/');
      t.after(()=>w.close());
      const field=w.document.querySelector('input');
      w.document.querySelector('button').onclick=()=>{
        w.dispatchEvent(new w.Event(event));
        field.hidden=false;
      };
      assert.equal(await siteSearch(w,'private'),false);
      assert.equal(field.value,'');
      assert.notEqual(w.document.activeElement,field);
      assert.equal(w.document.querySelector('style'),null);
      assert.equal(await siteSearch(w,'fresh'),true);
      assert.equal(field.value,'fresh');
      w.dispatchEvent(new w.Event('popstate'));
      assert.equal(w.document.querySelector('style'),null);
    });
  }
}

test('YouTube speed prefers the watch player over an earlier feed player',async t=>{
  const w=page('<div class="html5-video-player"><video></video></div>'+
    '<div id="movie_player"><video></video></div>','https://m.youtube.com/watch?v=test');
  t.after(()=>w.close());
  const [card,watch]=w.document.querySelectorAll('video');
  for (const v of [card,watch]) Object.defineProperty(media(v),'duration',{value:300});
  assert.equal(await command(w,'youtube','speed',1.5),'ok');
  assert.equal(card.playbackRate,1);
  assert.equal(watch.playbackRate,1.5);
});

test('YouTube speed ignores marked previews and ambiguous player replacements',async t=>{
  const w=page('<div id="movie_player"><video></video><video></video></div>','https://m.youtube.com/watch?v=test');
  t.after(()=>w.close());
  const [first,second]=w.document.querySelectorAll('video');
  for (const v of [first,second]) Object.defineProperty(media(v),'duration',{value:300});
  assert.equal(await command(w,'youtube','speed',2),null);
  first.dataset.preview='true';
  assert.equal(await command(w,'youtube','speed',2),'ok');
  assert.equal(first.playbackRate,1);
  assert.equal(second.playbackRate,2);
  second.closest('div').parentElement.classList.add('ad-interrupting');
  assert.equal(await command(w,'youtube','speed',1),null);
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['youtube','twitch','netflix'].includes(id)) continue;
  function pair(t) {
    const w=page('<video></video><video></video>',base_url);
    t.after(()=>w.close());
    const [first,second]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
    const calls=[];
    for (const v of [first,second]) v.requestPictureInPicture=async()=>{
      calls.push(v===first?'first':'second');
      w.document.pictureInPictureElement=v;
    };
    return {w,first,second,calls};
  }

  test(id+' PiP excludes a marked preview even when it is audible',async t=>{
    const {w,first,second,calls}=pair(t);
    first.dataset.testid='preview';
    second.muted=true;
    assert.equal(await startPiP(w),true);
    assert.deepEqual(calls,['second']);
  });

  test(id+' PiP stays on the pinned player when another video starts',async t=>{
    const {w,first,second,calls}=pair(t);
    first.paused=true;
    assert.equal(w.eval(miniScript(true,true)),true);
    first.style.setProperty('visibility','visible','important');
    first.paused=false;
    second.muted=true;
    assert.equal(await startPiP(w),true);
    assert.deepEqual(calls,['second']);
  });

  test(id+' PiP does not fall back after a pinned video changes or pauses',async t=>{
    const {w,first,second,calls}=pair(t);
    first.paused=true;
    assert.equal(w.eval(miniScript(true,true)),true);
    first.style.setProperty('visibility','visible','important');
    first.paused=false;
    second.paused=true;
    assert.equal(await startPiP(w),false);
    second.paused=false;
    second.currentSrc='replacement';
    assert.equal(await startPiP(w),false);
    second.remove();
    assert.equal(await startPiP(w),false);
    assert.deepEqual(calls,[]);
  });

  test(id+' PiP waits for WebKit presentation to end on a sibling player',async t=>{
    const {w,second,calls}=pair(t);
    for (const mode of ['fullscreen','picture-in-picture']) {
      second.webkitPresentationMode=mode;
      assert.equal(await startPiP(w),false);
    }
    assert.deepEqual(calls,[]);
    second.webkitPresentationMode='inline';
    assert.equal(await startPiP(w),true);
    assert.deepEqual(calls,['first']);
  });
}

function youtubeFullscreen(t) {
  const w=page('<div><video></video></div><video></video>','https://m.youtube.com/watch?v=one');
  t.after(()=>w.close());
  const changes=[];
  w.webkit={messageHandlers:{stillfeed:{postMessage:msg=>changes.push(msg.active)}}};
  w.eval(bundledScript('YoutubePresentation'));
  const [video,other]=w.document.querySelectorAll('video');
  video.dispatchEvent(new w.Event('webkitbeginfullscreen'));
  return {w,video,other,changes};
}

test('YouTube restores bars when a removed player loses its native exit event',async t=>{
  const {w,video,changes}=youtubeFullscreen(t);
  video.parentElement.remove();
  video.dispatchEvent(new w.Event('webkitendfullscreen'));
  await Promise.resolve();
  assert.deepEqual(changes,[true,false]);
});

test('YouTube accepts an inline mode change only from the active fullscreen player',t=>{
  const {w,video,other,changes}=youtubeFullscreen(t);
  const change=(v,mode)=>{
    v.webkitPresentationMode=mode;
    v.dispatchEvent(new w.Event('webkitpresentationmodechanged'));
  };
  change(other,'inline');
  change(video,'fullscreen');
  assert.deepEqual(changes,[true]);
  change(video,'inline');
  assert.deepEqual(changes,[true,false]);
  video.dispatchEvent(new w.Event('webkitendfullscreen'));
  assert.deepEqual(changes,[true,false]);
});

test('YouTube keeps bars hidden through reparenting and overlapping HTML fullscreen',async t=>{
  const {w,video,changes}=youtubeFullscreen(t);
  w.document.body.appendChild(video);
  await Promise.resolve();
  assert.deepEqual(changes,[true]);
  w.document.webkitFullscreenElement=w.document.body;
  video.remove();
  await Promise.resolve();
  assert.deepEqual(changes,[true]);
  w.document.webkitFullscreenElement=null;
  w.document.dispatchEvent(new w.Event('webkitfullscreenchange'));
  assert.deepEqual(changes,[true,false]);
});

test('YouTube hands off fullscreen to PiP without ending a replacement player',async t=>{
  const {w,video,other,changes}=youtubeFullscreen(t);
  other.dispatchEvent(new w.Event('webkitbeginfullscreen'));
  video.remove();
  await Promise.resolve();
  assert.deepEqual(changes,[true]);
  other.webkitPresentationMode='picture-in-picture';
  other.dispatchEvent(new w.Event('webkitpresentationmodechanged'));
  assert.deepEqual(changes,[true,false]);
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['reddit','threads'].includes(id)) continue;
  for (const state of ['zero-height','fading in','visible']) {
    test(id+' blocks search and pending shortcuts behind a '+state+' sign-in sheet',async t=>{
      const w=page('<header><input type="search"><a href="/alerts">Notifications</a></header>',base_url);
      t.after(()=>w.close());
      let clicks=0;
      w.document.onclick=e=>{e.preventDefault(); clicks++;};
      assert.deepEqual(siteItems(w,true),['Notifications']);
      w.document.body.insertAdjacentHTML('beforeend',
        '<div role="dialog" aria-label="Sign in"><button style="position:fixed">Continue</button></div>');
      const sheet=w.document.querySelector('[role="dialog"]');
      if (state==='zero-height') sheet.getBoundingClientRect=()=>({left:0,right:390,width:390,top:0,bottom:0,height:0});
      if (state==='fading in') sheet.style.opacity='0';
      assert.equal(await siteSearch(w,'topic'),false);
      assert.equal(w.document.querySelector('input').value,'');
      assert.deepEqual(siteItems(w,true,'Notifications'),[]);
      assert.equal(clicks,0);
      sheet.style.cssText='opacity:0;pointer-events:none';
      assert.equal(await siteSearch(w,'topic'),true);
      assert.deepEqual(siteItems(w,true),['Notifications']);
    });
  }
}

for (const {id,base_url} of socialSites) {
  for (const editor of ['<input aria-label="Message">','<input name="reply" role="textbox">','<span id="label">Add a comment</span><input aria-labelledby="label">']) {
    test(id+' protects a single-line draft from shortcuts and search links '+editor, async t=>{
      const w=page('<nav><a href="/alerts">Notifications</a><a href="/search">Search</a></nav>'+editor,base_url);
      t.after(()=>w.close());
      let clicks=0;
      w.document.onclick=e=>{e.preventDefault();clicks++;};
      const input=w.document.querySelector('input');
      assert.deepEqual(siteItems(w,true),['Notifications']);
      input.value='unsent';
      assert.deepEqual(siteItems(w,true,'Notifications'),[]);
      assert.equal(await siteSearch(w,'topic'),false);
      assert.equal(clicks,0);
      assert.equal(input.value,'unsent');
      input.value='';
      assert.deepEqual(siteItems(w,true),['Notifications']);
    });
  }
  test(id+' skips an inline message field with a stale search placeholder',async t=>{
    const w=page('<input aria-label="Write a message" placeholder="Search people" value="unsent">'+
      '<header><input type="search" aria-label="Search messages"></header>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(w.document.querySelector('input').value,'unsent');
    assert.equal(w.document.querySelector('header input').value,'topic');
  });
  test(id+' rechecks an input repurposed for a reply during focus',async t=>{
    const w=page('<input name="search" aria-label="Search">',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    input.onfocus=()=>{input.setAttribute('aria-label','Reply'); input.value='draft';};
    assert.equal(await siteSearch(w,'topic'),false);
    assert.equal(input.value,'draft');
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['spotify','amazon_music','pandora'].includes(id)) continue;
  const destinations = {
    spotify: ['<button data-testid="control-button-queue"></button><button aria-label="Your Library"></button><button aria-label="Playlists"></button>', ['queue','library','playlists']],
    amazon_music: ['<div id="transport"><button id="queueButton"></button></div><nav><button aria-label="Library"></button><button aria-label="Playlists"></button></nav>', ['queue','library','playlists']],
    pandora: ['<nav><button aria-label="My Collection"></button><button aria-label="Stations"></button></nav>', ['library','stations']]
  };
  const [bar,actions]=destinations[id];
  test(id+' playlist editor leaves the current track available for inspection',async t=>{
    const w=page(musicBars[id][1]('Current')+'<div role="dialog" aria-label="Edit playlist"><input value="draft"></div>',base_url);
    t.after(()=>w.close());
    assert.equal(JSON.parse(await command(w,id,'inspect')).title,'Current');
  });
  for (const sheet of ['<div role="dialog" aria-label="Edit playlist"><input value="draft"></div>',
    '<div role="alertdialog" aria-label="Confirm account" style="opacity:0">Continue?</div>']) {
    for (const action of actions) {
      test(id+' waits to open '+action+' behind '+sheet,async t=>{
        const w=page(bar+'<input type="search">'+sheet,base_url);
        t.after(()=>w.close());
        let clicks=0;
        w.document.onclick=()=>clicks++;
        assert.equal(await siteSearch(w,'topic'),false);
        assert.equal(await command(w,id,action),null);
        assert.equal(clicks,0);
        const dialog=w.document.querySelector('[role]');
        if (dialog.querySelector('input')) assert.equal(dialog.querySelector('input').value,'draft');
        dialog.style.cssText='opacity:0;pointer-events:none';
        assert.equal(await siteSearch(w,'topic'),true);
        assert.equal(await command(w,id,action),'ok');
        assert.equal(clicks,1);
      });
    }
  }
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['twitch','crunchyroll'].includes(id)) continue;
  const label=id==='twitch' ? 'Live TV' : 'Episodes';
  for (const editor of ['<textarea></textarea>','<div contenteditable="true"></div>','<input placeholder="Send a message">']) {
    test(id+' rechecks a draft before navigation from '+editor,t=>{
      const w=page('<nav><a href="/catalog">'+label+'</a></nav>'+editor,base_url);
      t.after(()=>w.close());
      const field=w.document.querySelector('textarea,input,[contenteditable]');
      const key=field.matches('input,textarea')?'value':'textContent';
      const hits=[];
      w.document.onclick=e=>{e.preventDefault();hits.push(e.target.textContent);};
      assert.ok(siteItems(w).includes(label));
      field[key]='unsent';
      assert.deepEqual(siteItems(w,false,label),[]);
      assert.deepEqual(hits,[]);
      assert.deepEqual(siteItems(w),[]);
      assert.equal(field[key],'unsent');
      field[key]='';
      assert.ok(siteItems(w).includes(label));
      assert.deepEqual(siteItems(w,false,label),[label]);
      assert.deepEqual(hits,[label]);
    });
  }
  test(id+' keeps subtitles available during a draft but cancels Next Episode',t=>{
    const w=page('<textarea></textarea><div role="toolbar"><button>Next Episode</button>'+
      '<button>Audio &amp; Subtitles</button></div>',base_url);
    t.after(()=>w.close());
    const hits=[];
    w.document.onclick=e=>hits.push(e.target.textContent);
    assert.ok(siteItems(w).includes('Next Episode'));
    w.document.querySelector('textarea').value='reply';
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.deepEqual(siteItems(w),['Audio & Subtitles']);
    assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),['Audio & Subtitles']);
    assert.deepEqual(hits,['Audio & Subtitles']);
  });
  for (const change of ['faded ancestor','incomplete label','empty label']) {
    test(id+' rejects a pending shortcut with '+change,t=>{
      const w=page('<span id="title">'+label+'</span><nav><a aria-labelledby="title" href="/catalog">'+label+'</a></nav>',base_url);
      t.after(()=>w.close());
      let hits=0;
      w.document.onclick=e=>{e.preventDefault();hits++;};
      const link=w.document.querySelector('a');
      assert.deepEqual(siteItems(w),[label]);
      if (change==='faded ancestor') link.parentElement.style.cssText='opacity:0;pointer-events:none';
      else link.setAttribute('aria-labelledby',change==='empty label'?' ':'missing title');
      assert.deepEqual(siteItems(w,false,label),[]);
      assert.equal(hits,0);
    });
  }
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['tubi','pluto_tv'].includes(id)) continue;
  test(id+' preserves the channel filter when searching the full catalog',async t=>{
    const w=page('<video></video><input type="search" placeholder="Search channels" value="sports">'+
      '<header><input type="search" placeholder="Search channels, movies and shows"></header>',base_url);
    t.after(()=>w.close());
    const video=media(w.document.querySelector('video'));
    const events=[];
    w.document.oninput=e=>events.push(e.target);
    assert.equal(await siteSearch(w,'film'),true);
    assert.deepEqual(events,[w.document.querySelector('header input')]);
    assert.equal(w.document.querySelector('input').value,'sports');
    assert.equal(video.paused,false);
  });

  test(id+' ignores the guide search launcher and opens the catalog',async t=>{
    const w=page('<span id="guide">Live TV Guide</span><section role="region" aria-labelledby="guide">'+
      '<div role="search"><button aria-label="Search"></button></div></section><header><button aria-label="Search"></button></header>',base_url);
    t.after(()=>w.close());
    const hits=[];
    w.document.onclick=e=>{
      hits.push(e.target.parentElement.tagName);
      e.target.insertAdjacentHTML('afterend','<input type="search">');
    };
    assert.equal(await siteSearch(w,'film'),true);
    assert.deepEqual(hits,['HEADER']);
  });

  test(id+' cancels a catalog query when focus switches to the guide',async t=>{
    const w=page('<div role="tabpanel" aria-label="Browse"><input type="search"></div>',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    input.onfocus=()=>input.parentElement.setAttribute('aria-label','Channel Guide');
    assert.equal(await siteSearch(w,'film'),false);
    assert.equal(input.value,'');
  });

  test(id+' leaves a guide search dialog and the header behind it untouched',async t=>{
    const w=page('<header><input type="search"></header><div role="dialog" aria-label="Search the TV guide">'+
      '<input type="search"></div>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'film'),false);
    assert.ok(Array.from(w.document.querySelectorAll('input')).every(el=>!el.value));
  });

  for (const change of ['channel','video','player','preview','interruption','panel','expanded','unchanged']) {
    test(id+' rechecks the player guide before pressing it: '+change,t=>{
      const w=page('<div class="video-player"><video></video><div role="toolbar">'+
        '<button aria-expanded="false" aria-controls="guide">Channel Guide</button></div></div>',base_url);
      t.after(()=>w.close());
      const video=media(w.document.querySelector('video'));
      const button=w.document.querySelector('button');
      let clicks=0;
      button.onclick=()=>clicks++;
      assert.deepEqual(siteItems(w),['Live TV']);
      switch (change) {
        case 'channel': video.currentSrc='another-channel'; break;
        case 'video': video.replaceWith(w.document.createElement('video')); break;
        case 'player': {
          const player=video.parentElement;
          const copy=player.cloneNode(false);
          player.replaceWith(copy);
          copy.append(...player.childNodes);
          break;
        }
        case 'preview': video.dataset.preview='true'; break;
        case 'interruption': video.classList.add('ad-interrupting'); break;
        case 'panel': button.setAttribute('aria-controls','another-panel'); break;
        case 'expanded': button.setAttribute('aria-expanded','true'); break;
      }
      const result=siteItems(w,false,'Live TV');
      assert.equal(clicks,change==='unchanged'?1:0);
      assert.deepEqual(result,['unchanged','expanded'].includes(change)?['Live TV']:[]);
    });
  }

  test(id+' cancels a global guide shortcut moved into a player',t=>{
    const w=page('<nav><button>Channel Guide</button></nav><div class="video-player"><video></video></div>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Live TV']);
    w.document.querySelector('.video-player').append(w.document.querySelector('nav'));
    assert.deepEqual(siteItems(w,false,'Live TV'),[]);
    assert.equal(clicks,0);
  });

  test(id+' a global guide link still works after the channel changes',t=>{
    const w=page('<nav><a href="/guide">TV Guide</a></nav><div class="video-player"><video></video></div>',base_url);
    t.after(()=>w.close());
    const video=media(w.document.querySelector('video'));
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    assert.deepEqual(siteItems(w),['Live TV']);
    video.currentSrc='another-channel';
    assert.deepEqual(siteItems(w,false,'Live TV'),['Live TV']);
    assert.equal(clicks,1);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['aha','etv_win','sun_nxt'].includes(id)) continue;
  for (const label of ['Episodes','Audio & Subtitles']) {
    for (const change of ['episode','panel','expanded','unchanged']) {
      test(id+' rechecks '+label+' after '+change,t=>{
        const w=page('<div class="video-player"><video></video><div role="toolbar">'+
          '<button aria-expanded="false" aria-controls="panel">'+label+'</button></div></div>',base_url);
        t.after(()=>w.close());
        const video=media(w.document.querySelector('video'));
        const button=w.document.querySelector('button');
        let clicks=0;
        button.onclick=()=>clicks++;
        assert.deepEqual(siteItems(w),[label]);
        if(change==='episode') video.currentSrc='another-episode';
        if(change==='panel') button.setAttribute('aria-controls','profile');
        if(change==='expanded') button.setAttribute('aria-expanded','true');
        const result=siteItems(w,false,label);
        assert.equal(clicks,change==='unchanged'?1:0);
        assert.deepEqual(result,['unchanged','expanded'].includes(change)?[label]:[]);
      });
    }
  }
  test(id+' keeps global Episodes navigation across a stream change',t=>{
    const w=page('<nav><a href="/episodes">Episodes</a></nav><div class="video-player"><video></video></div>',base_url);
    t.after(()=>w.close());
    const video=media(w.document.querySelector('video'));
    let clicks=0;
    w.document.querySelector('a').onclick=e=>{e.preventDefault(); clicks++;};
    assert.deepEqual(siteItems(w),['Episodes']);
    video.currentSrc='another-episode';
    assert.deepEqual(siteItems(w,false,'Episodes'),['Episodes']);
    assert.equal(clicks,1);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['zee5','apple_tv'].includes(id)) continue;

  for (const mode of ['fullscreen','picture-in-picture','webkitDisplayingFullscreen']) {
    test(id+' suspends mini controls while another video reports '+mode,async t=>{
      const w=page('<video></video>',base_url);
      t.after(()=>w.close());
      const pinned=media(w.document.querySelector('video'));
      let taps=0;
      pinned.pause=()=>taps++;
      assert.equal(w.eval(miniScript(true,true)),true);
      const other=w.document.body.appendChild(w.document.createElement('video'));
      if (mode==='webkitDisplayingFullscreen') other.webkitDisplayingFullscreen=true;
      else other.webkitPresentationMode=mode;
      assert.equal(await miniStatus(w,true),false);
      assert.equal(taps,0);
      other.webkitPresentationMode='inline';
      other.webkitDisplayingFullscreen=false;
      assert.equal(await miniStatus(w,true),true);
      assert.equal(taps,1);
    });
  }

  test(id+' rechecks other videos when mini play resolves',async t=>{
    const w=page('<video></video>',base_url);
    t.after(()=>w.close());
    const pinned=media(w.document.querySelector('video'));
    assert.equal(w.eval(miniScript(true,true)),true);
    pinned.paused=true;
    pinned.play=async()=>{
      pinned.paused=false;
      const other=w.document.body.appendChild(w.document.createElement('video'));
      other.webkitPresentationMode='picture-in-picture';
    };
    assert.equal(await miniStatus(w,true),false);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['twitch','crunchyroll'].includes(id)) continue;
  const prompt=id==='twitch' ? 'Send a message' : 'Add a comment';
  const shortcut=id==='twitch' ? 'Live TV' : 'Episodes';

  test(id+' preserves a draft when search becomes a composer on focus',async t=>{
    const w=page('<input type="search" aria-label="Search">',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    input.onfocus=()=>{input.setAttribute('aria-label',id==='twitch'?'Message':'Reply'); input.value='draft';};
    assert.equal(await siteSearch(w,'series'),false);
    assert.equal(input.value,'draft');
  });

  test(id+' skips a reused search field and still fills Message search',async t=>{
    const w=page('<span id="label">'+prompt+'</span><input type="search" aria-labelledby="label" value="draft">'+
      '<header><input type="search" aria-label="Message search"></header>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'series'),true);
    assert.equal(w.document.querySelector('input').value,'draft');
    assert.equal(w.document.querySelector('header input').value,'series');
  });

  test(id+' rechecks a search-type draft before leaving the player',t=>{
    const w=page('<nav><a href="/catalog">'+shortcut+'</a></nav><input type="search" placeholder="'+prompt+'">',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault(); clicks++;};
    const input=w.document.querySelector('input');
    assert.deepEqual(siteItems(w),[shortcut]);
    input.value='draft';
    assert.deepEqual(siteItems(w,false,shortcut),[]);
    assert.equal(clicks,0);
    input.value='';
    assert.deepEqual(siteItems(w),[shortcut]);
    assert.deepEqual(siteItems(w,false,shortcut),[shortcut]);
    assert.equal(clicks,1);
  });
}

for (const [service,host,html] of dockFixtures) {
  for (const closed of ['hidden','style="display:none"','style="opacity:0;pointer-events:none"']) {
    test(service+' rejects stale playback when the old track stays mounted under '+closed,async t=>{
      const w=page(html,'https://'+host+'/');
      t.after(()=>w.close());
      const inspect=async()=>JSON.parse(await command(w,service,'inspect'));
      const title=w.document.querySelector('b');
      const old=await inspect();
      let clicks=0;
      w.document.onclick=()=>clicks++;
      const fresh=title.cloneNode(true);
      fresh.textContent='New track';
      title.after(fresh);
      title.outerHTML='<span '+closed+'>'+title.outerHTML+'</span>';
      assert.equal(await command(w,service,'toggle',0,old.token),null);
      assert.equal(clicks,0);
      const current=await inspect();
      assert.equal(current.title,'New track');
      assert.notEqual(current.token,old.token);
      assert.equal(await command(w,service,'toggle',0,current.token),'ok');
      assert.equal(clicks,1);
    });
  }
}

test('Amazon Music prefers the current shadow title over a hidden compact title',async t=>{
  const w=page('<music-player><span slot="title" hidden>Compact track</span>'+
    '<button id="playPauseButton">Play</button></music-player>','https://music.amazon.com/');
  t.after(()=>w.close());
  const inspect=async()=>JSON.parse(await command(w,'amazon_music','inspect'));
  const compact=await inspect();
  assert.equal(compact.title,'Compact track');
  const shadow=w.document.querySelector('music-player').attachShadow({mode:'open'});
  shadow.innerHTML='<slot></slot><b id="nowPlayingTitle">Current track</b>';
  const current=await inspect();
  assert.equal(current.title,'Current track');
  assert.notEqual(current.token,compact.token);
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['instagram','tiktok','reddit'].includes(id)) continue;

  test(id+' keeps global queries out of inline comment search',async t=>{
    const w=page('<input type="search" placeholder="Search comments" value="local">'+
      '<header><input type="search" aria-label="Buscar"></header>',base_url);
    t.after(()=>w.close());
    const events=[];
    w.document.oninput=e=>events.push(e.target);
    assert.equal(await siteSearch(w,'topic'),true);
    assert.deepEqual(events,[w.document.querySelector('header input')]);
    assert.equal(w.document.querySelector('input').value,'local');
  });

  test(id+' leaves a post search dialog and the header behind it untouched',async t=>{
    const w=page('<header><input type="search"></header><span id="scope">Search in this post</span>'+
      '<div role="dialog" aria-labelledby="scope"><input type="search"></div>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'topic'),false);
    assert.ok(Array.from(w.document.querySelectorAll('input')).every(el=>!el.value));
  });

  test(id+' cancels a query if focus switches search to replies',async t=>{
    const w=page('<div role="search" aria-label="Search"><input role="searchbox"></div>',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    input.onfocus=()=>input.parentElement.setAttribute('aria-label','Search replies');
    assert.equal(await siteSearch(w,'topic'),false);
    assert.equal(input.value,'');
  });

  test(id+' skips a comment search launcher while a post plays',async t=>{
    const w=page('<video></video><button data-testid="search-button" aria-label="Search in comments"></button>'+
      '<header><button aria-label="Search"></button></header>',base_url);
    t.after(()=>w.close());
    const video=media(w.document.querySelector('video'));
    const hits=[];
    w.document.onclick=e=>{
      hits.push(e.target.parentElement.tagName);
      e.target.insertAdjacentHTML('afterend','<input type="search">');
    };
    assert.equal(await siteSearch(w,'topic'),true);
    assert.deepEqual(hits,['HEADER']);
    assert.equal(video.paused,false);
  });
}

for (const {id,base_url} of socialSites) {
  test(id+' keeps site queries out of conversation search',async t=>{
    const w=page('<input type="search" placeholder="Search in this conversation" value="local">'+
      '<header><input type="search" aria-label="Search people"></header>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(w.document.querySelector('input').value,'local');
    assert.equal(w.document.querySelector('header input').value,'topic');
  });

  test(id+' cancels search when focus opens a recipient picker',async t=>{
    const w=page('<span id="scope">Search</span><div role="search" aria-labelledby="scope">'+
      '<input role="searchbox"></div>',base_url);
    t.after(()=>w.close());
    const input=w.document.querySelector('input');
    input.onfocus=()=>{w.document.getElementById('scope').textContent='Search for people to message';};
    assert.equal(await siteSearch(w,'topic'),false);
    assert.equal(input.value,'');
  });

  test(id+' leaves a Messages panel open if it expanded after inspection',t=>{
    const w=page('<nav><button aria-controls="inbox" aria-expanded="false">Messages</button></nav>',base_url);
    t.after(()=>w.close());
    const button=w.document.querySelector('button');
    let clicks=0;
    button.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w,true),['Messages']);
    button.setAttribute('aria-expanded','true');
    assert.deepEqual(siteItems(w,true,'Messages'),['Messages']);
    assert.equal(clicks,0);
    button.setAttribute('aria-expanded','false');
    assert.deepEqual(siteItems(w,true),['Messages']);
    assert.deepEqual(siteItems(w,true,'Messages'),['Messages']);
    assert.equal(clicks,1);
  });

  test(id+' rejects a Messages shortcut retargeted to a conversation',t=>{
    const w=page('<nav><button aria-controls="inbox">Messages</button></nav>',base_url);
    t.after(()=>w.close());
    const button=w.document.querySelector('button');
    let clicks=0;
    button.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w,true),['Messages']);
    button.setAttribute('aria-controls','conversation');
    assert.deepEqual(siteItems(w,true,'Messages'),[]);
    assert.equal(clicks,0);
  });
}

for (const host of ['m.youtube.com','music.youtube.com']) {
  for (const event of ['popstate','pagehide']) {
    test(host+' respects cancellation during search input on '+event,async t=>{
      const w=page('<input type="search">','https://'+host+'/');
      t.after(()=>w.close());
      const input=w.document.querySelector('input');
      input.addEventListener('input',()=>w.dispatchEvent(new w.Event(event)),{once:true});
      assert.equal(await siteSearch(w,'first'),false);
      assert.equal(w.document.querySelector('style'),null);
      assert.equal(await siteSearch(w,'second'),true);
      assert.equal(input.value,'second');
    });
  }
}

for (const change of ['source','popstate']) {
  for (const action of ['seek','toggle']) {
    test('YouTube Music rejects stale '+action+' after '+change+' with the same player',async t=>{
      const [service,host,html]=dockFixtures.find(([id])=>id==='youtube_music');
      const w=page(html+'<ytmusic-player><video></video></ytmusic-player>','https://'+host+'/');
      t.after(()=>w.close());
      const video=media(w.document.querySelector('video'));
      Object.defineProperties(video,{
        duration:{value:180},seekable:{value:{length:1,start:()=>0,end:()=>180}}
      });
      let clicks=0;
      w.document.querySelector('button').onclick=()=>clicks++;
      const inspect=async()=>JSON.parse(await command(w,service,'inspect'));
      const old=await inspect();
      if (change==='source') video.currentSrc='blob:replacement-track';
      else w.dispatchEvent(new w.Event('popstate'));
      assert.equal(await command(w,service,action,90,old.token),null);
      assert.equal(video.currentTime,0);
      assert.equal(clicks,0);
      const current=await inspect();
      assert.notEqual(current.token,old.token);
      assert.equal(JSON.stringify(current).includes('replacement-track'),false);
      assert.equal(await command(w,service,action,90,current.token),'ok');
      assert.equal(video.currentTime,action==='seek'?90:0);
      assert.equal(clicks,action==='toggle'?1:0);
    });
  }
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['aha','etv_win','sun_nxt'].includes(id)) continue;
  for (const event of ['loadstart','emptied']) {
    for (const label of ['Next Episode','Audio & Subtitles']) {
      test(id+' expires '+label+' on same-source '+event,t=>{
        const w=page('<video id="preview"></video><div class="video-player"><video id="main"></video>'+
          '<div role="toolbar"><button>'+label+'</button></div></div>',base_url);
        t.after(()=>w.close());
        const video=media(w.document.getElementById('main'));
        let clicks=0;
        w.document.querySelector('button').onclick=()=>clicks++;
        assert.deepEqual(siteItems(w),[label]);
        video.dispatchEvent(new w.Event(event));
        assert.deepEqual(siteItems(w,false,label),[]);
        assert.equal(clicks,0);
        assert.deepEqual(siteItems(w),[label]);
        w.document.getElementById('preview').dispatchEvent(new w.Event(event));
        assert.deepEqual(siteItems(w,false,label),[label]);
        assert.equal(clicks,1);
      });
    }
  }
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['zee5','apple_tv'].includes(id)) continue;

  test(id+' same-source reload invalidates pinned mini controls and PiP until explicitly reopened',async t=>{
    const w=page('<main><video></video><video hidden></video></main>',base_url);
    t.after(()=>w.close());
    const [v,other]=Array.from(w.document.querySelectorAll('video'),el=>media(el));
    let pauses=0, handoffs=0;
    v.pause=()=>{v.paused=true;pauses++;};
    v.requestPictureInPicture=async()=>{handoffs++; w.document.pictureInPictureElement=v;};
    assert.equal(w.eval(miniScript(true,true)),true);
    other.dispatchEvent(new w.Event('emptied'));
    assert.equal(await miniStatus(w),true,'unrelated player reload must not invalidate the pin');
    v.dispatchEvent(new w.Event('loadstart'));
    v.dispatchEvent(new w.Event('playing'));
    assert.equal(await miniStatus(w),false,'a reused player is a new playback session');
    assert.equal(await miniStatus(w,true),false);
    assert.equal(await startPiP(w),false);
    assert.equal(pauses,0);
    assert.equal(handoffs,0);
    assert.equal(w.eval(miniScript(false,true)),true);
    assert.equal(w.eval(miniScript(true,true)),true);
    assert.equal(await miniStatus(w,true),true);
    assert.equal(pauses,1);
  });
}

test('same-source reload while a mini-player play promise is pending rejects its completion',async t=>{
  const w=page('<video></video>');
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'));
  assert.equal(w.eval(mini),true);
  v.paused=true;
  let finish;
  v.play=()=>new Promise(resolve=>{finish=()=>{v.paused=false;resolve();};});
  const pending=miniStatus(w,true);
  v.dispatchEvent(new w.Event('emptied'));
  finish();
  assert.equal(await pending,false);
});

test('invalidated mini-session never resumes a reloaded source from a background snapshot',t=>{
  const w=page('<video></video>');
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'));
  v.play=()=>assert.fail('must not resume a reloaded source');
  assert.equal(w.eval(mini),true);
  w.eval(remember);
  v.dispatchEvent(new w.Event('loadstart'));
  v.paused=true;
  assert.equal(enter(w,true),0);
  v.paused=false;
  w.eval(remember);
  assert.equal(enter(w,true),0,'a new background snapshot cannot reclaim an invalidated pin');
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['twitch','crunchyroll'].includes(id)) continue;
  test(id+' ignores a player retained in a transparent wrapper and rejects a hidden pin',async t=>{
    const w=page('<div style="opacity:0"><video></video></div><main><video></video></main>',base_url);
    t.after(()=>w.close());
    const [old,current]=Array.from(w.document.querySelectorAll('video'),el=>media(el));
    old.getBoundingClientRect=()=>({left:0,top:0,right:600,bottom:400,width:600,height:400});
    assert.equal(w.eval(miniScript(true,true)),true);
    assert.equal(w.document.querySelector('.quietfeed-mini-player-video'),current);
    current.parentElement.style.opacity='0';
    assert.equal(await miniStatus(w),false);
    assert.equal(w.eval(miniScript(false,true)),true);
    assert.equal(w.eval(miniScript(true,true)),false);
  });
}

function twitchPiP(t) {
  const w=page('<video></video><video></video>','https://www.twitch.tv/example');
  t.after(()=>w.close());
  const [v,other]=Array.from(w.document.querySelectorAll('video'),el=>media(el));
  other.dataset.preview='true';
  const messages=[];
  w.webkit={messageHandlers:{stillfeed:{postMessage:m=>messages.push(m)}}};
  v.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=v};
  other.requestPictureInPicture=async()=>assert.fail('unrelated video selected');
  const close=()=>{w.document.pictureInPictureElement=null;v.dispatchEvent(new w.Event('leavepictureinpicture'));};
  return {w,v,other,messages,close};
}

test('Twitch PiP ignores an inline transition before the request actually activates',async t=>{
  const {w,v,messages}=twitchPiP(t);
  v.requestPictureInPicture=async()=>{
    v.dispatchEvent(new w.Event('webkitpresentationmodechanged'));
    w.document.pictureInPictureElement=v;
    v.dispatchEvent(new w.Event('enterpictureinpicture'));
  };
  assert.equal(await startPiP(w),true);
  assert.deepEqual(messages.map(m=>m.active),[true]);
});

test('Twitch PiP delayed close never pauses same-source reloads or a new fullscreen owner',async t=>{
  for (const variant of ['reload-before-close','reload-after-close','sibling-fullscreen','same-fullscreen','reopened']) {
    const {w,v,other,close}=twitchPiP(t);
    let pauses=0;
    v.pause=()=>pauses++;
    assert.equal(await startPiP(w),true);
    if (variant==='reload-before-close') v.dispatchEvent(new w.Event('loadstart'));
    close();
    if (variant==='reload-after-close') v.dispatchEvent(new w.Event('emptied'));
    if (variant==='sibling-fullscreen') other.webkitPresentationMode='fullscreen';
    if (variant==='same-fullscreen') v.webkitDisplayingFullscreen=true;
    if (variant==='reopened') {
      w.document.pictureInPictureElement=v;
      v.dispatchEvent(new w.Event('enterpictureinpicture'));
      close();
    }
    await stopPiP(w,true);
    assert.equal(pauses,0,variant);
    assert.equal(w.__quietFeedPiP,undefined);
  }
});

test('Twitch PiP does not choose a larger invisible retained player',async t=>{
  const {w,v,other}=twitchPiP(t);
  other.removeAttribute('data-preview');
  const wrapper=w.document.createElement('div');
  wrapper.style.opacity='0';
  other.before(wrapper);wrapper.appendChild(other);
  other.getBoundingClientRect=()=>({left:0,top:0,right:600,bottom:400,width:600,height:400});
  assert.equal(await startPiP(w),true);
  assert.equal(w.document.pictureInPictureElement,v);
});

test('Twitch foreground cleanup does not end a provider PiP reopened after the original closed',async t=>{
  const {w,v,close}=twitchPiP(t);
  assert.equal(await startPiP(w),true);
  close();
  v.webkitPresentationMode='picture-in-picture';
  v.webkitSetPresentationMode=()=>assert.fail('must not close a new provider presentation');
  v.dispatchEvent(new w.Event('webkitpresentationmodechanged'));
  w.eval(extract('func exitPictureInPicture'));
  assert.equal(w.__quietFeedPiP,undefined);
  assert.equal(v.webkitPresentationMode,'picture-in-picture');
});

for (const [service,host,html] of dockFixtures) {
  if (!['spotify','pandora','amazon_music'].includes(service)) continue;

  test(service+' dock expires old controls when its audio source changes or reloads before metadata updates',async t=>{
    const w=page(html+'<audio></audio><audio data-preview="true"></audio>','https://'+host+'/');
    t.after(()=>w.close());
    const [song,preview]=Array.from(w.document.querySelectorAll('audio'),el=>media(el));
    let clicks=0;
    w.document.onclick=()=>clicks++;
    const inspect=async()=>JSON.parse(await command(w,service,'inspect'));
    const first=await inspect();
    preview.dispatchEvent(new w.Event('loadstart'));
    assert.equal((await inspect()).token,first.token,'marked preview does not own the dock');
    song.currentSrc='private-second-source';
    assert.equal(await command(w,service,'toggle',0,first.token),null);
    const second=await inspect();
    assert.notEqual(second.token,first.token);
    assert.equal(JSON.stringify(second).includes('private-second-source'),false);
    song.dispatchEvent(new w.Event('emptied'));
    assert.equal(await command(w,service,'toggle',0,second.token),null);
    const third=await inspect();
    assert.notEqual(third.token,second.token);
    assert.equal(await command(w,service,'toggle',0,third.token),'ok');
    assert.equal(clicks,1);
  });

  test(service+' dock rejects a stale command after audio is replaced with an identical source',async t=>{
    const w=page(html+'<audio></audio>','https://'+host+'/');
    t.after(()=>w.close());
    const song=media(w.document.querySelector('audio'));
    const first=JSON.parse(await command(w,service,'inspect'));
    const replacement=media(w.document.createElement('audio'));
    song.replaceWith(replacement);
    assert.equal(await command(w,service,'toggle',0,first.token),null);
    const second=JSON.parse(await command(w,service,'inspect'));
    assert.notEqual(second.token,first.token);
  });

  test(service+' background ownership expires on its own same-source audio reload',t=>{
    const w=page('<audio></audio><audio></audio>','https://'+host+'/');
    t.after(()=>w.close());
    const [song,unrelated]=Array.from(w.document.querySelectorAll('audio'),el=>media(el));
    unrelated.paused=true;
    song.play=()=>assert.fail('provider playback must not be forced');
    w.eval(remember);
    unrelated.dispatchEvent(new w.Event('loadstart'));
    assert.equal(enter(w),1,'unrelated reload does not clear a live track snapshot');
    w.eval(remember);
    song.dispatchEvent(new w.Event('loadstart'));
    assert.equal(enter(w),0,'same source does not identify a new playback session');
    w.eval(remember);
    assert.equal(enter(w),1,'a new background capture can observe current provider playback');
  });
}

for (const mode of ['marked preview','hidden retained','paused retained','ambiguous','hidden running versus visible paused']) {
  test('YouTube Music dock chooses a safe seek target: '+mode,async t=>{
    const [service,host,html]=dockFixtures.find(([id])=>id==='youtube_music');
    const w=page(html+'<ytmusic-player><div id="old"><video></video></div><video id="current"></video></ytmusic-player>','https://'+host+'/watch?v=track');
    t.after(()=>w.close());
    const [old,current]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
    for (const v of [old,current]) Object.defineProperties(v,{duration:{value:180},seekable:{value:{length:1,start:()=>0,end:()=>180}}});
    if(mode==='marked preview') old.dataset.preview='true';
    if(mode==='hidden retained') old.parentElement.hidden=true;
    if(mode==='paused retained') old.paused=true;
    if(mode==='hidden running versus visible paused') { old.parentElement.hidden=true; current.paused=true; }
    const ambiguous=mode==='ambiguous' || mode==='hidden running versus visible paused';
    const run=(...args)=>command(w,service,...args);
    const snap=JSON.parse(await run('inspect'));
    assert.equal(snap.seekable,!ambiguous);
    assert.equal(await run('seek',90,snap.token),ambiguous?null:'ok');
    assert.equal(old.currentTime,0);
    assert.equal(current.currentTime,ambiguous?0:90);
    if(ambiguous) {
      let clicks=0;
      w.document.querySelector('#play-pause-button').onclick=()=>clicks++;
      assert.equal(await run('toggle',0,snap.token),'ok');
      assert.equal(clicks,1);
    }
  });
}

test('YouTube Music retains controls and seeking for a sole hidden audio-mode video',async t=>{
  const [service,host,html]=dockFixtures.find(([id])=>id==='youtube_music');
  const w=page(html+'<ytmusic-player hidden><video></video></ytmusic-player>','https://'+host+'/');
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'));
  Object.defineProperties(v,{duration:{value:180},seekable:{value:{length:1,start:()=>0,end:()=>180}}});
  const run=(...args)=>command(w,service,...args);
  const snap=JSON.parse(await run('inspect'));
  assert.equal(snap.seekable,true);
  assert.equal(await run('seek',90,snap.token),'ok');
  assert.equal(v.currentTime,90);
});

for (const host of ['m.youtube.com','music.youtube.com','m.facebook.com','www.instagram.com']) {
  test(host+' search ignores a retained field in a fully transparent wrapper',async t=>{
    const w=page('<div style="opacity:0"><input type="search"></div><header><input type="search"></header>','https://'+host+'/');
    t.after(()=>w.close());
    const [old,current]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(old.value,'');
    assert.equal(current.value,'topic');
  });

  test(host+' search ignores a fully transparent launcher even if pointer events remain enabled',async t=>{
    const w=page('<div style="opacity:0"><button aria-label="Search"></button></div>'+
      '<header><button aria-label="Search"></button><input hidden type="search"></header>','https://'+host+'/');
    t.after(()=>w.close());
    const [old,current]=w.document.querySelectorAll('button');
    const field=w.document.querySelector('input');
    let obsoleteClicks=0;
    old.onclick=()=>obsoleteClicks++;
    current.onclick=()=>field.hidden=false;
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(field.value,'topic');
    assert.equal(obsoleteClicks,0);
  });

  test(host+' ignores a mismatched-host search callback while the current search is pending',async t=>{
    const w=page('<button aria-label="Search"></button><input hidden type="search">','https://'+host+'/');
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    w.document.querySelector('button').onclick=()=>field.hidden=false;
    const request=w.eval('(async function(expectedHost,query,requestID){'+search+'})');
    const pending=request(host,'current','current-id');
    assert.equal(await request('wrong.example.org','stale','stale-id'),false);
    assert.equal(await pending,true);
    assert.equal(field.value,'current');
  });
}

for (const host of ['m.youtube.com','music.youtube.com']) {
  test(host+' removes the old search header override when a new request encounters a restricted page',async t=>{
    const w=page('<input type="search">','https://'+host+'/');
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'topic'),true);
    assert.ok(w.document.querySelector('style'));
    w.history.pushState({},'','/account');
    assert.equal(await siteSearch(w,'secret'),false);
    assert.equal(w.document.querySelector('style'),null);
    assert.equal(w.document.querySelector('input').value,'topic');
  });
}

for (const host of ['m.facebook.com','www.instagram.com']) {
  test(host+' shortcuts ignore an invisible retained link and recheck visibility on tap',t=>{
    const w=page('<nav><div style="opacity:0"><a href="/old">Saved</a></div><div><a href="/saved">Saved</a></div></nav>','https://'+host+'/');
    t.after(()=>w.close());
    const [old,current]=w.document.querySelectorAll('a');
    let hits=0;
    let obsoleteClicks=0;
    old.onclick=e=>{e.preventDefault();obsoleteClicks++;};
    current.onclick=e=>{e.preventDefault();hits++;};
    assert.deepEqual(siteItems(w,true,'','first'),['Saved']);
    assert.deepEqual(siteItems(w,true,'Saved','first'),['Saved']);
    assert.equal(hits,1);
    assert.equal(obsoleteClicks,0);
    assert.deepEqual(siteItems(w,true,'','second'),['Saved']);
    current.parentElement.style.opacity='0';
    assert.deepEqual(siteItems(w,true,'Saved','second'),[]);
    assert.equal(hits,1);
  });

  test(host+' a stale shortcut tap cannot consume a fresh menu during a temporary dialog',t=>{
    const w=page('<nav><a href="/saved">Saved</a></nav>','https://'+host+'/');
    t.after(()=>w.close());
    let hits=0;
    w.document.querySelector('a').onclick=e=>{e.preventDefault();hits++;};
    assert.deepEqual(siteItems(w,true,'','old'),['Saved']);
    assert.deepEqual(siteItems(w,true,'','new'),['Saved']);
    const dialog=w.document.createElement('div');
    dialog.setAttribute('role','dialog');
    dialog.setAttribute('aria-modal','true');
    w.document.body.append(dialog);
    assert.deepEqual(siteItems(w,true,'Saved','old'),[]);
    dialog.remove();
    assert.deepEqual(siteItems(w,true,'Saved','new'),['Saved']);
    assert.equal(hits,1);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['x','threads','reddit','tiktok','linkedin'].includes(id)) continue;

  test('QF-153 '+id+' nested search respects outer comment region',async t=>{
    const w=page('<span id="scope">Search comments</span>'+
      '<section role="region" aria-labelledby="scope"><div role="search" aria-label="Search"><input type="search" value="local"></div></section>'+
      '<header><input type="search"></header>',base_url);
    t.after(()=>w.close());
    const [local,global]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(local.value,'local');
    assert.equal(global.value,'topic');
  });

  test('QF-153 '+id+' refuses a nested conversation field retargeted on focus',async t=>{
    const w=page('<section role="tabpanel" aria-label="Search"><div role="search" aria-label="Search"><input type="search" value="existing"></div></section>',base_url);
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    field.onfocus=()=>w.document.querySelector('section').setAttribute('aria-label','Search this conversation');
    assert.equal(await siteSearch(w,'topic'),false);
    assert.equal(field.value,'existing');
  });

  test('QF-153 '+id+' ignores nested reply launcher and opens global search',async t=>{
    const w=page('<section role="search" aria-label="Search replies"><div role="search" aria-label="Search"><button aria-label="Search"></button></div></section>'+
      '<header><button aria-label="Search"></button><input hidden type="search"></header>',base_url);
    t.after(()=>w.close());
    const [local,global]=w.document.querySelectorAll('button');
    const field=w.document.querySelector('input');
    let localClicks=0;
    local.onclick=()=>{localClicks++;field.hidden=false;};
    global.onclick=()=>field.hidden=false;
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(localClicks,0);
    assert.equal(field.value,'topic');
  });

  test('QF-153 '+id+' preserves ordinary global people search',async t=>{
    const w=page('<section role="region" aria-label="Discover"><div role="search" aria-label="Search people"><input type="search"></div></section>',base_url);
    t.after(()=>w.close());
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(w.document.querySelector('input').value,'topic');
  });

  test('QF-153 '+id+' stale other-host shortcut scan leaves current menu available',t=>{
    const w=page('<nav><a href="/saved">Saved</a></nav>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.querySelector('a').onclick=e=>{e.preventDefault();clicks++;};
    assert.deepEqual(siteItems(w,true,'','current'),['Saved']);
    assert.deepEqual(siteItems(w,true,'','old','wrong.example.org'),[]);
    assert.deepEqual(siteItems(w,true,'Saved','current'),['Saved']);
    assert.equal(clicks,1);
  });
}

for (const [service,host,html] of dockFixtures.filter(([id])=>id!=='youtube_music')) {
  test('QF-154 '+service+' keeps the current music dock after another provider calls it',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const token=JSON.parse(await command(w,service,'inspect')).token;
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.equal(await command(w,'youtube_music','inspect'),null);
    assert.equal(await command(w,service,'toggle',0,token),'ok');
    assert.equal(clicks,1);
  });

  test('QF-154 '+service+' ignores a transparent retained player with pointer events enabled',async t=>{
    const w=page('<div style="opacity:0">'+html.replace('Song','Old song')+'</div>'+html,'https://'+host+'/');
    t.after(()=>w.close());
    const state=JSON.parse(await command(w,service,'inspect'));
    assert.equal(state.title,'Song');
    const clicked=[];
    w.document.onclick=e=>clicked.push(e.target.closest('div[style]')?'old':'current');
    assert.equal(await command(w,service,'toggle',0,state.token),'ok');
    assert.deepEqual(clicked,['current']);
  });

  test('QF-154 '+service+' preserves nested playlist and queue filters',async t=>{
    const w=page('<section role="region" aria-label="Search in this playlist"><div role="search"><input type="search" value="local"></div></section>'+
      '<header><input type="search" aria-label="Search songs and playlists"></header>','https://'+host+'/');
    t.after(()=>w.close());
    const [local,global]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(local.value,'local');
    assert.equal(global.value,'topic');
  });

  test('QF-154 '+service+' does not fill search retargeted to the queue on focus',async t=>{
    const w=page('<div role="search" aria-label="Search"><input type="search" value="existing"></div>','https://'+host+'/');
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    field.onfocus=()=>field.parentElement.setAttribute('aria-label','Search in the queue');
    assert.equal(await siteSearch(w,'topic'),false);
    assert.equal(field.value,'existing');
  });

  test('QF-154 '+service+' ignores transparent retained library action',async t=>{
    const button=service==='spotify'?'<button aria-label="Your Library"></button>':
      service==='pandora'?'<button aria-label="My Collection"></button>':'<button aria-label="Library"></button>';
    const w=page('<nav><div style="opacity:0">'+button+'</div>'+button+'</nav>','https://'+host+'/');
    t.after(()=>w.close());
    const [old,current]=w.document.querySelectorAll('button');
    const clicks=[];
    old.onclick=()=>clicks.push('old');
    current.onclick=()=>clicks.push('current');
    assert.equal(await command(w,service,'library'),'ok');
    assert.deepEqual(clicks,['current']);
  });
}

test('QF-154 Amazon Music rejects shadow transport inside a transparent host',async t=>{
  const w=page('<div style="opacity:0"><music-player></music-player></div>'+
    '<div id="transport"><b id="nowPlayingTitle">Current song</b><button id="playPauseButton">Play</button></div>',
    'https://music.amazon.com/');
  t.after(()=>w.close());
  const root=w.document.querySelector('music-player');
  const shadow=root.attachShadow({mode:'open'});
  shadow.innerHTML='<b slot="title">Old song</b><music-button icon-name="pause"></music-button>';
  assert.equal(JSON.parse(await command(w,'amazon_music','inspect')).title,'Current song');
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!Object.hasOwn(playerWrappers,id)) continue;
  const player=body=>'<div '+playerWrappers[id]+'>'+body+'</div>';

  test('QF-155 '+id+' skips an external-window search link in favor of a safe launcher',async t=>{
    const w=page('<a href="/search" target="_blank">Search</a><button aria-label="Search"></button><input hidden type="search">',base_url);
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    let linkClicks=0;
    w.document.querySelector('a').onclick=e=>{e.preventDefault();linkClicks++;};
    w.document.querySelector('button').onclick=()=>field.hidden=false;
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(linkClicks,0);
    assert.equal(field.value,'topic');
  });

  test('QF-155 '+id+' opens overlay search without leaving an inline draft',async t=>{
    const w=page('<textarea>draft</textarea><a href="/search">Search</a>'+
      '<button aria-label="Open search"></button><input hidden type="search">',base_url);
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    let linkClicks=0;
    w.document.querySelector('a').onclick=e=>{e.preventDefault();linkClicks++;};
    w.document.querySelector('button').onclick=()=>field.hidden=false;
    assert.equal(await siteSearch(w,'topic'),true);
    assert.equal(w.document.querySelector('textarea').value,'draft');
    assert.equal(linkClicks,0);
    assert.equal(field.value,'topic');
  });

  test('QF-155 '+id+' cancels a shortcut whose referenced name becomes empty',t=>{
    const w=page(player('<video></video><button aria-label="Next Episode">Next Episode</button>'),base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=()=>clicks++;
    const button=w.document.querySelector('button');
    assert.deepEqual(siteItems(w),['Next Episode']);
    button.setAttribute('aria-labelledby',' ');
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.deepEqual(siteItems(w),[]);
    assert.equal(clicks,0);
  });

  test('QF-155 '+id+' ignores a visibility-hidden retained video in player ownership',t=>{
    const w=page(player('<video style="visibility:hidden"></video><video></video><button>Next Episode</button>'),base_url);
    t.after(()=>w.close());
    const [retained,current]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks,1);
    assert.deepEqual(siteItems(w),['Next Episode']);
    retained.style.visibility='visible';
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,1);
    retained.style.visibility='hidden';
    assert.deepEqual(siteItems(w),['Next Episode']);
    current.style.visibility='hidden';
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,1);
  });

  test('QF-155 '+id+' ignores trailer in offscreen episode dialog until reopened',t=>{
    const w=page(player('<video></video><div role="dialog" aria-label="Episodes"><video></video></div><button>Next Episode</button>'),base_url);
    t.after(()=>w.close());
    const panel=w.document.querySelector('[role="dialog"]');
    const [main,trailer]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
    panel.getBoundingClientRect=()=>({width:200,height:100,left:0,right:200,top:900,bottom:1000});
    trailer.getBoundingClientRect=panel.getBoundingClientRect;
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks,1);
    assert.deepEqual(siteItems(w),['Next Episode']);
    panel.getBoundingClientRect=main.getBoundingClientRect;
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,1);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['hulu','hbo_max','paramount_plus','peacock'].includes(id)) continue;

  test('QF-156 '+id+' rejects a pending panel shortcut after its referenced panel is replaced',t=>{
    const w=page('<div class="video-player"><video></video>'+
      '<button aria-expanded="false" aria-controls="episode-list">Episodes</button>'+
      '<section id="episode-list" hidden></section></div>',base_url);
    t.after(()=>w.close());
    media(w.document.querySelector('video'));
    let clicks=0;
    w.document.querySelector('button').onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Episodes']);
    const panel=w.document.getElementById('episode-list');
    panel.replaceWith(panel.cloneNode());
    assert.deepEqual(siteItems(w,false,'Episodes'),[]);
    assert.equal(clicks,0);
    assert.deepEqual(siteItems(w),['Episodes']);
    assert.deepEqual(siteItems(w,false,'Episodes'),['Episodes']);
    assert.equal(clicks,1);
  });

  test('QF-156 '+id+' rejects a heading shortcut recycled as a navigation button',t=>{
    const w=page('<nav><button role="heading">Watchlist</button></nav>',base_url);
    t.after(()=>w.close());
    const item=w.document.querySelector('button');
    let clicks=0;
    item.onclick=()=>clicks++;
    item.scrollIntoView=()=>{};
    assert.deepEqual(siteItems(w),['Watchlist']);
    item.removeAttribute('role');
    assert.deepEqual(siteItems(w,false,'Watchlist'),[]);
    assert.equal(clicks,0);
  });

  test('QF-156 '+id+' page health treats zero-size entering modal as obstructed',t=>{
    const w=page('<input type="search"><div role="dialog" aria-modal="true" style="opacity:0"></div>',base_url);
    t.after(()=>w.close());
    w.document.querySelector('[role="dialog"]').getBoundingClientRect=()=>({width:0,height:0,left:0,right:0,top:0,bottom:0});
    assert.equal(JSON.stringify(pageCheck(w)),'{"obstructed":true}');
  });

  test('QF-156 '+id+' page health respects role-only account dialog',t=>{
    const w=page('<input type="search"><div role="dialog" aria-label="Choose profile"></div>',base_url);
    t.after(()=>w.close());
    assert.equal(JSON.stringify(pageCheck(w)),'{"obstructed":true}');
    w.document.querySelector('[role="dialog"]').hidden=true;
    assert.equal(pageCheck(w).search,true);
  });

  test('QF-156 '+id+' page health ignores transparent controls and marked preview video',t=>{
    const w=page('<div style="opacity:0"><input type="search"><button aria-label="Search"></button></div>'+
      '<video data-testid="preview" muted></video>',base_url);
    t.after(()=>w.close());
    const preview=media(w.document.querySelector('video'));
    preview.requestPictureInPicture=()=>assert.fail('no transport');
    const flags=pageCheck(w);
    for(const key of ['search','launcher','video','playing','pip']) assert.equal(flags[key],false,key);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['aha','etv_win','sun_nxt','zee5'].includes(id)) continue;

  test('QF-157 '+id+' waits for an already expanded search instead of toggling it closed',async t=>{
    const w=page('<button aria-label="Search" aria-expanded="true"></button><input type="search" hidden>',base_url);
    t.after(()=>w.close());
    const button=w.document.querySelector('button');
    const field=w.document.querySelector('input');
    let clicks=0;
    button.onclick=()=>{clicks++;button.setAttribute('aria-expanded','false');};
    w.setTimeout(()=>{if(button.getAttribute('aria-expanded')==='true') field.hidden=false;},20);
    assert.equal(await siteSearch(w,'film'),true);
    assert.equal(clicks,0);
    assert.equal(field.value,'film');
  });

  test('QF-157 '+id+' skips a searchbox with an unresolved referenced name',async t=>{
    const w=page('<input type="search" aria-labelledby="not-mounted" value="existing">'+
      '<span id="local">వెతకండి</span><header><input type="search" aria-labelledby="local"></header>',base_url);
    t.after(()=>w.close());
    const [retained,current]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'film'),true);
    assert.equal(retained.value,'existing');
    assert.equal(current.value,'film');
  });

  test('QF-157 '+id+' skips an explicitly read-only search field',async t=>{
    const w=page('<input role="searchbox" aria-readonly="true" value="existing"><header><input type="search"></header>',base_url);
    t.after(()=>w.close());
    const [readonly,current]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'film'),true);
    assert.equal(readonly.value,'existing');
    assert.equal(current.value,'film');
  });

  test('QF-157 '+id+' refuses a search field that becomes read-only on focus',async t=>{
    const w=page('<input type="search" value="existing">',base_url);
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    field.onfocus=()=>field.setAttribute('aria-readonly','true');
    assert.equal(await siteSearch(w,'film'),false);
    assert.equal(field.value,'existing');
  });

  test('QF-157 '+id+' page health does not mark an ARIA read-only search as actionable',t=>{
    const w=page('<input type="search" aria-readonly="true" value="existing">',base_url);
    t.after(()=>w.close());
    assert.equal(pageCheck(w).search,false);
    w.document.querySelector('input').setAttribute('aria-readonly','false');
    assert.equal(pageCheck(w).search,true);
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['tubi','pluto_tv','apple_tv'].includes(id)) continue;
  const scope=id==='apple_tv'?'Audio & Subtitles':'Live TV Guide';
  test('QF-158 '+id+' preserves local search in an implicitly named region',async t=>{
    const w=page('<span id="scope">'+scope+'</span><section aria-labelledby="scope">'+
      '<div role="search"><input type="search" value="existing"></div></section>'+
      '<header><input type="search" placeholder="Search channels, movies and shows"></header>',base_url);
    t.after(()=>w.close());
    const [local,catalog]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'film'),true);
    assert.equal(local.value,'existing');
    assert.equal(catalog.value,'film');
  });
  test('QF-158 '+id+' cancels query when a named section changes scope on focus',async t=>{
    const w=page('<section aria-label="Browse"><input type="search" value="existing"></section>',base_url);
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    field.onfocus=()=>field.parentElement.setAttribute('aria-label',scope);
    assert.equal(await siteSearch(w,'film'),false);
    assert.equal(field.value,'existing');
  });
  test('QF-158 '+id+' rejects an implicitly scoped search launcher',async t=>{
    const w=page('<section aria-label="'+scope+'"><button aria-label="Search"></button></section>'+
      '<header><button aria-label="Search"></button></header>',base_url);
    t.after(()=>w.close());
    const hits=[];
    w.document.onclick=e=>{
      hits.push(e.target.parentElement.tagName);
      e.target.insertAdjacentHTML('afterend','<input type="search">');
    };
    assert.equal(await siteSearch(w,'film'),true);
    assert.deepEqual(hits,['HEADER']);
  });
  test('QF-158 '+id+' page health excludes unsafe search launchers',t=>{
    const w=page('<a href="/search" target="_blank">Search</a><a href="/search/" download>Search</a>'+
      '<form id="form"></form><button form="form" aria-label="Search"></button>',base_url);
    t.after(()=>w.close());
    assert.equal(pageCheck(w).launcher,false);
    w.document.querySelector('a').removeAttribute('target');
    assert.equal(pageCheck(w).launcher,true);
  });
  if(id!=='apple_tv') test('QF-158 '+id+' preserves Search this guide filter',async t=>{
    const w=page('<input type="search" aria-label="Search this guide" value="sports">'+
      '<header><input type="search" placeholder="Search channels, movies and shows"></header>',base_url);
    t.after(()=>w.close());
    const [local,catalog]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'film'),true);
    assert.equal(local.value,'sports');
    assert.equal(catalog.value,'film');
  });
}

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!['twitch','crunchyroll'].includes(id)) continue;
  const scope=id==='twitch'?'Stream Chat':'Comments';
  const shortcut=id==='twitch'?'Live TV':'Episodes';
  const offscreen=()=>({width:200,height:100,left:-220,right:-20,top:0,bottom:100});
  test('QF-159 '+id+' preserves a named sidebar search during catalog handoff',async t=>{
    const w=page('<h2 id="sidebar">'+scope+'</h2><aside aria-labelledby="sidebar">'+
      '<div role="search"><input type="search" value="existing"></div></aside>'+
      '<header><input type="search"></header>',base_url);
    t.after(()=>w.close());
    const [local,catalog]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'series'),true);
    assert.equal(local.value,'existing');
    assert.equal(catalog.value,'series');
  });
  test('QF-159 '+id+' skips a named sidebar launcher',async t=>{
    const w=page('<div role="complementary" aria-label="'+scope+'"><button aria-label="Search"></button></div>'+
      '<header><button aria-label="Search"></button></header>',base_url);
    t.after(()=>w.close());
    const hits=[];
    w.document.onclick=e=>{
      hits.push(e.target.parentElement.tagName);
      e.target.insertAdjacentHTML('afterend','<input type="search">');
    };
    assert.equal(await siteSearch(w,'series'),true);
    assert.deepEqual(hits,['HEADER']);
  });
  test('QF-159 '+id+' cancels query when focused field becomes sidebar search',async t=>{
    const w=page('<aside aria-label="Browse"><input type="search" value="existing"></aside>',base_url);
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    field.onfocus=()=>field.parentElement.setAttribute('aria-label',scope);
    assert.equal(await siteSearch(w,'series'),false);
    assert.equal(field.value,'existing');
  });
  test('QF-159 '+id+' selects visible shortcut instead of parked duplicate',t=>{
    const w=page('<nav><a href="/old">'+shortcut+'</a><a href="/catalog">'+shortcut+'</a></nav>',base_url);
    t.after(()=>w.close());
    const hits=[];
    w.document.querySelector('a').getBoundingClientRect=offscreen;
    w.document.onclick=e=>{e.preventDefault();hits.push(e.target.pathname);};
    assert.deepEqual(siteItems(w),[shortcut]);
    assert.deepEqual(siteItems(w,false,shortcut),[shortcut]);
    assert.deepEqual(hits,['/catalog']);
  });
  test('QF-159 '+id+' rejects a pending shortcut parked offscreen',t=>{
    const w=page('<nav><a href="/catalog">'+shortcut+'</a></nav>',base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    assert.deepEqual(siteItems(w),[shortcut]);
    w.document.querySelector('a').getBoundingClientRect=offscreen;
    assert.deepEqual(siteItems(w,false,shortcut),[]);
    assert.equal(clicks,0);
  });
  test('QF-159 '+id+' page health excludes post-local search controls',t=>{
    const w=page('<div role="log"><input type="search"><button aria-label="Search"></button></div>',base_url);
    t.after(()=>w.close());
    assert.equal(pageCheck(w).search,false);
    assert.equal(pageCheck(w).launcher,false);
    w.document.body.insertAdjacentHTML('beforeend','<header><input type="search"><button aria-label="Search"></button></header>');
    assert.equal(pageCheck(w).search,true);
    assert.equal(pageCheck(w).launcher,true);
  });
}

test('QF-159 vertically scrolled navigation and headings remain reachable',t=>{
  const w=page('<nav><a href="/catalog">Episodes</a></nav><h2>Continue Watching</h2>','https://www.crunchyroll.com/');
  t.after(()=>w.close());
  let clicks=0,scrolls=0;
  w.document.onclick=e=>{e.preventDefault();clicks++;};
  for(const el of w.document.querySelectorAll('a,h2')) el.getBoundingClientRect=()=>({width:200,height:100,left:0,right:200,top:-200,bottom:-100});
  w.document.querySelector('h2').scrollIntoView=()=>scrolls++;
  assert.deepEqual(siteItems(w),['Episodes','Continue Watching']);
  assert.deepEqual(siteItems(w,false,'Episodes'),['Episodes']);
  assert.equal(clicks,1);
  assert.deepEqual(siteItems(w),['Episodes','Continue Watching']);
  assert.deepEqual(siteItems(w,false,'Continue Watching'),['Continue Watching']);
  assert.equal(scrolls,1);
});

const dockArtist = {
  spotify:'<span data-testid="context-item-info-subtitles">DOM artist</span>',
  amazon_music:'<span id="nowPlayingSubtitle">DOM artist</span>',
  pandora:'<span data-qa="playing_artist_name">DOM artist</span>',
  youtube_music:'<span class="byline">DOM artist</span>'
};
for (const [service,host,html] of dockFixtures) {
  const setup = (t,metadata) => {
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    Object.defineProperty(w.navigator,'mediaSession',{value:{metadata}});
    return w;
  };
  const inspect = async w=>JSON.parse(await command(w,service,'inspect'));
  test('QF-163 '+service+' does not borrow fields from a different session title',async t=>{
    const w=setup(t,{title:'Old song',artist:'Old artist',artwork:[{src:'https://example.org/old.jpg'}]});
    const state=await inspect(w);
    assert.equal(state.title,'Song');
    assert.equal(state.artist,'');
    assert.equal(state.artwork,'');
  });

  test('QF-163 '+service+' does not borrow fields from an untitled session',async t=>{
    const w=setup(t,{title:'   ',artist:'Old artist',artwork:[{src:'https://example.org/old.jpg'}]});
    const state=await inspect(w);
    assert.equal(state.title,'Song');
    assert.equal(state.artist,'');
    assert.equal(state.artwork,'');
  });

  test('QF-163 '+service+' session fallback does not combine stale DOM details',async t=>{
    const w=setup(t,{title:'New song',artist:'New artist',artwork:[{src:'https://example.org/new.jpg'}]});
    const bar=w.document.body.firstElementChild;
    bar.querySelector('b').textContent=' ';
    bar.insertAdjacentHTML('beforeend',dockArtist[service]+'<img src="https://example.org/old.jpg">');
    const state=await inspect(w);
    assert.equal(state.title,'New song');
    assert.equal(state.artist,'New artist');
    assert.equal(state.artwork,'https://example.org/new.jpg');
  });

  test('QF-163 '+service+' skips empty session artwork slots for a matching title',async t=>{
    const w=setup(t,{title:' Song ',artist:'Session artist',artwork:[{src:''},{src:'https://example.org/new.jpg'}]});
    const state=await inspect(w);
    assert.equal(state.title,'Song');
    assert.equal(state.artist,'Session artist');
    assert.equal(state.artwork,'https://example.org/new.jpg');
  });

  test('QF-163 '+service+' does not borrow artwork when same-title artists disagree',async t=>{
    const w=setup(t,{title:'Song',artist:'Other artist',artwork:[{src:'https://example.org/old.jpg'}]});
    w.document.body.firstElementChild.insertAdjacentHTML('beforeend',dockArtist[service]);
    const state=await inspect(w);
    assert.equal(state.title,'Song');
    assert.equal(state.artist,'DOM artist');
    assert.equal(state.artwork,'');
  });

  test('QF-163 '+service+' retains complete DOM metadata during catalog navigation',async t=>{
    const w=setup(t,{title:'Old song',artist:'Old artist',artwork:[{src:'https://example.org/old.jpg'}]});
    w.document.body.firstElementChild.insertAdjacentHTML('beforeend',dockArtist[service]+'<img src="https://example.org/current.jpg">');
    const before=await inspect(w);
    w.history.pushState({},'','/search');
    const after=await inspect(w);
    assert.equal(after.title,'Song');
    assert.equal(after.artist,'DOM artist');
    assert.equal(after.artwork,'https://example.org/current.jpg');
    assert.equal(after.token,before.token);
    assert.equal(await command(w,service,'toggle',0,after.token),'ok');
  });
}

for (const [name,url,local,global] of [
  ['Spotify','https://open.spotify.com/','<section aria-label="Search in this playlist"><div role="search"><input type="search"><button aria-label="Search"></button></div></section>','<input data-testid="search-input" type="text">'],
  ['Pandora','https://www.pandora.com/','<section aria-label="Search in your collection"><input type="search"><button aria-label="Search"></button></section>','<input type="search" aria-label="Search songs">'],
  ['Amazon Music','https://music.amazon.com/','<input type="search" placeholder="Search this queue">','<input type="search" aria-label="Search artists">'],
  ['Tubi','https://tubitv.com/','<section aria-label="Live TV Guide"><input type="search"><button aria-label="Search"></button></section>','<input type="search" aria-label="Search channels, movies and shows">'],
  ['Pluto TV','https://pluto.tv/','<input type="search" aria-label="Search this guide">','<input type="search" placeholder="Search movies">'],
  ['Apple TV','https://tv.apple.com/','<section aria-label="Audio &amp; Subtitles"><input type="search"><button aria-label="Search"></button></section>','<input type="search">'],
  ['Twitch','https://www.twitch.tv/','<aside aria-label="Stream Chat"><input type="search"><button aria-label="Search"></button></aside>','<input type="search">'],
  ['Crunchyroll','https://www.crunchyroll.com/','<aside aria-label="Episode Comments"><input type="search"><button aria-label="Search"></button></aside>','<input type="search">'],
  ['Facebook','https://m.facebook.com/','<input type="search" aria-label="Search comments">','<input type="search" aria-label="Search people">'],
  ['Instagram','https://www.instagram.com/','<input type="search" aria-label="Write a comment">','<input type="search">'],
  ['Netflix','https://www.netflix.com/','<input type="search" aria-labelledby="unmounted">','<input data-uia="search-box-input" type="text">']
]) {
  test('QF-222 '+name+' page health distinguishes local and global search',t=>{
    const w=page(local,url);
    t.after(()=>w.close());
    assert.equal(pageCheck(w).search,false);
    assert.equal(pageCheck(w).launcher,false);
    w.document.body.insertAdjacentHTML('beforeend','<header>'+global+'<button aria-label="Search"></button></header>');
    assert.equal(pageCheck(w).search,true);
    assert.equal(pageCheck(w).launcher,true);
  });
}

for (const [name,url,html] of [
  ['Netflix','https://www.netflix.com/','<button data-uia="search-box-launcher"></button>'],
  ['Spotify','https://open.spotify.com/','<button data-testid="search-button"></button>'],
  ['Instagram','https://www.instagram.com/','<a href="/explore/search/">Search</a>'],
  ['YouTube Music','https://music.youtube.com/','<ytmusic-search-box><button id="search-icon"></button></ytmusic-search-box>']
]) {
  test('QF-222 '+name+' page health recognizes actual supported launchers without activating them',t=>{
    const w=page(html,url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.equal(pageCheck(w).launcher,true);
    assert.equal(clicks,0);
  });
}

for (const [name,url,html] of [
  ['Prime','https://www.primevideo.com/','<video data-preview="true"></video>'],
  ['Disney','https://www.disneyplus.com/','<div class="ad-showing"><video></video></div>'],
  ['Spotify','https://open.spotify.com/','<audio data-testid="preview"></audio>']
]) {
  test('QF-222 '+name+' does not report marked preview or ad as audible playback',t=>{
    const w=page(html,url);
    t.after(()=>w.close());
    const marked=media(w.document.querySelector('video,audio'));
    assert.equal(marked.muted,false);
    assert.equal(pageCheck(w).audio,false);
    // Parked music/audio may legitimately have no rendered video.
    w.document.body.insertAdjacentHTML('beforeend','<audio hidden></audio>');
    media(w.document.querySelector('audio:last-child'));
    assert.equal(pageCheck(w).audio,true);
  });
}

test('QF-222 page health reads no field values or activates controls',t=>{
  const w=page('<input type="search" aria-labelledby="search-label"><span id="search-label">Search</span><button aria-label="Search"></button>',
    'https://www.netflix.com/');
  t.after(()=>w.close());
  const input=w.document.querySelector('input');
  Object.defineProperty(input,'value',{get(){assert.fail('read private field value');}});
  input.focus=()=>assert.fail('focused field');
  w.document.querySelector('button').click=()=>assert.fail('activated launcher');
  const flags=pageCheck(w);
  assert.equal(flags.search,true);
  assert.equal(flags.launcher,true);
  assert.ok(Object.values(flags).every(value=>typeof value==='boolean'));
});

test('QF-222 native source composes the same shared navigation helpers for page health',()=>{
  assert.match(source,/static let pageCheckScript = pageNavigationSource \+ "\\n" \+ BundledScript\.source\("PageCheck"\)/);
  assert.match(source,/static let pageNavigationSource = closedDialogSource \+ "\\n" \+ BundledScript\.source\("PageDraft"\)/);
});

test('QF-223 stale visible filter markers do not report hidden content',t=>{
  const w=page('<style id="stillfeed-style">[data-stillfeed-hidden]{display:none!important}</style>'+
    '<aside style="display:block!important" data-stillfeed-hidden="block_ad_banners"></aside>'+
    '<section style="display:block!important" data-stillfeed-hidden="hide_recommendation_rows"></section>');
  t.after(()=>w.close());
  assert.equal(w.getComputedStyle(w.document.querySelector('aside')).display,'block');
  const flags=pageCheck(w);
  assert.equal(flags.style,true);
  assert.equal(flags.banner,false);
  assert.equal(flags.shelf,false);
  // A stale marker must not mask valid evidence later in the document.
  const row=w.document.createElement('section');
  row.setAttribute('data-stillfeed-hidden','hide_recommendation_rows');
  w.document.body.append(row);
  assert.equal(pageCheck(w).shelf,true);
});
for(const [name,style,disable] of [
  ['missing','',false],
  ['empty','<style id="stillfeed-style"></style>',false],
  ['unrelated','<style id="stillfeed-style">aside{display:none}</style>',false],
  ['disabled','<style id="stillfeed-style">[data-stillfeed-hidden]{display:none!important}</style>',true]
]){
  test('QF-223 '+name+' filter stylesheet is not evidence of a hidden filter match',t=>{
    const w=page(style+'<aside style="display:none" data-stillfeed-hidden="block_ad_banners"></aside>'+
      '<section style="display:none" data-stillfeed-hidden="hide_recommendation_rows"></section>');
    t.after(()=>w.close());
    if(disable) w.document.querySelector('#stillfeed-style').sheet.disabled=true;
    const flags=pageCheck(w);
    assert.equal(flags.style,!!style);
    assert.equal(flags.banner,false);
    assert.equal(flags.shelf,false);
  });
}
test('QF-223 real filter hiding is observed without viewport geometry or DOM changes',t=>{
  const w=page('<style id="stillfeed-style">[data-stillfeed-hidden]{display:none!important}</style>'+
    '<aside data-stillfeed-hidden="block_ad_banners"></aside>'+
    '<section data-stillfeed-hidden="hide_recommendation_rows"></section>');
  t.after(()=>w.close());
  for(const el of w.document.querySelectorAll('[data-stillfeed-hidden]'))
    el.getBoundingClientRect=()=>assert.fail('hidden evidence must not require layout geometry');
  const before=w.document.documentElement.outerHTML;
  const flags=pageCheck(w);
  assert.ok(flags.style && flags.banner && flags.shelf);
  assert.equal(w.document.documentElement.outerHTML,before);
});
test('QF-223 nonmatching media stylesheet does not report marked content',t=>{
  const w=page('<style id="stillfeed-style" media="print">[data-stillfeed-hidden]{display:none!important}</style>'+
    '<aside style="display:none" data-stillfeed-hidden="block_ad_banners"></aside>');
  t.after(()=>w.close());
  w.matchMedia=media=>({matches:media==='screen'});
  assert.equal(pageCheck(w).banner,false);
  w.document.querySelector('style').media='screen';
  assert.equal(pageCheck(w).banner,true);
});
test('QF-223 inaccessible stylesheet rules do not suppress other page health flags',t=>{
  const w=page('<style id="stillfeed-style">[data-stillfeed-hidden]{display:none!important}</style>'+
    '<input type="search"><aside data-stillfeed-hidden="block_ad_banners"></aside>');
  t.after(()=>w.close());
  Object.defineProperty(w.document.querySelector('style'),'sheet',{value:{get cssRules(){throw new Error('unavailable');}}});
  const flags=pageCheck(w);
  assert.ok(flags.search && flags.style);
  assert.equal(flags.banner,false);
});

for(const [name,setup] of [
  ['document fullscreen',(w,v)=>{Object.defineProperty(w.document,'fullscreenElement',{value:v});}],
  ['active PiP',(w,v)=>{w.document.pictureInPictureElement=v;}],
  ['WebKit fullscreen',(w,v)=>{v.webkitDisplayingFullscreen=true;}],
  ['WebKit PiP',(w,v)=>{v.webkitPresentationMode='picture-in-picture';}],
  ['invalidated pin',(w,v)=>{w.__quietFeedMiniVideo={invalidated:true,element:new WeakRef(v)};}],
  ['stale pinned source',(w,v)=>{v.classList.add('quietfeed-mini-player-video');w.__quietFeedMiniVideo={element:new WeakRef(v),url:w.location.href,source:'previous-source'};}]
]){
  test('QF-224 passive PiP respects '+name,async t=>{
    const w=page('<video></video>');
    t.after(()=>w.close());
    const v=media(w.document.querySelector('video'));
    v.requestPictureInPicture=async()=>assert.fail('unexpected handoff');
    setup(w,v);
    const flags=pageCheck(w);
    assert.equal(flags.playing,true);
    assert.equal(flags.pip,false);
    assert.equal(await startPiP(w),false);
    assert.equal(w.__quietFeedPiP,undefined);
  });
}
test('QF-224 passive PiP reports only the player active handoff would choose',async t=>{
  const w=page('<video></video><video muted></video>');
  t.after(()=>w.close());
  const [main,other]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  main.disablePictureInPicture=true;
  other.requestPictureInPicture=async()=>assert.fail('must not substitute a feed player');
  assert.equal(pageCheck(w).pip,false);
  assert.equal(await startPiP(w),false);
  main.disablePictureInPicture=false;
  main.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=main;};
  assert.equal(pageCheck(w).pip,true);
  assert.equal(await startPiP(w),true);
});
for(const [name,probe] of [
  ['missing',undefined],
  ['non-callable',true],
  ['throwing',()=>{throw new Error('unsupported');}],
  ['non-boolean',()=> 'false']
]){
  test('QF-224 '+name+' WebKit capability does not break passive health or imply PiP',async t=>{
    const w=page('<input type="search"><video></video>');
    t.after(()=>w.close());
    const v=media(w.document.querySelector('video'));
    v.webkitSetPresentationMode=()=>assert.fail('unsupported WebKit action');
    v.webkitSupportsPresentationMode=probe;
    const flags=pageCheck(w);
    assert.equal(flags.search,true);
    assert.equal(flags.playing,true);
    assert.equal(flags.pip,false);
    assert.equal(await startPiP(w),false);
    assert.equal(w.__quietFeedPiP,undefined);
  });
}
test('QF-224 valid pinned video is the only eligible PiP handoff',async t=>{
  const w=page('<video></video><video class="quietfeed-mini-player-video"></video>');
  t.after(()=>w.close());
  const [other,pinned]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  w.__quietFeedMiniVideo={element:new WeakRef(pinned),url:w.location.href,source:pinned.currentSrc};
  other.requestPictureInPicture=async()=>assert.fail('non-owner selected');
  assert.equal(pageCheck(w).pip,false);
  pinned.requestPictureInPicture=async()=>{w.document.pictureInPictureElement=pinned;};
  assert.equal(pageCheck(w).pip,true);
  assert.equal(await startPiP(w),true);
});
test('QF-224 malformed mini ownership cannot break page health or select another video',async t=>{
  const w=page('<input type="search"><video></video>');
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'));
  v.requestPictureInPicture=async()=>assert.fail('must not substitute a player');
  w.__quietFeedMiniVideo={element:{deref:true}};
  const flags=pageCheck(w);
  assert.equal(flags.search,true);
  assert.equal(flags.pip,false);
  assert.equal(await startPiP(w),false);
});
test('QF-224 YouTube Music PiP requires the music provider origin',async t=>{
  const w=page('<ytmusic-player><video></video></ytmusic-player>','https://www.youtube.com/');
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'));
  v.requestPictureInPicture=async()=>assert.fail('wrong origin');
  assert.equal(pageCheck(w,true).pip,false);
  assert.equal(await startPiP(w,true),false);
});
test('QF-224 standard API remains available when WebKit explicitly lacks the mode',async t=>{
  const w=page('<video></video>');
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'));
  v.webkitSupportsPresentationMode=()=>false;
  v.webkitSetPresentationMode=()=>assert.fail('unsupported mode');
  let calls=0;
  v.requestPictureInPicture=async()=>{calls++;w.document.pictureInPictureElement=v;};
  assert.equal(pageCheck(w).pip,true);
  assert.equal(calls,0);
  assert.equal(await startPiP(w),true);
  assert.equal(calls,1);
});

const pageVideoStateKeys=['playing','videoPaused','videoNotReady','videoEnded','videoError'];
function assertPageVideoState(flags,expected){
  assert.equal(flags.video,expected!==null);
  for(const key of pageVideoStateKeys) assert.equal(flags[key],key===expected,key);
}
for(const [name,setup,expected] of [
  ['playing',()=>{},'playing'],
  ['ready paused',v=>{v.paused=true;},'videoPaused'],
  ['ended',v=>{v.paused=true;Object.defineProperty(v,'ended',{value:true});},'videoEnded'],
  ['errored',v=>{v.paused=true;Object.defineProperty(v,'error',{value:{code:4,get message(){assert.fail('private error text read');}}});},'videoError'],
  ['not ready paused',v=>{v.paused=true;v.readyState=0;},'videoNotReady'],
  ['not ready unpaused',v=>{v.readyState=1;},'videoNotReady'],
  ['zero intrinsic width',v=>{v.videoWidth=0;},'videoNotReady']
]){
  test('QF-225 visible video state distinguishes '+name,t=>{
    const w=page('<input type="search"><video></video>');
    t.after(()=>w.close());
    const v=media(w.document.querySelector('video'));
    v.play=v.pause=()=>assert.fail('transport invoked');
    setup(v);
    const flags=pageCheck(w);
    assertPageVideoState(flags,expected);
    assert.equal(flags.search,true);
    assert.equal(flags.pip,false);
  });
}
test('QF-225 all providers expose only sanitized explicit media state',()=>{
  const {platforms}=require('../../QuietFeed/Filtering/rules.json');
  for(const p of platforms){
    const music=p.id==='youtube_music';
    const w=page('<div role="alert">DRM login error private details</div>'+
      (music?'<ytmusic-player><video></video></ytmusic-player>':'<video></video>'),p.base_url);
    try {
      const v=media(w.document.querySelector('video'),true);
      assertPageVideoState(pageCheck(w,music),'videoPaused');
      Object.defineProperty(v,'error',{value:{code:4,get message(){assert.fail('private message read');}}});
      const flags=pageCheck(w,music);
      assertPageVideoState(flags,'videoError');
      assert.ok(Object.values(flags).every(value=>typeof value==='boolean'),p.id);
      assert.ok(!JSON.stringify(flags).includes('private'),p.id);
    } finally { w.close(); }
  }
});
test('QF-225 hidden and marked error previews do not count as visible video failures',t=>{
  const w=page('<video hidden></video><div data-preview="true"><video></video></div><div class="ad-showing"><video></video></div>');
  t.after(()=>w.close());
  for(const v of w.document.querySelectorAll('video')){
    media(v,true);
    Object.defineProperty(v,'error',{value:{code:2}});
  }
  assertPageVideoState(pageCheck(w),null);
});
test('QF-225 usable video takes precedence over errors and ended media',t=>{
  const w=page('<video></video><video></video><video></video>');
  t.after(()=>w.close());
  const [main,error,ended]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  Object.defineProperty(error,'error',{value:{code:2}});
  Object.defineProperty(ended,'ended',{value:true});
  assertPageVideoState(pageCheck(w),'playing');
  main.paused=true;
  assertPageVideoState(pageCheck(w),'videoPaused');
  main.readyState=0;
  assertPageVideoState(pageCheck(w),'videoNotReady');
  main.hidden=true;
  assertPageVideoState(pageCheck(w),'videoError');
  error.hidden=true;
  assertPageVideoState(pageCheck(w),'videoEnded');
});
test('QF-225 isolated page check does not infer ownership of a DOM-marked pin',t=>{
  const w=page('<video class="quietfeed-mini-player-video"></video><video></video>');
  t.after(()=>w.close());
  for(const v of w.document.querySelectorAll('video')){
    media(v);
    v.requestPictureInPicture=()=>assert.fail('presentation action invoked');
  }
  assert.equal(w.__quietFeedMiniVideo,undefined);
  assert.equal(pageCheck(w).pip,false);
});
test('QF-225 passive bridge keys agree with the native strict schema',t=>{
  const w=page('<video></video>');
  t.after(()=>w.close());
  media(w.document.querySelector('video'));
  const diagnostics=require('node:fs').readFileSync(require('node:path').resolve(__dirname,'../../QuietFeed/Web/PlaybackDiagnostics.swift'),'utf8');
  const declaration=diagnostics.match(/let keys: Set<String> = \[([^\]]+)\]/);
  assert.ok(declaration);
  const nativeKeys=JSON.parse('['+declaration[1]+']').sort();
  assert.deepEqual(Object.keys(pageCheck(w)).sort(),nativeKeys);
  assert.match(source,/callAsyncJavaScript\(Self\.pageCheckScript,[\s\S]*?contentWorld: \.defaultClient\)/);
});

for (const [service,host,html] of dockFixtures) {
  test('QF-230 '+service+' refuses two simultaneously visible transport owners',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const inspect=()=>command(w,service,'inspect');
    const first=JSON.parse(await inspect());
    const old=w.document.body.firstElementChild;
    const replacement=old.cloneNode(true);
    old.after(replacement);
    let clicks=0;
    w.document.onclick=()=>clicks++;
    assert.equal(await command(w,service,'toggle',0,first.token),null);
    assert.equal(await inspect(),null);
    assert.equal(clicks,0);
    old.hidden=true;
    const fresh=JSON.parse(await inspect());
    assert.notEqual(fresh.token,first.token);
    assert.equal(await command(w,service,'toggle',0,fresh.token),'ok');
    assert.equal(clicks,1);
  });

  test('QF-230 '+service+' rejects a marked preview despite visible controls',async t=>{
    const w=page('<div data-preview="true">'+html.replace('Song','Preview')+'</div>'+html,'https://'+host+'/');
    t.after(()=>w.close());
    const inspect=()=>command(w,service,'inspect');
    const state=JSON.parse(await inspect());
    assert.equal(state.title,'Song');
    const targets=[];
    w.document.onclick=e=>targets.push(!!e.target.closest('[data-preview]'));
    assert.equal(await command(w,service,'toggle',0,state.token),'ok');
    assert.deepEqual(targets,[false]);
  });

  test('QF-230 '+service+' rejects duplicate toggles inside one player',async t=>{
    const w=page(html,'https://'+host+'/');
    t.after(()=>w.close());
    const inspect=()=>command(w,service,'inspect');
    const state=JSON.parse(await inspect());
    const button=w.document.querySelector('button');
    const clone=button.cloneNode(true);
    button.after(clone);
    assert.equal(await command(w,service,'toggle',0,state.token),null);
    assert.equal(await inspect(),null);
    clone.hidden=true;
    assert.notEqual(JSON.parse(await inspect()).token,state.token);
  });
}

test('QF-230 Amazon Music does not choose between light and shadow transport controls',async t=>{
  const w=page('<music-player><b slot="title">Song</b><button id="playPauseButton">Play</button></music-player>','https://music.amazon.com/');
  t.after(()=>w.close());
  const state=JSON.parse(await command(w,'amazon_music','inspect'));
  const root=w.document.querySelector('music-player');
  const shadow=root.attachShadow({mode:'open'});
  shadow.innerHTML='<slot></slot><music-button icon-name="pause"></music-button>';
  assert.equal(await command(w,'amazon_music','toggle',0,state.token),null);
  assert.equal(await command(w,'amazon_music','inspect'),null);
  root.querySelector('button').hidden=true;
  const fresh=JSON.parse(await command(w,'amazon_music','inspect'));
  let clicks=0;
  shadow.querySelector('music-button').onclick=()=>clicks++;
  assert.equal(await command(w,'amazon_music','toggle',0,fresh.token),'ok');
  assert.equal(clicks,1);
});

test('QF-230 Amazon Music nested provider root aliases share a single transport',async t=>{
  const w=page('<div id="transport"><music-player><b id="nowPlayingTitle">Song</b><button id="playPauseButton">Play</button></music-player></div>','https://music.amazon.com/');
  t.after(()=>w.close());
  const state=JSON.parse(await command(w,'amazon_music','inspect'));
  let clicks=0;
  w.document.onclick=()=>clicks++;
  assert.equal(await command(w,'amazon_music','toggle',0,state.token),'ok');
  assert.equal(clicks,1);
});

test('QF-230 Spotify ambiguous skip controls are unavailable, but toggle works',async t=>{
  const w=page('<footer data-testid="now-playing-bar"><b data-testid="context-item-info-title">Song</b><button data-testid="control-button-playpause">Play</button><button data-testid="control-button-skip-forward"></button><button data-testid="control-button-skip-forward"></button></footer>','https://open.spotify.com/');
  t.after(()=>w.close());
  const state=JSON.parse(await command(w,'spotify','inspect'));
  assert.equal(state.next,false);
  let clicks=0;
  w.document.onclick=()=>clicks++;
  assert.equal(await command(w,'spotify','next',0,state.token),null);
  assert.equal(await command(w,'spotify','toggle',0,state.token),'ok');
  assert.equal(clicks,1);
});

test('QF-230 Amazon Music excludes a preview container within an open shadow host',async t=>{
  const w=page('<music-player><b slot="title">Song</b><button id="playPauseButton">Play</button></music-player>','https://music.amazon.com/');
  t.after(()=>w.close());
  const root=w.document.querySelector('music-player');
  const shadow=root.attachShadow({mode:'open'});
  shadow.innerHTML='<slot></slot><div data-testid="preview"><music-button icon-name="pause"></music-button></div>';
  const state=JSON.parse(await command(w,'amazon_music','inspect'));
  let clicks=0;
  root.querySelector('button').onclick=()=>clicks++;
  assert.equal(await command(w,'amazon_music','toggle',0,state.token),'ok');
  assert.equal(clicks,1);
});

test('QF-230 Spotify never offers a form-associated toggle as a dock owner',async t=>{
  const w=page('<form id="account"></form><footer data-testid="now-playing-bar"><b data-testid="context-item-info-title">Song</b><button data-testid="control-button-playpause" form="account">Submit</button><button data-testid="control-button-playpause">Play</button></footer>','https://open.spotify.com/');
  t.after(()=>w.close());
  const state=JSON.parse(await command(w,'spotify','inspect'));
  const [formButton,playerButton]=w.document.querySelectorAll('button');
  formButton.onclick=()=>assert.fail('form control clicked');
  let clicks=0;
  playerButton.onclick=()=>clicks++;
  assert.equal(await command(w,'spotify','toggle',0,state.token),'ok');
  assert.equal(clicks,1);
});

test('QF-230 Spotify leaves an explicit ad transport alone',async t=>{
  const w=page('<footer data-testid="now-playing-bar"><b data-testid="context-item-info-title">Song</b><button data-testid="control-button-playpause">Play</button></footer>','https://open.spotify.com/');
  t.after(()=>w.close());
  const first=JSON.parse(await command(w,'spotify','inspect'));
  const root=w.document.querySelector('footer');
  root.classList.add('ad-interrupting');
  assert.equal(await command(w,'spotify','toggle',0,first.token),null);
  assert.equal(await command(w,'spotify','inspect'),null);
  root.classList.remove('ad-interrupting');
  assert.notEqual(JSON.parse(await command(w,'spotify','inspect')).token,first.token);
});

const longForm231 = ['netflix','amazon_prime','disney_plus','hulu','hbo_max','paramount_plus','peacock'];
for(const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if(!longForm231.includes(id)) continue;
  const wrap=body=>'<div '+(playerWrappers[id] || 'class="video-player"')+'>'+body+'</div>';
  const player=wrap('<video></video><button>Next Episode</button>');
  test('QF-231 '+id+' cancels a pending episode shortcut when a second player exposes the same action',t=>{
    const w=page('<nav><a href="/list">Watchlist</a></nav>'+player,base_url);
    t.after(()=>w.close());
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    assert.deepEqual(siteItems(w),['Watchlist','Next Episode']);
    w.document.body.insertAdjacentHTML('beforeend',player);
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicks,0);
    assert.deepEqual(siteItems(w,false,'','duplicate'),['Watchlist']);
    assert.deepEqual(siteItems(w,false,'Next Episode','duplicate'),[]);
    const [old,current]=w.document.querySelectorAll('video');
    old.parentElement.hidden=true;
    assert.deepEqual(siteItems(w,false,'','fresh'),['Watchlist','Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode','fresh'),['Next Episode']);
    assert.equal(clicks,1);
    assert.equal(current.parentElement.hidden,false);
  });

  test('QF-231 '+id+' suppresses duplicate aliases within one player without hiding distinct controls',t=>{
    const w=page(wrap('<video></video><button>Next Episode</button><button>Play Next Episode</button><button>Next Episode</button>'+
      '<button>Audio &amp; Subtitles</button><button>Skip Intro</button>'),base_url);
    t.after(()=>w.close());
    const clicked=[];
    w.document.onclick=e=>clicked.push(e.target.textContent);
    assert.deepEqual(siteItems(w),['Audio & Subtitles','Skip Intro']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),[]);
    assert.equal(clicked.length,0);
    assert.deepEqual(siteItems(w),['Audio & Subtitles','Skip Intro']);
    assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),['Audio & Subtitles']);
    assert.deepEqual(clicked,['Audio & Subtitles']);
  });

  test('QF-231 '+id+' ignores hidden, preview, disabled and offscreen duplicate controls',t=>{
    const w=page(wrap('<video></video><button hidden>Next Episode</button>'+
      '<button disabled>Next Episode</button><button data-preview="true">Next Episode</button>'+
      '<button style="opacity:0">Next Episode</button><button>Next Episode</button>'+
      '<button>Next Episode</button>'),base_url);
    t.after(()=>w.close());
    const buttons=w.document.querySelectorAll('button');
    buttons[3].style.opacity='0';
    buttons[4].getBoundingClientRect=()=>({width:100,height:30,top:-90,bottom:-60,left:0,right:100});
    const clicks=[];
    w.document.onclick=e=>clicks.push(e.target);
    assert.deepEqual(siteItems(w),['Next Episode']);
    assert.deepEqual(siteItems(w,false,'Next Episode'),['Next Episode']);
    assert.equal(clicks.length,1);
    assert.equal(clicks[0],buttons[5]);
  });
}

test('QF-231 duplicate player panel controls cannot open an ambiguous episode or caption panel',t=>{
  const w=page('<div class="video-player"><video></video>'+
    '<button aria-expanded="false" aria-controls="episodes-a">Episodes</button>'+
    '<button aria-expanded="false" aria-controls="captions-a">Audio &amp; Subtitles</button></div>'+
    '<div id="episodes-a" hidden></div><div id="captions-a" hidden></div>','https://www.netflix.com/');
  t.after(()=>w.close());
  const bar=w.document.querySelector('.video-player');
  let hits=0;
  w.document.onclick=()=>hits++;
  assert.deepEqual(siteItems(w),['Episodes','Audio & Subtitles']);
  bar.insertAdjacentHTML('beforeend','<button aria-expanded="false" aria-controls="episodes-b">Episodes</button>');
  assert.deepEqual(siteItems(w,false,'Episodes'),[]);
  assert.deepEqual(siteItems(w),['Audio & Subtitles']);
  bar.insertAdjacentHTML('beforeend','<button aria-expanded="false" aria-controls="captions-b">Subtitles</button>');
  assert.deepEqual(siteItems(w,false,'Audio & Subtitles'),[]);
  assert.deepEqual(siteItems(w),[]);
  assert.equal(hits,0);
});

test('QF-231 global guide navigation remains independent of duplicate playback controls',t=>{
  const w=page('<nav><a href="/guide">Live TV</a></nav>'+
    '<div class="video-player"><video></video><button>Next Episode</button><button>Next Episode</button></div>',
    'https://www.hulu.com/');
  t.after(()=>w.close());
  let clicks=0;
  w.document.onclick=e=>{e.preventDefault();clicks++;};
  assert.deepEqual(siteItems(w),['Live TV']);
  assert.deepEqual(siteItems(w,false,'Live TV'),['Live TV']);
  assert.equal(clicks,1);
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if (!longForm231.includes(id)) continue;
  test(id+' global episode heading survives earlier ambiguous player controls',t=>{
    const player='<div class="video-player"><video></video><button aria-expanded="false">Episodes</button></div>';
    const w=page(player,base_url);
    t.after(()=>w.close());
    let clicks=0,scrolls=0;
    w.document.onclick=()=>clicks++;
    assert.deepEqual(siteItems(w),['Episodes']);
    w.document.body.insertAdjacentHTML('beforeend',player+'<h2>Episodes</h2>');
    w.document.querySelector('h2').scrollIntoView=()=>scrolls++;
    // A pending player action must never silently switch to the heading.
    assert.deepEqual(siteItems(w,false,'Episodes'),[]);
    assert.equal(scrolls,0);
    assert.deepEqual(siteItems(w),['Episodes']);
    assert.deepEqual(siteItems(w,false,'Episodes'),['Episodes']);
    assert.equal(clicks,0);
    assert.equal(scrolls,1);
  });
}

for (const {name,url} of [
  {name:'Tubi',url:'https://tubitv.com/'},
  {name:'Pluto TV',url:'https://pluto.tv/'}
]) {
  test('QF-241 '+name+' global guide wins when a player-local guide control appears first',t=>{
    const w=page('<div class="video-player"><video></video><button aria-expanded="false">Live TV</button></div>'+
      '<nav><a href="/guide">Live TV</a></nav>',url);
    t.after(()=>w.close());
    const hits=[];
    w.document.querySelector('button').onclick=()=>hits.push('player');
    w.document.querySelector('a').onclick=e=>{e.preventDefault();hits.push('global');};
    assert.deepEqual(siteItems(w),['Live TV']);
    assert.deepEqual(siteItems(w,false,'Live TV'),['Live TV']);
    assert.deepEqual(hits,['global']);
  });
}

const social233={
  facebook:'Comment…',instagram:'Message...',
  x:'Reply …',threads:'Reply...',
  reddit:'Comment ...',tiktok:'Comment…',linkedin:'Message...'
};
for(const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  if(!Object.hasOwn(social233,id)) continue;
  const prompt=social233[id];
  test('QF-233 '+id+' skips a recycled search composer and preserves its draft',async t=>{
    const w=page('<span id="composer">'+prompt+'</span><input type="search" aria-labelledby="composer" value="unfinished">'+
      '<header><input type="search" aria-label="Message search"></header>',base_url);
    t.after(()=>w.close());
    const [draft,global]=w.document.querySelectorAll('input');
    let draftEvents=0;
    draft.oninput=()=>draftEvents++;
    assert.equal(await siteSearch(w,'new topic'),true);
    assert.equal(draft.value,'unfinished');
    assert.equal(draftEvents,0);
    assert.equal(global.value,'new topic');
  });

  test('QF-233 '+id+' protects a newly entered draft before a pending navigation tap',t=>{
    const w=page('<nav><a href="/notifications">Notifications</a></nav>'+
      '<input type="search" placeholder="'+prompt+'">',base_url);
    t.after(()=>w.close());
    const draft=w.document.querySelector('input');
    let clicks=0;
    w.document.onclick=e=>{e.preventDefault();clicks++;};
    assert.deepEqual(siteItems(w,true),['Notifications']);
    draft.value='unfinished';
    assert.deepEqual(siteItems(w,true,'Notifications'),[]);
    assert.deepEqual(siteItems(w,true),[]);
    assert.equal(clicks,0);
    assert.equal(draft.value,'unfinished');
    draft.value='';
    assert.deepEqual(siteItems(w,true),['Notifications']);
    assert.deepEqual(siteItems(w,true,'Notifications'),['Notifications']);
    assert.equal(clicks,1);
  });

  test('QF-233 '+id+' rechecks a retargeted composer after focus without overwriting it',async t=>{
    const w=page('<input type="search" aria-label="Search">',base_url);
    t.after(()=>w.close());
    const field=w.document.querySelector('input');
    field.onfocus=()=>{field.setAttribute('aria-label',prompt);field.value='unfinished';};
    assert.equal(await siteSearch(w,'new topic'),false);
    assert.equal(field.value,'unfinished');
  });

  test('QF-233 '+id+' passive health does not report a composer as global search',t=>{
    const w=page('<input type="search" aria-label="'+prompt+'" value="unfinished">',base_url);
    t.after(()=>w.close());
    const draft=w.document.querySelector('input');
    let events=0;
    draft.oninput=()=>events++;
    assert.equal(pageCheck(w).search,false);
    assert.equal(draft.value,'unfinished');
    assert.equal(events,0);
    w.document.body.insertAdjacentHTML('beforeend','<header><input type="search" aria-label="Message search"></header>');
    assert.equal(pageCheck(w).search,true);
  });
}

test('QF-233 explicit message search retains search semantics, not draft semantics',async t=>{
  const w=page('<nav><a href="/notifications">Notifications</a></nav>'+
    '<input type="search" placeholder="Message search" value="old query">','https://www.instagram.com/');
  t.after(()=>w.close());
  assert.deepEqual(siteItems(w,true),['Notifications']);
  assert.equal(pageCheck(w).search,true);
  assert.equal(await siteSearch(w,'new query'),true);
  assert.equal(w.document.querySelector('input').value,'new query');
});

for(const prompt of ['Write a comment…','Send a message to a friend','Add your reply here','Compose a reply…','Enter a comment...']) {
  test('QF-233 explicit composer prompt remains protected: '+prompt,async t=>{
    const w=page('<input type="search" placeholder="'+prompt+'" value="unfinished">'+
      '<header><input type="search" aria-label="Search"></header>','https://m.facebook.com/');
    t.after(()=>w.close());
    const [draft,global]=w.document.querySelectorAll('input');
    assert.equal(await siteSearch(w,'new topic'),true);
    assert.equal(draft.value,'unfinished');
    assert.equal(global.value,'new topic');
  });
}

test('QF-234 YouTube speed refuses simultaneous watch players and recovers after retirement',async t=>{
  const w=page('<div id="movie_player"><video class="html5-main-video"></video></div>'+
    '<div id="movie_player"><video class="html5-main-video"></video></div>', 'https://m.youtube.com/watch?v=test');
  t.after(()=>w.close());
  const [old,current]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  for(const v of [old,current]) Object.defineProperty(v,'duration',{value:300});
  assert.equal(await command(w,'youtube','speed',1.5),null);
  assert.equal(old.playbackRate,1);
  assert.equal(current.playbackRate,1);
  old.parentElement.setAttribute('aria-hidden','true');
  assert.equal(await command(w,'youtube','speed',1.5),'ok');
  assert.equal(old.playbackRate,1);
  assert.equal(current.playbackRate,1.5);
});

test('QF-234 YouTube speed considers every watch root but not feed fallbacks',async t=>{
  const w=page('<div id="movie_player" hidden><video></video></div>'+
    '<div id="movie_player"><video></video></div>'+
    '<div class="html5-video-player"><video class="html5-main-video"></video></div>', 'https://m.youtube.com/watch?v=test');
  t.after(()=>w.close());
  const [old,current,feed]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  for(const v of [old,current,feed]) Object.defineProperty(v,'duration',{value:300});
  assert.equal(await command(w,'youtube','speed',2),'ok');
  assert.deepEqual([old.playbackRate,current.playbackRate,feed.playbackRate],[1,2,1]);
});

for(const [service,host,action,label] of [
  ['youtube','m.youtube.com','queue','Show queue'],
  ['youtube_music','music.youtube.com','queue','Up next'],
  ['youtube_music','music.youtube.com','lyrics','Lyrics']
]) {
  for(const shape of service==='youtube_music' ? ['button','tab'] : ['button']) {
    test('QF-234 '+service+' '+action+' refuses duplicate '+shape+' and recovers after retirement',async t=>{
      const markup=shape==='button' ? '<button aria-label="'+label+'"></button>' :
        '<ytmusic-player-page><button role="tab">'+label+'</button></ytmusic-player-page>';
      const w=page(markup+markup,'https://'+host+'/');
      t.after(()=>w.close());
      const [old,current]=w.document.querySelectorAll('button');
      const calls=[];
      old.onclick=()=>calls.push('old');
      current.onclick=()=>calls.push('current');
      assert.equal(await command(w,service,action),null);
      assert.deepEqual(calls,[]);
      old.hidden=true;
      assert.equal(await command(w,service,action),'ok');
      assert.deepEqual(calls,['current']);
      current.setAttribute('aria-selected','true');
      assert.equal(await command(w,service,action),'ok');
      assert.deepEqual(calls,['current']);
    });
  }
}

test('QF-234 YouTube Music ambiguous queue buttons do not fall through to tabs',async t=>{
  const w=page('<button aria-label="Queue"></button><button aria-label="Up next"></button>'+
    '<ytmusic-player-page><button role="tab">Up next</button></ytmusic-player-page>','https://music.youtube.com/');
  t.after(()=>w.close());
  let clicks=0;
  w.document.addEventListener('click',()=>clicks++);
  assert.equal(await command(w,'youtube_music','queue'),null);
  assert.equal(clicks,0);
});

for (const {id,base_url} of require('../../QuietFeed/Filtering/rules.json').platforms) {
  test('QF-235 '+id+' leaves duplicate global fields alone and does not open a launcher',async t=>{
    const w=page('<input type="search" value="old"><input type="search" value="current">'+
      '<button aria-label="Search"></button>',base_url);
    t.after(()=>w.close());
    const [old,current]=w.document.querySelectorAll('input');
    let updates=0,clicks=0;
    w.document.addEventListener('input',()=>updates++);
    w.document.querySelector('button').onclick=()=>clicks++;
    assert.equal(await siteSearch(w,'new query'),false);
    assert.deepEqual([old.value,current.value],['old','current']);
    assert.equal(updates,0);
    assert.equal(clicks,0);
    assert.equal(w.document.querySelector('style'),null);
    old.hidden=true;
    assert.equal(await siteSearch(w,'new query'),true);
    assert.deepEqual([old.value,current.value],['old','new query']);
    assert.equal(updates,1);
    assert.equal(clicks,0);
  });

  test('QF-235 '+id+' rechecks unique ownership when focus mounts another search field',async t=>{
    const w=page('<input type="search" value="existing"><input type="search" value="replacement" hidden>',base_url);
    t.after(()=>w.close());
    const [first,second]=w.document.querySelectorAll('input');
    first.onfocus=()=>{second.hidden=false;};
    let updates=0;
    w.document.addEventListener('input',()=>updates++);
    assert.equal(await siteSearch(w,'private query'),false);
    assert.deepEqual([first.value,second.value],['existing','replacement']);
    assert.equal(updates,0);
    assert.equal(w.document.querySelector('style'),null);
  });

  test('QF-235 '+id+' refuses duplicate search launchers without opening either',async t=>{
    const w=page('<button aria-label="Open search"></button><button aria-label="Search"></button>'+
      '<input type="search" hidden>',base_url);
    t.after(()=>w.close());
    const [old,current]=w.document.querySelectorAll('button');
    const field=w.document.querySelector('input');
    const calls=[];
    old.onclick=()=>{calls.push('old');field.hidden=false;};
    current.onclick=()=>{calls.push('current');field.hidden=false;};
    assert.equal(await siteSearch(w,'term'),false);
    assert.deepEqual(calls,[]);
    assert.equal(field.value,'');
    old.hidden=true;
    assert.equal(await siteSearch(w,'term'),true);
    assert.deepEqual(calls,['current']);
    assert.equal(field.value,'term');
  });
}

test('QF-235 delayed search launcher refuses multiple newly mounted fields',async t=>{
  const w=page('<button aria-label="Search"></button><input type="search" value="left" hidden>'+
    '<input type="search" value="right" hidden>','https://m.youtube.com/');
  t.after(()=>w.close());
  const fields=Array.from(w.document.querySelectorAll('input'));
  w.document.querySelector('button').onclick=()=>fields.forEach(el=>el.hidden=false);
  assert.equal(await siteSearch(w,'term'),false);
  assert.deepEqual(fields.map(el=>el.value),['left','right']);
  assert.equal(w.document.querySelector('style'),null);
});

test('QF-235 unique search dialog field remains valid beside retained header fields',async t=>{
  const w=page('<input type="search" value="header"><input type="search" value="old">'+
    '<div role="dialog" aria-label="Search"><input type="search" value="dialog"></div>','https://www.netflix.com/');
  t.after(()=>w.close());
  assert.equal(await siteSearch(w,'term'),true);
  assert.deepEqual(Array.from(w.document.querySelectorAll('input'),el=>el.value),['header','old','term']);
});



// QF-249: sanitized structure observed on the public YouTube Music player page
// (2026-12-29). Keep the provider's custom elements and class/ID ownership, but
// omit artwork URLs, account data and the actual song identity.
test('QF-249 observed YouTube Music player-bar markup yields a stable dock state', async t => {
  const w = page(`
    <ytmusic-player-bar role="toolbar" aria-label="Player bar">
      <yt-icon-button class="previous-button" title="Previous"><button aria-label="Previous"></button></yt-icon-button>
      <yt-icon-button id="play-pause-button" class="play-pause-button" title="Pause"><button aria-label="Pause"></button></yt-icon-button>
      <yt-icon-button class="next-button" title="Next"><button aria-label="Next"></button></yt-icon-button>
      <yt-formatted-string class="title" role="heading">Observed track</yt-formatted-string>
      <yt-formatted-string class="byline"><a href="channel/observed">Observed artist</a></yt-formatted-string>
    </ytmusic-player-bar>
  `, 'https://music.youtube.com/watch?v=observed&list=RDAMVMobserved');
  t.after(() => w.close());
  const state = JSON.parse(await command(w, 'youtube_music', 'inspect'));
  assert.equal(state.title, 'Observed track');
  assert.equal(state.artist, 'Observed artist');
  assert.equal(state.playing, true);
  assert.ok(state.token);
  assert.equal(await command(w, 'youtube_music', 'toggle', 0, state.token), 'ok');
});

async function watchPanel(t) {
  const w=page('<div id="movie_player"><video></video></div>','https://m.youtube.com/watch?v=first');
  t.after(()=>w.close());
  const v=media(w.document.querySelector('video'),true);
  Object.defineProperties(v,{
    duration:{value:120}, seeking:{value:false,writable:true},
    seekable:{value:{length:2,start:i=>[5,80][i],end:i=>[60,120][i]},writable:true}
  });
  v.currentTime=22.2;
  const run=(...args)=>command(w,'youtube',...args);
  const state=JSON.parse(await run('inspect'));
  assert.ok(state?.token);
  return {w,v,run,state};
}

test('watch controls show speed and current interval, then seek once without starting playback',async t=>{
  const {v,run,state}=await watchPanel(t);
  assert.deepEqual(Object.keys(state).sort(),['end','position','rate','start','token']);
  assert.deepEqual([state.start,state.end,state.rate,state.position],[5,60,1,22.2]);
  assert.equal(await run('seek',23,state.token),'ok');
  assert.equal(v.currentTime,23);
  assert.equal(v.paused,true);
  assert.equal(await run('seek',24,state.token),null);
  assert.equal(v.currentTime,23);
});

test('watch controls permit quarter speed and refresh the displayed rate without a seekable range',async t=>{
  const {v,run,state}=await watchPanel(t);
  v.seekable={length:0};
  assert.equal(await run('speed',0.25,state.token),'ok');
  const next=JSON.parse(await run('inspect'));
  assert.deepEqual([next.rate,next.start,next.end],[0.25,0,0]);
  assert.equal(await run('seek',20,next.token),null);
  assert.equal(v.currentTime,22.2);
});

for (const reason of ['early','gap','other range','nan','stale','missing','route','source','replacement','live','ad','dialog','seeking','PiP']) {
  test('watch controls reject edits after '+reason,async t=>{
    const {w,v,run,state}=await watchPanel(t);
    if(reason==='stale') await run('inspect');
    if(reason==='route') w.history.pushState({},'','/watch?v=second');
    if(reason==='source') v.currentSrc='other';
    if(reason==='replacement') {
      const next=media(v.cloneNode(true));
      Object.defineProperty(next,'duration',{value:120});
      v.replaceWith(next);
    }
    if(reason==='live') v.parentElement.className='ytp-live';
    if(reason==='ad') v.parentElement.className='ad-interrupting';
    if(reason==='dialog') w.document.body.insertAdjacentHTML('beforeend','<div role="dialog" aria-modal="true">Settings</div>');
    if(reason==='seeking') v.seeking=true;
    if(reason==='PiP') w.document.pictureInPictureElement=v;
    const target=({early:4,gap:61,'other range':90,nan:NaN})[reason] ?? 30;
    assert.equal(await run('seek',target,reason==='missing'?'':state.token),null);
    assert.equal(v.currentTime,22.2);
  });
}

test('watch chapters prefer loaded cues, skip subtitles and sort unique in-range starts',async t=>{
  const {v,run}=await watchPanel(t);
  Object.defineProperty(v,'textTracks',{value:[
    {kind:'subtitles',cues:[{startTime:5,text:'unrelated'}]},
    {kind:'chapters',cues:[{startTime:35.7,text:' Part   two '},{startTime:0,text:'Intro'},
      {startTime:35,text:'Duplicate'},{startTime:-1,text:'Bad'},{startTime:120,text:'End'}]}
  ]});
  assert.deepEqual(JSON.parse(await run('inspect')).chapters,[{second:0,title:'Intro'},{second:35,title:'Part two'}]);
});

test('watch chapters accept matching YouTube marker cards and ignore unsafe or unrelated links',async t=>{
  const {w,run}=await watchPanel(t);
  const card=(href,title)=>'<ytm-macro-markers-list-item-renderer><a href="'+href+'"><h3>'+title+'</h3></a></ytm-macro-markers-list-item-renderer>';
  w.document.body.insertAdjacentHTML('beforeend',card('/watch?v=first&t=40s','Next')+
    card('https://www.youtube.com/watch?v=first&t=0','Open')+
    card('/watch?v=second&t=10','Other')+card('/watch?v=first&v=second&t=15','Ambiguous')+
    card('/watch?v=first&t=15&t=20','Mixed')+card('https://example.org/watch?v=first&t=20','External')+
    '<div hidden>'+card('/watch?v=first&t=11','Hidden')+'</div>'+
    '<a href="/watch?v=first&t=21">Comment</a>');
  assert.deepEqual(JSON.parse(await run('inspect')).chapters,[{second:0,title:'Open'},{second:40,title:'Next'}]);
});

test('bookmark inspection reads the fresh paused timestamp and rejects superseded snapshots',async t=>{
  const {v,run,state}=await watchPanel(t);
  v.currentTime=37.9;
  const next=JSON.parse(await run('inspect',0,state.token));
  assert.equal(next.position,37.9);
  assert.equal(v.paused,true);
  assert.equal(await run('inspect',0,state.token),null);
  v.currentSrc='replacement';
  assert.equal(await run('inspect',0,next.token),null);
});

test('watch chapter extraction caps list and title length without changing tracks',async t=>{
  const {v,run}=await watchPanel(t);
  const track={kind:'chapters',mode:'hidden',cues:Array.from({length:80},(_,startTime)=>({startTime,text:'a'.repeat(200)}))};
  Object.defineProperty(v,'textTracks',{value:[track]});
  const list=JSON.parse(await run('inspect')).chapters;
  assert.equal(list.length,50);
  assert.equal(list[0].title.length,96);
  assert.equal(track.mode,'hidden');
});
