const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

for (const id of ['hbo_max', 'disney_plus', 'hulu', 'paramount_plus', 'peacock']) {
  test(id + ': banner filter protects media, controls and dialogs', async () => {
    const page = load({ url: 'https://example.com/', rules: defaultRules(id), html:
      '<aside id="banner" aria-label="Advertisement">Promotion</aside>' +
      '<section id="player" aria-label="Advertisement"><video></video></section>' +
      '<button id="control" aria-label="Advertisement">Ad control</button>' +
      '<div id="dialog" role="dialog" aria-label="Sponsored">Dialog</div>' });
    try {
      await tick(150);
      const hidden = id => page.document.getElementById(id).hasAttribute('data-stillfeed-hidden');
      assert.equal(hidden('banner'), true);
      for (const id of ['player','control','dialog']) assert.equal(hidden(id), false);
      const banner = page.document.getElementById('banner');
      banner.append(page.document.createElement('video'));
      await tick(150);
      assert.equal(hidden('banner'), false);
      banner.querySelector('video').remove();
      await tick(150);
      assert.equal(hidden('banner'), true);
      banner.setAttribute('aria-label', 'Programme information');
      await tick(150);
      assert.equal(hidden('banner'), false);
      banner.setAttribute('aria-label', 'Sponsored');
      await tick(150);
      assert.equal(hidden('banner'), true);
      page.window.__stillfeed.update(defaultRules(id, { block_ad_banners: false }));
      await tick(150);
      assert.equal(hidden('banner'), false);
    } finally { page.close(); }
  });
}

test('banner observer follows filter toggles without a reload', async () => {
  const id = 'hulu';
  const page = load({ url: 'https://www.hulu.com/', rules: defaultRules(id, { block_ad_banners: false }),
    html: '<aside id="banner" aria-label="Programme information">Promotion</aside>' });
  try {
    const banner = page.document.getElementById('banner');
    page.window.__stillfeed.update(defaultRules(id));
    await tick(150);
    banner.setAttribute('aria-label', 'Advertisement');
    await tick(150);
    assert.equal(banner.hasAttribute('data-stillfeed-hidden'), true);
    page.window.__stillfeed.update(defaultRules(id, { block_ad_banners: false }));
    await tick(150);
    assert.equal(banner.hasAttribute('data-stillfeed-hidden'), false);
  } finally { page.close(); }
});
