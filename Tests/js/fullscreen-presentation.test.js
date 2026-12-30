const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const { bundledScript } = require('./bundled-script');

function fixture(hostname = 'm.youtube.com', pointer = true) {
  const events = {}, watchers = [], messages = [], styles = new Set();
  const listen = (name, fn) => (events[name] ??= []).push(fn);
  const send = (name, target, props = {}) => (events[name] || []).forEach(fn => fn({target, ...props}));
  const video = { tagName:'VIDEO', isConnected:true, matches:() => true };
  const slider = { closest:() => slider };
  let faux = false, inWindow = null;
  const body = { isConnected:true, getAttribute:() => String(faux), contains:n => n === slider,
    matches:() => false, querySelector:() => video.isConnected ? video : null };
  const document = { body, addEventListener:listen, head:{appendChild:s => styles.add(s)},
    createElement:() => ({remove(){styles.delete(this);}}),
    querySelector:s => s === '.quietfeed-in-window-fullscreen' ? inWindow : body.querySelector(s) };
  const window = { addEventListener:listen, PointerEvent:pointer,
    webkit:{messageHandlers:{qfPresentation:{postMessage:m => messages.push(m)}}} };
  class Observer {
    constructor(fn) { this.fn = fn; watchers.push(this); }
    observe(){this.live = true;}
    disconnect(){this.live = false;}
  }
  const mutate = () => watchers.forEach(w => {if(w.live) w.fn();});
  const run = () => vm.runInNewContext(bundledScript('FullscreenPresentation'),
    {document, window, location:{hostname}, MutationObserver:Observer});
  run();
  return { send, video, slider, body, document, styles, messages, run, mutate,
    read:() => ({...window.__qfReadPresentation()}),
    faux(value){faux=value; mutate();},
    html(value){document.fullscreenElement=value ? body : null; send('fullscreenchange');},
    inWindow(value){inWindow=value ? body : null; send('fullscreenchange');} };
}
test('native and HTML exit in either order and ignore another player', () => {
  for (const first of ['native','html']) {
    const f = fixture();
    f.html(true);
    f.send('webkitbeginfullscreen', f.video);
    f.send('webkitendfullscreen', {});
    assert.equal(f.read().mode,'native');
    if (first === 'native') f.send('webkitendfullscreen', f.video);
    else f.html(false);
    assert.equal(f.read().mode,first === 'native' ? 'html' : 'native');
    f.html(false); f.send('webkitendfullscreen', f.video);
    assert.equal(f.read().mode,'inline');
    assert.equal(f.styles.size,0);
  }
});
test('mobile YouTube seek host, playhead and legacy track get drag protection only in fullscreen', () => {
  const {JSDOM} = require('jsdom');
  const {window:w} = new JSDOM('<div id="player"><video></video><button>Settings</button></div>',
    {url:'https://m.youtube.com/watch?v=abc', runScripts:'outside-only'});
  try {
    w.PointerEvent = w.Event;
    w.eval(bundledScript('FullscreenPresentation'));
    const player = w.document.querySelector('#player');
    player.classList.add('quietfeed-in-window-fullscreen');
    w.document.dispatchEvent(new w.Event('fullscreenchange'));
    const read = w.__qfReadPresentation;
    for (const name of ['ytPlayerProgressBarHost', 'ytProgressBarPlayheadProgressBarPlayheadDot', 'ytm-progress-bar']) {
      const track = w.document.createElement('div');
      track.className = name;
      const child = track.appendChild(w.document.createElement('span'));
      player.appendChild(track);
      assert.ok(w.document.querySelector('style').textContent.includes('.' + name));
      child.dispatchEvent(new w.Event('pointerdown',{bubbles:true}));
      assert.equal(read().seeking, true);
      w.dispatchEvent(new w.Event('orientationchange'));
      assert.equal(read().seeking, false);
    }
    player.querySelector('button').dispatchEvent(new w.Event('pointerdown',{bubbles:true}));
    assert.equal(read().seeking, false);
    player.classList.remove('quietfeed-in-window-fullscreen');
    w.document.dispatchEvent(new w.Event('fullscreenchange'));
    assert.equal(w.document.querySelector('style'), null);
  } finally { w.close(); }
});

