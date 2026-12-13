const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

// "Open app" / "Get the app" hand-offs are hidden for every social provider and YouTube by default
// (Stay in QuietFeed); ordinary controls and posts that merely mention an app stay.
const providers = {
  youtube: 'https://m.youtube.com/',
  facebook: 'https://m.facebook.com/',
  instagram: 'https://www.instagram.com/',
  x: 'https://x.com/home',
  reddit: 'https://www.reddit.com/',
  threads: 'https://www.threads.net/',
  tiktok: 'https://www.tiktok.com/',
  linkedin: 'https://www.linkedin.com/feed/',
  youtube_music: 'https://music.youtube.com/',
  amazon_prime: 'https://www.amazon.com/gp/video/',
  netflix: 'https://www.netflix.com/',
  hbo_max: 'https://play.max.com/',
  disney_plus: 'https://www.disneyplus.com/',
  hulu: 'https://www.hulu.com/',
  paramount_plus: 'https://www.paramountplus.com/',
  peacock: 'https://www.peacocktv.com/',
  apple_tv: 'https://tv.apple.com/',
  crunchyroll: 'https://www.crunchyroll.com/',
  twitch: 'https://m.twitch.tv/',
  tubi: 'https://tubitv.com/',
  pluto_tv: 'https://pluto.tv/',
  spotify: 'https://open.spotify.com/',
  pandora: 'https://www.pandora.com/',
  amazon_music: 'https://music.amazon.com/',
  aha: 'https://www.aha.video/',
  etv_win: 'https://www.etvwin.com/',
  sun_nxt: 'https://www.sunnxt.com/',
  zee5: 'https://www.zee5.com/'
};

for (const [id, url] of Object.entries(providers)) {
  test(`${id}: open-app buttons, links and store hand-offs are hidden`, async () => {
    const page = load({
      url,
      html: `
        <button id="open-app"> Open App </button>
        <a id="open-in-app" href="/x">Open in app</a>
        <div role="button" id="get-app">Get the app</div>
        <a id="full-app" href="/x">Get the full app experience</a>
        <a id="use-app" href="/x">Use the ${id} app</a>
        <button id="watch-app">Watch in the app</button>
        <button id="label-only" aria-label="Continue in app"><span aria-hidden="true">↗</span></button>
        <a id="title-only" title="Listen in app" href="/x"><span aria-hidden="true">Music</span></a>
        <a id="store" href="itms-apps://apps.apple.com/app/id1">Install</a>
        <button id="like">Like</button>
        <a id="post" href="/p/1">I built an app this weekend, open it and tell me what you think</a>
        <button id="open">Open</button>
        <a id="apps" href="/apps">Apps</a>`,
      rules: defaultRules(id)
    });
    await tick();
    const hidden = (el) => el.hasAttribute('data-stillfeed-hidden')
      || page.window.getComputedStyle(el).display === 'none';
    const $ = (sel) => page.document.getElementById(sel);
    for (const sel of ['open-app', 'open-in-app', 'get-app', 'full-app', 'use-app', 'watch-app', 'label-only', 'title-only', 'store']) {
      assert.ok(hidden($(sel)), `${sel} hidden`);
    }
    for (const sel of ['like', 'post', 'open', 'apps']) assert.ok(!hidden($(sel)), `${sel} kept`);
    page.close();
  });
}

for (const id of ['facebook', 'instagram', 'x', 'reddit', 'threads', 'tiktok', 'linkedin', 'spotify']) {
  test(id + ': only declines the relevant promotion, leaving account and message dialogs alone', async () => {
    const clicked = [];
    const offer = id === 'spotify' ? 'Try Premium for a month' : 'Get the full app experience';
    const page = load({
      url: providers[id], rules: defaultRules(id),
      html: '<div role="dialog">Save password?<button id="account">Not now</button></div>' +
        '<div role="dialog">Get the app<textarea></textarea><button id="reply">No thanks</button></div>' +
        '<div role="dialog" aria-label="' + offer + '"><button id="decline">Not now</button></div>' +
        '<button id="outside">Dismiss</button>',
      beforeBoot(w) { w.document.addEventListener('click', e => clicked.push(e.target.id)); }
    });
    try {
      await tick(150);
      assert.deepEqual(clicked, ['decline']);
    } finally { page.close(); }
  });
}
