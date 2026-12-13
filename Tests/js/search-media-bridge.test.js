// Exercise the actual scripts passed to WebKit, without network access.
const test = require('node:test');
const assert = require('node:assert/strict');
const {JSDOM} = require('jsdom');
const source = require('node:fs').readFileSync(require('node:path').resolve(__dirname, '../../QuietFeed/Web/WebModel.swift'), 'utf8');
function extract(anchor) {
  const start = source.indexOf(anchor);
  assert.ok(start !== -1, anchor);
  return source.slice(start).split('"""')[1];
}
const search = extract('static let websiteSearchScript');
const mini = extract('func setMiniPlayerMode').replaceAll('\\(enabled ? "true" : "false")', 'true');
const remember = extract('func notePlaybackBeforeBackground').replaceAll('\\(backgroundGeneration)', '7');
const resume = extract('func continuePlaybackInBackground').replaceAll('\\(generation)', '7');
function page(html, url = 'https://example.org/') {
  const {window} = new JSDOM(html, {runScripts:'outside-only',url});
  window.HTMLElement.prototype.getBoundingClientRect = () => ({width:200,height:100,left:0,right:200,top:0,bottom:100});
  window.document.querySelectorAll('input,button,video').forEach(el => { el.style.opacity = '1'; });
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

test('Picture in Picture selects active video and respects provider denial',async()=>{
  const script=extract('func startPictureInPicture');
  const w=page('<video></video><video></video>');
  const [preview,player]=Array.from(w.document.querySelectorAll('video'),v=>media(v));
  preview.muted=true;
  let calls=0;
  preview.requestPictureInPicture=async()=>assert.fail('preview selected');
  player.requestPictureInPicture=async()=>{calls++};
  const start=()=>w.eval('(async function(){'+script+'})()');
  assert.equal(await start(),true);
  assert.equal(calls,1);
  player.setAttribute('disablepictureinpicture','');
  assert.equal(await start(),false);
  assert.equal(calls,1);
  player.removeAttribute('disablepictureinpicture');
  player.requestPictureInPicture=async()=>{throw Error('provider declined')};
  assert.equal(await start(),false);
});
