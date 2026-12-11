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
  linkedin: 'https://www.linkedin.com/feed/'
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
    for (const sel of ['open-app', 'open-in-app', 'get-app', 'full-app', 'use-app', 'store']) {
      assert.ok(hidden($(sel)), `${sel} hidden`);
    }
    for (const sel of ['like', 'post', 'open', 'apps']) assert.ok(!hidden($(sel)), `${sel} kept`);
    page.close();
  });
}
