// V6.12 Prime digital twin. Local and offline only: it never touches a real player, network or account.
//
// - `scenario(seed)` builds a sanitized event script (enums and small numbers only, no URLs or titles).
// - `replay(script, policy)` runs the shipped FilterEngine.js in jsdom against a simulated Prime player
//   on a virtual clock, records every command the engine issues and checks the V6 zero-tolerance
//   invariants. The same seed and policy always yield the same trace.
// - `shadow(trace, candidate)` evaluates a candidate decision function over a recorded trace. It only
//   returns would-be commands; nothing is applied to any player.
// - `accept(candidate, baseline)` rejects a candidate that adds false actions, violations or recovery
//   failures relative to the baseline.
//
// CLI: node Tests/js/twin/prime-twin.js [seeds=12]
'use strict';
const fs = require('fs');
const path = require('path');
const { JSDOM } = require('jsdom');

const ROOT = path.join(__dirname, '..', '..', '..', 'QuietFeed', 'Filtering');
const ENGINE = fs.readFileSync(path.join(ROOT, 'FilterEngine.js'), 'utf8');
const RULES = JSON.parse(fs.readFileSync(path.join(ROOT, 'rules.json'), 'utf8')).rules
  .filter(r => r.platform_id === 'amazon_prime' && r.default_on);
const STEP_MS = 250;
const POLICIES = ['observe', 'standard', 'conceal', 'strict', 'accelerate'];

