// V6.14 bounded model check of the Prime command protocol. Local and offline only.
//
// Every sequence of up to `depth` events over a small alphabet is driven through the shipped
// FilterEngine.js (jsdom, virtual clock) and compared, after every step, with a reference model of the
// intended semantics. Observables: engine pauses, engine plays, the active Strict stop token, the native
// cover state and audio left muted outside an ad. A mismatch is a counterexample.
//
// Bounds and assumptions (this is bounded testing, not a proof):
// - One player element, one title change per step, provider events settle within one 1.1 s check window.
// - The alphabets below; sequences up to the given depth; no concurrent frames.
// - Timing faults (STALE_AD_MS, stall timers) are not explored here; see prime-video-ads.test.js.
//
// CLI: node Tests/js/twin/prime-model.js [mode=strict|conceal] [depth=4]
'use strict';
const { JSDOM } = require('jsdom');
const fs = require('fs');
const path = require('path');
const { virtualWindow, ENGINE } = require('./prime-twin');

const RULES = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', '..', 'QuietFeed', 'Filtering', 'rules.json'), 'utf8'))
  .rules.filter(r => r.platform_id === 'amazon_prime' && r.default_on);

const ALPHABET = {
  strict: ['ad', 'end', 'gap', 'resume', 'resume-stale', 'resume-twice', 'user-play', 'user-pause', 'title'],
  conceal: ['ad', 'end', 'gap', 'reveal', 'reveal-stale', 'reveal-twice', 'user-unmute', 'title']
};

// Reference semantics. One object per break; a title change or the end of the ad closes it.
function reference(mode) {
  const s = { ad: false, paused: false, pauses: 0, plays: 0, token: null, tokens: 0, covers: [], cover: null,
    released: false, stoppedOnce: false, takenOver: false };
  const newBreak = () => { s.token = null; s.cover = null; s.released = false; s.stoppedOnce = false; s.takenOver = false; };
  const settle = () => {
    // What a check does with the current state.
    if (!s.ad) return;
    if (mode === 'strict' && !s.stoppedOnce && !s.paused) {
      s.paused = true; s.pauses++; s.stoppedOnce = true; s.token = ++s.tokens;
    }
    if (mode === 'conceal' && !s.released && s.cover === null) { s.cover = s.covers.length + 1; s.covers.push(s.cover); }
  };
  return {
    state: s,
    apply(event) {
      switch (event) {
        case 'ad': if (!s.ad) { s.ad = true; newBreak(); } break;
        case 'end': if (s.ad) { s.ad = false; newBreak(); } break;
        // A gap withdraws Watch ad (the player may never return) but neither ends the break, cancels
        // Show player, nor allows a second Strict pause in the same break.
        case 'gap': s.token = null; break;
        case 'title': newBreak(); break;
        case 'resume': case 'resume-twice':
          if (s.ad && s.token !== null && s.paused && !s.takenOver) { s.paused = false; s.plays++; s.token = null; s.takenOver = true; }
          break;
        case 'resume-stale': break;
        case 'user-play': if (s.paused) { s.paused = false; if (s.token !== null) { s.token = null; s.takenOver = true; } } break;
        case 'user-pause': s.paused = true; break;
        case 'reveal': case 'reveal-twice': if (s.ad && s.cover !== null) { s.cover = null; s.released = true; } break;
        case 'reveal-stale': case 'user-unmute': break;
      }
      settle();
    }
  };
}

