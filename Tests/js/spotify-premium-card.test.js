const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

// Captured on Spotify's home page (simulator, 2026-12-05): the Premium card is a div with
// data-testid="premium-banner". Its Close button sits one wrapper down (div > div > button),
// and its text begins with the logo's accessible name, "Spotify logo", before the headline.
test('Spotify: the "Come back to Premium" home card is hidden', async () => {
  const page = load({
    url: 'https://open.spotify.com/',
    html: `<main>
      <div data-testid="premium-banner" id="promo">
        <svg><title>Spotify logo</title></svg>
        <p>Come back to Premium: Try 2 months of Premium Individual for $6.99.</p>
        <p>Only $12.99/month after. Cancel anytime.</p>
        <div><button aria-label="Close">x</button></div>
      </div>
      <div id="content"><p>Good evening</p></div>
    </main>`,
    rules: defaultRules('spotify')
  });
  await tick();
  assert.ok(page.document.getElementById('promo').hasAttribute('data-stillfeed-hidden'));
  assert.ok(!page.document.getElementById('content').hasAttribute('data-stillfeed-hidden'));
  page.close();
});