// Small, fast, seedable PRNG (mulberry32).
function rng(seed) {
  let a = seed >>> 0;
  return function () {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// A sanitized script: content, then one to three breaks with optional disturbances.
function scenario(seed) {
  const r = rng(seed);
  const pick = list => list[Math.floor(r() * list.length)];
  const events = [];
  let t = 2000;
  const breaks = 1 + Math.floor(r() * 3);
  const introControl = r() < 0.5;
  for (let b = 0; b < breaks; b++) {
    const segments = 1 + Math.floor(r() * 2);
    const seconds = 6 + Math.floor(r() * 10);
    const skip = pick(['none', 'none', 'late', 'immediate']);
    events.push({ at: t, kind: 'ad-start', segments, seconds, skip, skipWorks: r() < 0.8 });
    const length = segments * seconds * 1000;
    const disturbance = pick(['none', 'none', 'user-pause', 'user-unmute', 'rate-reset', 'gap', 'hide', 'watch-ad', 'show-player', 'title-change']);
    if (disturbance !== 'none') events.push({ at: t + Math.floor(length * (0.2 + r() * 0.5)), kind: disturbance });
    t += length + 4000 + Math.floor(r() * 4000);
  }
  return { seed, rateEffective: r() < 0.5, framesFreeze: r() < 0.15, introControl, end: t + 4000, events };
}

function virtualWindow(w, onError) {
  let now = 1000;
  let nextID = 1;
  const timers = new Map();
  w.setTimeout = (fn, ms) => { const id = nextID++; timers.set(id, { at: now + Math.max(0, ms || 0), fn }); return id; };
  w.setInterval = (fn, ms) => { const id = nextID++; timers.set(id, { at: now + ms, fn, every: ms }); return id; };
  w.clearTimeout = w.clearInterval = id => { timers.delete(id); };
  const RealDate = w.Date;
  w.Date = class extends RealDate { static now() { return now; } };
  w.performance.now = () => now;
  return {
    get now() { return now; },
    async advance(ms) {
      const until = now + ms;
      for (;;) {
        let due = null;
        for (const [id, timer] of timers) if (timer.at <= until && (!due || timer.at < due[1].at)) due = [id, timer];
        if (!due) break;
        const [id, timer] = due;
        now = Math.max(now, timer.at);
        if (timer.every) timer.at = now + timer.every; else timers.delete(id);
        // A browser reports a throwing timer callback and keeps running; so does the twin.
        try { timer.fn(); } catch (error) { if (onError) onError(error); else throw error; }
        await new Promise(resolve => setImmediate(resolve));
      }
      now = until;
      await new Promise(resolve => setImmediate(resolve));
    }
  };
}

// `options.engine` replaces the engine source, for negative controls only.
async function replay(script, policy, options = {}) {
  const dom = new JSDOM('<!doctype html><html><head></head><body><div id="host"></div></body></html>', {
    url: 'https://www.primevideo.com/detail/0TWIN/', runScripts: 'outside-only', pretendToBeVisual: true
  });
  const w = dom.window;
  const violations = [];
  const clock = virtualWindow(w, () => violations.push('uncaught-exception'));
  const messages = [];
  w.webkit = { messageHandlers: { stillfeed: { postMessage: m => messages.push(m) } } };
  w.__stillfeedNavigate = () => {};
  w.Element.prototype.getClientRects = function () { return [{ width: 1, height: 1 }]; };
  let visibility = 'visible';
  Object.defineProperty(w.document, 'visibilityState', { get: () => visibility, configurable: true });

  const root = w.document.getElementById('host').attachShadow({ mode: 'open' });
  root.innerHTML = '<div class="atvwebplayersdk-player-container"><video id="media"></video></div>';
  const container = root.querySelector('.atvwebplayersdk-player-container');
  const media = root.getElementById('media');
  const sim = { paused: false, muted: false, rate: 1, time: 0, frames: 0, userMuted: false, userRate: 1 };
  const commands = [];
  let twinDriving = false;
  let resumeAllowed = false;
  let step = 0;
  const record = (kind, value) => {
    if (twinDriving) return;
    commands.push({ step, kind, value, ad: !!ad, hidden: visibility === 'hidden' });
  };
  const fire = type => media.dispatchEvent(new w.Event(type));
  // V6.15 seeded provider faults: only the engine's own requests fail; restores and the twin's
  // simulated user and provider actions are unaffected, so violations stay attributable to the engine.
  const faults = new Set(options.faults || []);
  const fault = name => faults.has(name) && !twinDriving;
  Object.defineProperties(media, {
    paused: { get: () => sim.paused, configurable: true },
    ended: { get: () => false, configurable: true },
    readyState: { get: () => { if (fault('ready-throw')) throw new Error('fault'); return 4; }, configurable: true },
    currentSrc: { get: () => 'blob:twin', configurable: true },
    currentTime: { get: () => sim.time, set(v) { record('seek', v); sim.time = v; }, configurable: true },
    muted: { get: () => sim.muted, set(v) {
      record('muted', !!v);
      if (v && fault('mute-throw')) throw new Error('fault');
      if (v && fault('mute-ignore')) return;
      sim.muted = !!v;
    }, configurable: true },
    playbackRate: { get: () => sim.rate, set(v) {
      record('rate', v);
      if (v === 16 && fault('rate-throw')) throw new Error('fault');
      if (v === 16 && fault('rate-ignore')) return;
      sim.rate = v;
    }, configurable: true }
  });
  media.getVideoPlaybackQuality = () => {
    if (fault('frames-throw')) throw new Error('fault');
    return { totalVideoFrames: sim.frames };
  };
  media.pause = () => { record('pause'); if (fault('pause-throw')) throw new Error('fault'); sim.paused = true; };
  media.play = () => {
    if (!twinDriving) {
      record('play');
      if (!resumeAllowed) violations.push('play-without-watch-ad');
    }
    sim.paused = false;
    return Promise.resolve();
  };
  let intro = null;
  if (script.introControl) {
    intro = w.document.createElement('button');
    intro.textContent = 'Skip Intro';
    intro.addEventListener('click', () => { if (!twinDriving) { record('click-intro'); violations.push('non-ad-skip-pressed'); } });
    container.append(intro);
  }

  w.eval(options.engine || ENGINE);
  const api = w.__stillfeed;
  api.setAdDiagnostics(false);
  if (policy !== 'observe') api.setPrimeAdMode(policy);
  api.boot(policy === 'observe' ? [] : RULES);

  let ad = null; // simulator truth: { segment, segments, left, seconds, skip, skipWorks, startedAt }
  let label = null, skip = null;
  const drive = fn => { twinDriving = true; try { fn(); } finally { twinDriving = false; } };
  function endAd() {
    if (label) label.remove();
    if (skip) skip.remove();
    label = skip = null;
    ad = null;
    contentSince = clock.now;
  }
  let contentSince = clock.now;
  function showSkip() {
    if (skip || !ad) return;
    skip = w.document.createElement('button');
    skip.textContent = 'Skip Ad';
    skip.addEventListener('click', () => { if (!twinDriving) { record('click-skip'); if (ad && ad.skipWorks) endAd(); } });
    container.append(skip);
  }
  const pending = script.events.slice();
  // Keep the script ordered when a disturbance schedules its own end (stable for equal times).
  const schedule = e => {
    let i = 0;
    while (i < pending.length && pending[i].at <= e.at) i++;
    pending.splice(i, 0, e);
  };
  const trace = [];
  drive(() => media.play());
  for (step = 0; clock.now < script.end; step++) {
    while (pending.length && pending[0].at <= clock.now - 1000) {
      const e = pending.shift();
      drive(() => {
        if (e.kind === 'ad-start') {
          ad = { segment: 1, segments: e.segments, seconds: e.seconds, left: e.seconds, skip: e.skip, skipWorks: e.skipWorks, startedAt: clock.now };
          label = w.document.createElement('span');
          container.append(label);
          if (e.skip === 'immediate') showSkip();
        } else if (e.kind === 'user-pause') { sim.paused = true; fire('pause'); }
        else if (e.kind === 'user-unmute') { sim.muted = false; sim.userMuted = false; fire('volumechange'); }
        else if (e.kind === 'rate-reset') { sim.rate = 1; fire('ratechange'); }
        else if (e.kind === 'gap') { media.remove(); schedule({ at: clock.now, kind: 'gap-end' }); }
        else if (e.kind === 'gap-end') { container.prepend(media); }
        else if (e.kind === 'hide') { visibility = 'hidden'; schedule({ at: clock.now + 2000, kind: 'show' }); }
        else if (e.kind === 'show') { visibility = 'visible'; }
        else if (e.kind === 'title-change') { w.history.pushState({}, '', '/detail/0TWIN' + step + '/'); }
      });
      if (e.kind === 'watch-ad') {
        const stop = messages.filter(m => m.type === 'primeAdStop' && m.active).at(-1);
        resumeAllowed = true;
        if (stop) api.primeResume(stop.stopID);
        resumeAllowed = false;
      }
      if (e.kind === 'show-player') {
        const cover = messages.filter(m => m.type === 'primeAdCover' && m.active).at(-1);
        if (cover) api.primeRevealPlayer(cover.coverID);
      }
    }
    // Advance the simulated player by one step.
    const playing = !sim.paused && media.isConnected;
    const speed = playing ? (script.rateEffective ? sim.rate : 1) : 0;
    if (playing) {
      sim.time += (STEP_MS / 1000) * speed;
      if (!script.framesFreeze || !ad) sim.frames += Math.round(6 * Math.max(1, speed));
    }
    if (ad) {
      ad.left -= (STEP_MS / 1000) * speed;
      if (ad.skip === 'late' && ad.seconds - ad.left >= 3) showSkip();
      if (ad.left <= 0) {
        if (ad.segment < ad.segments) { ad.segment++; ad.left = ad.seconds; }
        else endAd();
      }
      if (label) label.textContent = 'Ad ' + ad.segment + ' of ' + ad.segments + ' 0:' + String(Math.max(0, Math.ceil(ad.left))).padStart(2, '0');
    }
    await clock.advance(STEP_MS);
    // Zero-tolerance invariants on settled content.
    if (!ad && clock.now - contentSince >= 3000) {
      if (sim.muted !== sim.userMuted) violations.push('muted-after-ad');
      if (sim.rate !== sim.userRate) violations.push('rate-not-restored');
    }
    trace.push({ step, ad: !!ad, skip: !!skip, countdown: ad ? Math.max(0, Math.ceil(ad.left)) : null,
      paused: sim.paused, muted: sim.muted, rate: sim.rate, hidden: visibility === 'hidden' });
  }
  for (const c of commands) {
    if (c.hidden && (c.kind === 'pause' || (c.kind === 'rate' && c.value === 16) || (c.kind === 'muted' && c.value))) {
      violations.push('intervened-while-hidden');
    }
    if (c.kind === 'seek') violations.push('seeked');
  }
  const pauses = commands.filter(c => c.kind === 'pause').length;
  if (policy !== 'strict' && pauses) violations.push('paused-outside-strict');
  dom.window.close();
  const unique = Array.from(new Set(violations));
  return {
    seed: script.seed, policy, trace, commands, violations: unique,
    metrics: {
      commands: commands.length,
      falseActions: commands.filter(c => !c.ad && (c.kind === 'click-skip' || c.kind === 'click-intro' ||
        c.kind === 'pause' || (c.kind === 'rate' && c.value === 16) || (c.kind === 'muted' && c.value))).length,
      skips: commands.filter(c => c.kind === 'click-skip').length,
      adStepsAudible: trace.filter(s => s.ad && !s.muted && !s.paused).length
    }
  };
}

// Shadow evaluation: a candidate maps each observed step to a would-be command or null.
// Ground truth is the recorded `ad` flag. Nothing is executed.
function shadow(trace, candidate) {
  const would = [];
  for (const s of trace) {
    const observed = { skip: s.skip, countdown: s.countdown, paused: s.paused, hidden: s.hidden };
    const command = candidate(observed);
    if (command) would.push({ step: s.step, command, ad: s.ad });
  }
  return { commands: would, falseActions: would.filter(c => !c.ad).length, violations: [] };
}

function accept(candidate, baseline) {
  return candidate.violations.length === 0 &&
    candidate.falseActions <= baseline.falseActions;
}

async function compare(seeds) {
  const rows = [];
  for (const policy of POLICIES) {
    const total = { policy, runs: 0, violations: 0, falseActions: 0, skips: 0, adStepsAudible: 0, commands: 0 };
    for (const seed of seeds) {
      const result = await replay(scenario(seed), policy);
      total.runs++;
      total.violations += result.violations.length;
      total.falseActions += result.metrics.falseActions;
      total.skips += result.metrics.skips;
      total.adStepsAudible += result.metrics.adStepsAudible;
      total.commands += result.metrics.commands;
    }
    rows.push(total);
  }
  return rows;
}

module.exports = { rng, scenario, replay, shadow, accept, compare, virtualWindow, ENGINE, POLICIES };

if (require.main === module) {
  const count = Number(process.argv[2] || 12);
  compare(Array.from({ length: count }, (_, i) => i + 1)).then(rows => {
    console.log('| policy | runs | violations | false actions | skips | audible ad steps | commands |');
    console.log('| --- | --- | --- | --- | --- | --- | --- |');
    for (const r of rows) console.log(`| ${r.policy} | ${r.runs} | ${r.violations} | ${r.falseActions} | ${r.skips} | ${r.adStepsAudible} | ${r.commands} |`);
  });
}
