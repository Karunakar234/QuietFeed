// QF-247: the page-side resume attempt used after an audio interruption ends.
// Runs the bundled script used by WebModel.interruptionResumeScript.
const test = require('node:test');
const assert = require('node:assert/strict');
const {bundledScript} = require('./bundled-script');
const {JSDOM} = require('jsdom');

const script = bundledScript('InterruptionResume');

function page(html) {
  const {window} = new JSDOM(html, {runScripts: 'outside-only', url: 'https://music.youtube.com/watch?v=abc'});
  return window;
}
// jsdom has no media pipeline: give each element real-looking state and a play() outcome.
function media(el, {paused = true, src = 'blob:https://music.youtube.com/1', ended = false, muted = false,
                    playOutcome = 'resolve'} = {}) {
  const state = {paused, plays: 0};
  Object.defineProperty(el, 'paused', {get: () => state.paused});
  Object.defineProperty(el, 'currentSrc', {configurable: true, get: () => src});
  Object.defineProperty(el, 'ended', {get: () => ended});
  Object.defineProperty(el, 'muted', {get: () => muted});
  Object.defineProperty(el, 'error', {get: () => null});
  el.play = async () => {
    state.plays++;
    if (playOutcome === 'reject') throw new Error('NotAllowedError');
    if (playOutcome === 'resolve') state.paused = false;
  };
  return state;
}
const run = (w, attempt = 0, recoveryID = 'first') =>
  w.eval('(async function(recoveryID, attempt, hasRetry){' + script + '})')(recoveryID, attempt, attempt < 2);

for (const [scenario, expected] of [
  ['paused', 'timedOut'], ['buffering', 'pending'], ['changed source', 'superseded'],
  ['navigation', 'superseded'], ['competing player', 'superseded']
]) {
  test(`unsettled play stops waiting without a retry when ${scenario}`, async () => {
    const w = page('<audio></audio>');
    try {
      const el = w.document.querySelector('audio');
      const state = media(el);
      let expire, rejectLate, cleared;
      w.setTimeout = (callback, delay) => {
        assert.equal(delay, 4000);
        expire = callback;
        return 42;
      };
      w.clearTimeout = id => { cleared = id; };
      el.play = () => new Promise((_, reject) => { state.plays++; rejectLate = reject; });
      const result = run(w);
      if (scenario === 'buffering') state.paused = false;
      if (scenario === 'changed source') Object.defineProperty(el, 'currentSrc', {value: 'blob:new'});
      if (scenario === 'navigation') w.history.pushState({}, '', '/watch?v=new');
      if (scenario === 'competing player') media(w.document.body.appendChild(w.document.createElement('video')));
      expire();
      assert.equal(await result, expected);
      assert.equal(cleared, 42);
      rejectLate(new Error('late refusal'));
      await Promise.resolve();
      assert.equal(await run(w, 1), 'superseded');
      assert.equal(state.plays, 1);
    } finally { w.close(); }
  });
}

test('prompt play success and rejection both cancel the deadline', async () => {
  for (const playOutcome of ['resolve', 'reject']) {
    const w = page('<video></video>');
    try {
      media(w.document.querySelector('video'), {playOutcome});
      let cleared;
      w.setTimeout = () => 12;
      w.clearTimeout = id => { cleared = id; };
      assert.equal(await run(w), playOutcome === 'resolve' ? 'playing' : 'rejected');
      assert.equal(cleared, 12);
    } finally { w.close(); }
  }
});

test('the last rejection leaves no retry for a fourth play request', async () => {
  const w = page('<audio></audio>');
  try {
    const state = media(w.document.querySelector('audio'), {playOutcome: 'reject'});
    for (let i = 0; i < 3; i++) assert.equal(await run(w, i), 'rejected');
    assert.equal(await run(w, 3), 'superseded');
    assert.equal(state.plays, 3);
  } finally { w.close(); }
});

for (const change of ['element', 'source', 'navigation', 'competing player', 'missing player', 'new recovery']) {
  test(`never retries a rejected play after a change in ${change}`, async () => {
    const w = page('<video></video>');
    try {
      const el = w.document.querySelector('video');
      const original = media(el, {playOutcome: 'reject'});
      assert.equal(await run(w), 'rejected');
      let replacement;
      if (change === 'element' || change === 'competing player') {
        const other = w.document.createElement('video');
        replacement = media(other);
        w.document.body.append(other);
      }
      if (change === 'element' || change === 'missing player') el.remove();
      if (change === 'source') Object.defineProperty(el, 'currentSrc', {value: 'blob:other'});
      if (change === 'navigation') w.history.pushState({}, '', '/watch?v=new');
      if (change === 'new recovery') assert.equal(await run(w, 0, 'second'), 'rejected');
      assert.equal(await run(w, 1), 'superseded');
      assert.equal(original.plays, change === 'new recovery' ? 2 : 1);
      if (replacement) assert.equal(replacement.plays, 0);
    } finally { w.close(); }
  });
}

