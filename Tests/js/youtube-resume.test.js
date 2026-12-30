const test = require('node:test');
const assert = require('node:assert/strict');
const {JSDOM} = require('jsdom');
const {bundledScript} = require('./bundled-script');
const source = bundledScript('YouTubeResume');
const watch = 'https://m.youtube.com/watch?v=sample';

function fixture(t) {
  const {window:w} = new JSDOM('<video id="preview"></video><div id="movie_player"><video></video></div>',
    {url:watch, runScripts:'outside-only', pretendToBeVisual:true});
  t.after(() => w.close());
  const v = w.document.querySelector('#movie_player video');
  const commands = [];
  w.HTMLElement.prototype.getClientRects = () => [{}];
  for (const [key,value] of Object.entries({currentSrc:'blob:source',duration:200,readyState:2,paused:true}))
    Object.defineProperty(v,key,{value,writable:true});
  v.currentTime = 12;
  v.play = async () => commands.push('play');
  v.pause = () => commands.push('pause');
  const run = w.eval('(function(expectedPage,position,shouldPlay){' + source + '})');
  return {w,v,commands,restore:(seconds=47,play=true) => run(watch,seconds,play)};
}

test('restores the requested fractional position on the watch video, leaving the first preview alone', t => {
  const {w,v,commands,restore} = fixture(t);
  assert.equal(restore(84.25),'applied');
  assert.equal(v.currentTime,84.25);
  assert.equal(w.document.querySelector('#preview').currentTime,0);
  assert.deepEqual(commands,['play']);
});

test('restart at zero preserves a paused request', t => {
  const {v,commands,restore} = fixture(t);
  v.paused = false;
  assert.equal(restore(0,false),'applied');
  assert.equal(v.currentTime,0);
  assert.deepEqual(commands,['pause']);
});

test('waits for metadata and the end of an ad before setting a position', t => {
  const {v,commands,restore} = fixture(t);
  v.readyState = 0;
  assert.equal(restore(),'waiting');
  v.readyState = 2;
  v.parentElement.className = 'ad-showing';
  assert.equal(restore(),'waiting');
  assert.equal(v.currentTime,12);
  assert.deepEqual(commands,[]);
  v.parentElement.className = '';
  assert.equal(restore(),'applied');
  assert.equal(v.currentTime,47);
});

for (const reason of ['navigation','user takeover','competing video','live','preview','invalid time','past end','hidden','PiP']) {
  test('does not change playback on ' + reason,t => {
    const {w,v,commands,restore} = fixture(t);
    if (reason === 'navigation') w.history.pushState({},'', '/watch?v=other');
    if (reason === 'user takeover') Object.defineProperty(w.navigator, 'userActivation', {value:{hasBeenActive:true}});
    if (reason === 'competing video') v.parentElement.append(w.document.createElement('video'));
    if (reason === 'live') v.duration = Infinity;
    if (reason === 'preview') v.dataset.preview = 'true';
    if (reason === 'hidden') v.hidden = true;
    if (reason === 'PiP') w.document.pictureInPictureElement = v;
    assert.notEqual(restore(reason === 'invalid time' ? NaN : reason === 'past end' ? 215 : 47),'applied');
    assert.equal(v.currentTime,12);
    assert.deepEqual(commands,[]);
  });
}