test('a seek stays owned through diagonal movement and unrelated finger release', () => {
  const f = fixture();
  f.html(true);
  f.send('pointerdown', f.slider, {pointerId:3});
  const count = f.messages.length;
  for (let i = 0; i < 100; i++) f.send('pointermove',f.body,{pointerId:3,x:i,y:i});
  f.send('pointerup', f.body, {pointerId:4});
  assert.equal(f.messages.length,count);
  assert.deepEqual(f.read(),{mode:'html',seeking:true});
  f.send('pointerup', f.body,{pointerId:3});
  assert.deepEqual(f.read(),{mode:'html',seeking:false});
});
for (const end of ['pointercancel','lostpointercapture','blur','orientationchange','visibilitychange','emptied','pagehide']) {
  test('releases ownership on '+end, () => {
    const f = fixture();
    f.faux(true);
    f.send('pointerdown', f.slider);
    assert.ok(f.read().seeking);
    f.send(end,f.video);
    assert.equal(f.read().seeking,false);
    if(end === 'pagehide') assert.equal(f.styles.size,0);
  });
}
test('touch fallback, removal, remount, restoration and idempotent install', () => {
  const f = fixture('www.youtube.com',false);
  f.run(); f.faux(true);
  assert.equal(f.styles.size,1);
  f.send('touchstart', f.slider,{changedTouches:[{identifier:4}]});
  assert.ok(f.read().seeking);
  f.send('touchcancel', f.body);
  assert.equal(f.read().seeking,false);
  f.video.isConnected=false; f.mutate();
  assert.equal(f.styles.size,0);
  f.video.isConnected=true; f.send('pageshow');
  assert.equal(f.read().mode,'provider');
  f.faux(false);
  assert.equal(f.styles.size,0);
});
test('ordinary inline feeds cannot activate faux fullscreen or seeking', () => {
  const f = fixture('other.example');
  f.faux(true); f.send('pointerdown',f.slider); f.send('seeking',f.video);
  assert.deepEqual(f.read(),{mode:'inline',seeking:false});
});
test('native removal and picture in picture clear the matching owner only', () => {
  const f = fixture();
  f.send('webkitbeginfullscreen', f.video);
  f.send('enterpictureinpicture', {});
  assert.equal(f.read().mode,'native');
  f.send('enterpictureinpicture', f.video);
  assert.equal(f.read().mode,'inline');
  f.send('webkitbeginfullscreen', f.video);
  f.video.isConnected=false; f.mutate();
  assert.equal(f.read().mode,'inline');
});
test('programmatic seek and menu taps do not start a user drag', () => {
  const f = fixture();
  f.html(true);
  f.send('seeking', f.video);
  f.send('pointerdown', {closest:() => null});
  assert.deepEqual(f.read(), {mode:'html',seeking:false});
  f.send('pointerdown',f.slider);
  f.send('enterpictureinpicture',{});
  assert.ok(f.read().seeking);
  f.html(false);
  assert.deepEqual(f.read(), {mode:'inline',seeking:false});
});
test('presentation mode change and restored page report live state', () => {
  const f = fixture();
  f.video.webkitPresentationMode='fullscreen';
  f.send('webkitpresentationmodechanged',f.video);
  assert.equal(f.read().mode,'native');
  f.video.webkitPresentationMode='inline';
  f.send('webkitpresentationmodechanged',f.video);
  f.faux(true); f.send('pagehide');
  assert.equal(f.read().mode,'inline');
  f.send('pageshow');
  assert.equal(f.read().mode,'provider');
});