test('only consecutive retries can resume the original player', async () => {
  const w = page('<audio></audio>');
  try {
    const el = w.document.querySelector('audio');
    const state = media(el, {playOutcome: 'reject'});
    assert.equal(await run(w), 'rejected');
    assert.equal(await run(w, 2), 'superseded');
    assert.equal(await run(w, 1), 'rejected');
    el.play = async () => { state.paused = false; };
    assert.equal(await run(w, 2), 'playing');
    assert.equal(await run(w, 2), 'superseded');
    assert.equal(state.plays, 2);
  } finally { w.close(); }
});

for (const change of ['detach', 'replace source', 'navigate', 'add competing player', 'hide']) {
 for (const rejected of [false, true]) {
  test(`cancels stale resume after ${change} when pending play ${rejected ? 'rejects' : 'resolves'}`, async () => {
    const w = page('<video></video>');
    try {
      const el = w.document.querySelector('video');
      let source = 'blob:https://music.youtube.com/original';
      let paused = true;
      let complete;
      Object.defineProperty(el, 'paused', {get: () => paused});
      Object.defineProperty(el, 'currentSrc', {get: () => source});
      el.play = () => new Promise((resolve, reject) => {
        complete = () => {
          if (rejected) reject(new Error('NotAllowedError'));
          else { paused = false; resolve(); }
        };
      });
      const result = run(w);
      assert.equal(typeof complete, 'function');
      if (change === 'detach') el.remove();
      if (change === 'replace source') source = 'blob:https://music.youtube.com/replacement';
      if (change === 'navigate') w.history.pushState({}, '', '/watch?v=different');
      if (change === 'add competing player') {
        const competing = w.document.createElement('audio');
        w.document.body.append(competing);
        media(competing);
      }
      if (change === 'hide') el.hidden = true;
      complete();
      assert.equal(await result, 'superseded');
    } finally { w.close(); }
  });
 }
}

test('resumes the one interrupted player from its own position and verifies it is playing', async () => {
  const w = page('<video></video>');
  const state = media(w.document.querySelector('video'));
  assert.equal(await run(w), 'playing');
  assert.equal(state.plays, 1);
});

test('a player that is already playing is not played again', async () => {
  const w = page('<audio></audio>');
  const state = media(w.document.querySelector('audio'), {paused: false});
  assert.equal(await run(w), 'playing');
  assert.equal(state.plays, 0);
});

test('a rejected play() is reported for a bounded retry, not as success', async () => {
  const w = page('<video></video>');
  media(w.document.querySelector('video'), {playOutcome: 'reject'});
  assert.equal(await run(w), 'rejected');
  const w2 = page('<video></video>');
  media(w2.document.querySelector('video'), {playOutcome: 'stay-paused'});
  assert.equal(await run(w2), 'rejected');
});

test('never guesses between players or resumes ended, muted or preview media', async () => {
  const two = page('<video id="a"></video><video id="b"></video>');
  two.document.querySelectorAll('video').forEach(v => media(v));
  assert.equal(await run(two), 'unavailable');

  const ended = page('<video></video>');
  const endedState = media(ended.document.querySelector('video'), {ended: true});
  assert.equal(await run(ended), 'unavailable');
  assert.equal(endedState.plays, 0);

  // A muted Reel or autoplay preview never counts as the interrupted music.
  const muted = page('<video></video>');
  media(muted.document.querySelector('video'), {muted: true});
  assert.equal(await run(muted), 'unavailable');

  const preview = page('<div data-preview="true"><video id="p"></video></div><audio id="m"></audio>');
  const previewState = media(preview.document.getElementById('p'));
  const musicState = media(preview.document.getElementById('m'));
  assert.equal(await run(preview), 'playing');
  assert.equal(previewState.plays, 0);
  assert.equal(musicState.plays, 1);

  const noSource = page('<video></video>');
  media(noSource.document.querySelector('video'), {src: ''});
  assert.equal(await run(noSource), 'unavailable');
});
