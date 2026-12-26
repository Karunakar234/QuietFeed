// V6.18 provider adapters. Hulu, Peacock, Disney+, Max, Paramount+ and Netflix use the global press-only
// adapter (RuleSet.withGlobalAdProtection): press an explicit Skip Ad during an ad, nothing else, never touch
// media. Markup is illustrative, not captured from the providers; device evidence is still required.
const test = require('node:test');
const assert = require('node:assert/strict');
const { load, tick } = require('./harness');

const PROVIDERS = {
  hulu: 'https://www.hulu.com/watch/0',
  peacock: 'https://www.peacocktv.com/watch/playback/0',
  disney_plus: 'https://www.disneyplus.com/play/0',
  hbo_max: 'https://play.max.com/video/watch/0',
  paramount_plus: 'https://www.paramountplus.com/shows/video/0/',
  netflix: 'https://www.netflix.com/watch/0'
};
const globalRule = id => ({ platform_id: id, key: 'skip_ads', title: 'Skip ads', action: 'skip_ads', selectors: [],
  url_patterns: [], text_matches: [], is_pro: false, default_on: true, media_untouched: true });
const PROGRAMME = ['Skip Intro', 'Skip Recap', 'Skip Credits', 'Next Episode', 'Skip', 'Skip Preview'];

function boot(id, { ad = true, adSkip = false, enabled = true } = {}) {
  const controls = PROGRAMME.map((text, i) => `<button id="p${i}">${text}</button>`).join('') +
    (adSkip ? '<button id="adskip">Skip Ad</button>' : '');
  const html = `<div class="player"><video id="v"></video>${ad ? '<span>Ad 1 of 2 · 0:30</span>' : ''}${controls}</div>`;
  const pressed = {};
  const page = load({ url: PROVIDERS[id], html, rules: enabled ? [globalRule(id)] : [],
    beforeBoot: w => w.document.addEventListener('click', e => { pressed[e.target.id] = (pressed[e.target.id] || 0) + 1; }, true) });
  const v = page.document.getElementById('v');
  const writes = [];
  let paused = true;
  Object.defineProperties(v, {
    paused: { get: () => paused },
    muted: { get: () => false, set: x => writes.push('muted') },
    playbackRate: { get: () => 1, set: x => writes.push('rate') },
    currentTime: { get: () => 5, set: x => writes.push('seek') }
  });
  v.pause = () => writes.push('pause');
  v.play = () => { paused = false; return Promise.resolve(); };
  v.play();
  page.pressed = pressed;
  page.writes = writes;
  return page;
}

for (const id of Object.keys(PROVIDERS)) {
  test(id + ': an explicit Skip Ad during an ad is pressed once; programme skips never; media untouched', async () => {
    const page = boot(id, { adSkip: true });
    try {
      await tick(1300);
      assert.equal(page.pressed.adskip, 1);
      PROGRAMME.forEach((_, i) => assert.equal(page.pressed['p' + i] || 0, 0, PROGRAMME[i]));
      assert.deepEqual(page.writes, [], 'DRM-safe: no seek, mute, speed or pause');
    } finally { page.close(); }
  });

  test(id + ': without ad evidence or with the switch off, nothing is pressed', async () => {
    for (const options of [{ ad: false, adSkip: true }, { adSkip: true, enabled: false }]) {
      const page = boot(id, options);
      try {
        await tick(1300);
        assert.equal(Object.keys(page.pressed).length, 0, JSON.stringify(options));
        assert.deepEqual(page.writes, []);
      } finally { page.close(); }
    }
  });
}