async function run(mode, sequence) {
  const dom = new JSDOM('<!doctype html><html><body><div id="host"></div></body></html>', {
    url: 'https://www.primevideo.com/detail/0MODEL/', runScripts: 'outside-only', pretendToBeVisual: true
  });
  const w = dom.window;
  const clock = virtualWindow(w);
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: m => messages.push(m) } } };
  w.__stillfeedNavigate = () => {};
  w.Element.prototype.getClientRects = function () { return [{ width: 1, height: 1 }]; };
  const root = w.document.getElementById('host').attachShadow({ mode: 'open' });
  root.innerHTML = '<div class="atvwebplayersdk-player-container"><video id="media"></video></div>';
  const container = root.querySelector('.atvwebplayersdk-player-container');
  const media = root.getElementById('media');
  const sim = { paused: false, muted: false, time: 0, frames: 0 };
  let pauses = 0, plays = 0, driving = false;
  Object.defineProperties(media, {
    paused: { get: () => sim.paused }, ended: { get: () => false }, readyState: { get: () => 4 },
    currentSrc: { get: () => 'blob:model' }, currentTime: { get: () => sim.time },
    muted: { get: () => sim.muted, set(v) { sim.muted = !!v; } }
  });
  media.pause = () => { if (!driving) pauses++; sim.paused = true; };
  media.play = () => { if (!driving) plays++; sim.paused = false; return Promise.resolve(); };
  w.eval(ENGINE);
  const api = w.__stillfeed;
  api.setPrimeAdMode(mode);
  api.boot(RULES);
  const ref = reference(mode);
  const fire = type => media.dispatchEvent(new w.Event(type));
  const stops = () => messages.filter(m => m.type === 'primeAdStop');
  const activeStop = () => { const last = stops().at(-1); return last && last.active ? last.stopID : null; };
  const activeCovers = () => messages.filter(m => m.type === 'primeAdCover' && m.active).map(m => m.coverID);
  const coverActive = () => { const last = messages.filter(m => m.type === 'primeAdCover').at(-1); return !!(last && last.active); };
  let label = null, titles = 0;
  const step = async () => { sim.time += 1; sim.frames += 30; fire('timeupdate'); await clock.advance(1100); };
  await step();
  for (let i = 0; i < sequence.length; i++) {
    const event = sequence[i];
    driving = true;
    try {
      if (event === 'ad' && !label) { label = w.document.createElement('span'); label.textContent = 'Ad 1 of 1 0:30'; container.append(label); }
      if (event === 'end' && label) { label.remove(); label = null; }
      if (event === 'user-play' && sim.paused) { sim.paused = false; fire('play'); }
      if (event === 'user-pause') { sim.paused = true; fire('pause'); }
      if (event === 'user-unmute' && sim.muted) { sim.muted = false; fire('volumechange'); }
      if (event === 'title') w.history.pushState({}, '', '/detail/0MODEL' + (++titles) + '/');
    } finally { driving = false; }
    if (event === 'gap') { media.remove(); await step(); container.prepend(media); }
    if (event === 'resume' || event === 'resume-twice') {
      const id = activeStop();
      api.primeResume(id);
      if (event === 'resume-twice') api.primeResume(id);
    }
    if (event === 'resume-stale') {
      // A token from an earlier break only (never the current one).
      const current = activeStop();
      const old = stops().find(m => m.active && m.stopID !== current);
      if (old) api.primeResume(old.stopID);
    }
    if (event === 'reveal' || event === 'reveal-twice') {
      const id = coverActive() ? activeCovers().at(-1) : undefined;
      api.primeRevealPlayer(id);
      if (event === 'reveal-twice') api.primeRevealPlayer(id);
    }
    if (event === 'reveal-stale') {
      const current = coverActive() ? activeCovers().at(-1) : null;
      const old = activeCovers().find(id => id !== current);
      if (old) api.primeRevealPlayer(old);
    }
    // Show player only applies while a cover is up; the reference ignores it otherwise.
    ref.apply(event);
    await step();
    const s = ref.state;
    const mismatch = [];
    if (pauses !== s.pauses) mismatch.push('pauses ' + pauses + '≠' + s.pauses);
    if (plays !== s.plays) mismatch.push('plays ' + plays + '≠' + s.plays);
    if (mode === 'strict' && (activeStop() !== null) !== (s.token !== null)) mismatch.push('stop ' + (activeStop() !== null) + '≠' + (s.token !== null));
    if (mode === 'conceal' && coverActive() !== (s.cover !== null)) mismatch.push('cover ' + coverActive() + '≠' + (s.cover !== null));
    if (mode === 'conceal' && !s.ad && sim.muted) mismatch.push('muted outside an ad');
    if (mismatch.length) { w.close(); return { sequence: sequence.slice(0, i + 1), mismatch }; }
  }
  w.close();
  return null;
}

function* sequences(alphabet, depth) {
  const index = new Array(depth).fill(0);
  for (;;) {
    yield index.map(i => alphabet[i]);
    let k = depth - 1;
    while (k >= 0 && ++index[k] === alphabet.length) { index[k] = 0; k--; }
    if (k < 0) return;
  }
}

// Exhaustive at exactly `depth` (shorter prefixes are checked step by step along the way).
async function check(mode, depth, { limit = Infinity } = {}) {
  const counterexamples = [];
  let explored = 0;
  const seen = new Set();
  for (const sequence of sequences(ALPHABET[mode], depth)) {
    explored++;
    const found = await run(mode, sequence);
    if (found) {
      const key = found.sequence.join(' ');
      if (!seen.has(key)) { seen.add(key); counterexamples.push(found); }
      if (counterexamples.length >= limit) break;
    }
  }
  return { mode, depth, explored, alphabet: ALPHABET[mode], counterexamples };
}

module.exports = { ALPHABET, reference, run, check, sequences };

if (require.main === module) {
  const mode = process.argv[2] || 'strict';
  const depth = Number(process.argv[3] || 4);
  const started = Date.now();
  check(mode, depth).then(result => {
    console.log(`mode=${mode} depth=${depth} explored=${result.explored} counterexamples=${result.counterexamples.length} ms=${Date.now() - started}`);
    for (const c of result.counterexamples.slice(0, 20)) console.log('  ' + c.sequence.join(' → ') + '  :: ' + c.mismatch.join(', '));
  });
}