test('in-window fullscreen (iPhone YouTube) reads as HTML, protects seeks and scopes its stylesheet', () => {
  const f = fixture();
  f.inWindow(true);
  assert.deepEqual(f.read(), {mode:'html', seeking:false});
  const [sheet] = f.styles;
  assert.match(sheet.textContent, /\.quietfeed-in-window-fullscreen :is\(/);
  assert.doesNotMatch(sheet.textContent, /:fullscreen/);
  assert.doesNotMatch(sheet.textContent, /^[^{]*\*\s*\{[^}]*touch-action/);
  f.send('pointerdown', f.slider, {pointerId:3, isPrimary:true});
  assert.equal(f.read().seeking, true);
  f.send('pointerup', f.slider, {pointerId:3});
  assert.equal(f.read().seeking, false);
  f.inWindow(false);
  assert.deepEqual(f.read(), {mode:'inline', seeking:false});
  assert.equal(f.styles.size, 0);
});

test('a cancelled secondary touch never releases the timeline owner', () => {
  const f = fixture('example.org', false);
  f.html(true);
  f.send('touchstart', f.slider, {changedTouches:[{identifier:2}]});
  f.send('touchcancel', f.body, {changedTouches:[{identifier:9}]});
  assert.equal(f.read().seeking, true);
  f.send('touchend', f.body, {changedTouches:[{identifier:2}]});
  assert.equal(f.read().seeking, false);
});

test('provider sliders report seeks while in-window menu ownership stays distinct', () => {
  const {JSDOM} = require('jsdom');
  const {window:w} = new JSDOM('<div class="quietfeed-in-window-fullscreen"><video></video><div class="vjs-progress-holder"></div><button>More</button></div>',
    {url:'https://m.youtube.com/watch?v=abc', runScripts:'outside-only'});
  try {
    w.PointerEvent = w.Event;
    w.eval(bundledScript('FullscreenPresentation'));
    const send = (selector,name) => w.document.querySelector(selector).dispatchEvent(new w.Event(name,{bubbles:true}));
    send('.vjs-progress-holder','pointerdown');
    assert.equal(w.__qfReadPresentation().seeking,true);
    send('button','pointerup');
    send('button','pointerdown');
    assert.equal(w.__qfReadPresentation().control,true);
    assert.equal(w.__qfReadPresentation().seeking,false);
    send('button','pointercancel');
    assert.equal(w.__qfReadPresentation().control,undefined);
  } finally { w.close(); }
});

function exposedVideo(t) {
  const {JSDOM} = require('jsdom');
  const {window:w} = new JSDOM('<main><video></video></main>', {
    url:'https://example.org/watch', runScripts:'outside-only', pretendToBeVisual:true
  });
  t.after(() => w.close());
  const d = w.document, root = d.querySelector('main'), v = d.querySelector('video');
  Object.defineProperty(d, 'fullscreenElement', {value:root, writable:true});
  Object.defineProperties(v, {
    currentSrc:{value:'blob:test',writable:true}, paused:{value:false,writable:true},
    duration:{value:100,writable:true}, seekable:{value:{length:1,start:()=>5,end:()=>90}}
  });
  v.getBoundingClientRect = () => ({left:0,top:0,width:800,height:400});
  v.currentTime = 60;
  w.PointerEvent = w.Event;
  let now = 0, n = 0;
  const timers = new Map();
  w.performance.now = () => now;
  w.setTimeout = (action,ms) => { timers.set(++n,{action,due:now+ms}); return n; };
  w.clearTimeout = key => timers.delete(key);
  function advance(ms) {
    now += ms;
    for (const [key,item] of timers) if (item.due <= now) { timers.delete(key); item.action(); }
  }
  function send(name, x = 650) {
    const event = new w.Event(name, {bubbles:true,cancelable:true});
    Object.assign(event,{pointerType:'touch',pointerId:1,isPrimary:true,clientX:x,clientY:190});
    assert.equal(v.dispatchEvent(event),true);
  }
  function tap(x) { send('pointerdown',x); advance(30); send('pointerup',x); advance(50); }
  w.eval(bundledScript('FullscreenPresentation'));
  return {w,d,root,v,send,tap,advance,enable:()=>w.__qfReadPresentation({hold:true,skip:15})};
}

test('HTML fallback is opt-in, clamps to seekable range and leaves the event stream intact', t => {
  const p = exposedVideo(t);
  p.tap(); p.tap(); p.advance(400);
  assert.equal(p.v.currentTime,60);
  p.enable();
  p.tap(); p.tap(); p.advance(400);
  assert.equal(p.v.currentTime,75);
  p.v.currentTime = 8;
  p.tap(145); p.tap(145); p.advance(400);
  assert.equal(p.v.currentTime,5);
});

for (const reason of ['provider seek','dialog','protected','native controls','swipe','second video',
                       'replaced','exit','live','PiP','in-window','disabled','lost focus']) {
  test('HTML player yields on ' + reason, t => {
    const p = exposedVideo(t);
    p.enable(); p.tap(); p.tap();
    switch (reason) {
      case 'provider seek': p.send('seeking'); break;
      case 'dialog': p.root.insertAdjacentHTML('beforeend','<dialog open></dialog>'); break;
      case 'protected': Object.defineProperty(p.v,'mediaKeys',{value:{}}); break;
      case 'native controls': p.v.controls = true; break;
      case 'swipe': p.send('pointerdown'); p.send('pointermove',450); p.send('pointerup',450); break;
      case 'second video': p.root.append(p.d.createElement('video')); break;
      case 'replaced': p.v.currentSrc = 'blob:new'; break;
      case 'exit': p.d.fullscreenElement = null; p.send('fullscreenchange'); break;
      case 'live': p.v.duration = Infinity; break;
      case 'PiP': p.send('enterpictureinpicture'); break;
      case 'in-window': p.root.classList.add('quietfeed-in-window-fullscreen'); break;
      case 'disabled': p.w.__qfReadPresentation(null); break;
      case 'lost focus': p.w.dispatchEvent(new p.w.Event('blur')); break;
    }
    p.advance(400);
    assert.equal(p.v.currentTime,60);
  });
}

test('HTML hold restores rate on cancel, keeps a later provider choice and ignores dragging', t => {
  const p = exposedVideo(t);
  p.enable();
  p.v.playbackRate = 1.25;
  p.send('pointerdown'); p.advance(560);
  assert.equal(p.v.playbackRate,2);
  p.send('pointercancel');
  assert.equal(p.v.playbackRate,1.25);
  p.send('pointerdown'); p.advance(560);
  p.v.playbackRate = 1.5; p.send('pointerup');
  assert.equal(p.v.playbackRate,1.5);
  p.send('pointerdown'); p.send('pointermove',300); p.advance(560);
  assert.equal(p.v.playbackRate,1.5);
});

test('HTML hold releases on early capture loss but ignores another finger', t => {
  const p = exposedVideo(t);
  p.enable(); p.send('pointerdown'); p.advance(560);
  p.v.dispatchEvent(Object.assign(new p.w.Event('lostpointercapture',{bubbles:true}),{pointerId:2}));
  assert.equal(p.v.playbackRate,2);
  p.send('lostpointercapture');
  assert.equal(p.v.playbackRate,1);
});

test('HTML hold never restores an old rate after the provider takes over', t => {
  const p = exposedVideo(t);
  p.enable(); p.send('pointerdown'); p.advance(560); p.send('ratechange');
  assert.equal(p.v.playbackRate,2);
  p.v.playbackRate = 1.25; p.send('ratechange');
  p.v.playbackRate = 2; p.send('ratechange'); p.send('pointerup');
  assert.equal(p.v.playbackRate,2);
});

test('HTML fallback cancels a delayed seek on a transient media error', t => {
  const p = exposedVideo(t);
  p.enable(); p.tap(); p.tap(); p.send('error'); p.advance(400);
  assert.equal(p.v.currentTime,60);
});
