// QF-247: the page-side resume attempt used after an audio interruption ends.
// Extracted from WebModel.swift exactly as shipped (`interruptionResumeScript`).
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {JSDOM} = require('jsdom');

const swift = fs.readFileSync(path.resolve(__dirname, '../../QuietFeed/Web/WebModel.swift'), 'utf8');
const start = swift.indexOf('static let interruptionResumeScript');
assert.ok(start !== -1, 'interruptionResumeScript not found');
const script = swift.slice(start).split('"""')[1];

function page(html) {
  const {window} = new JSDOM(html, {runScripts: 'outside-only', url: 'https://music.youtube.com/watch?v=abc'});
  return window;
}
// jsdom has no media pipeline: give each element real-looking state and a play() outcome.
function media(el, {paused = true, src = 'blob:https://music.youtube.com/1', ended = false, muted = false,
                    playOutcome = 'resolve'} = {}) {
  const state = {paused, plays: 0};
  Object.defineProperty(el, 'paused', {get: () => state.paused});
  Object.defineProperty(el, 'currentSrc', {get: () => src});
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
const run = w => w.eval('(async function(){' + script + '})')();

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
