// Experimental hide_sponsored rules (off by default): a feed post is hidden only when one of its short
// labels is exactly the ad label. The markup here is synthetic; real feeds are not yet verified.
const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

const HIDDEN = el => el.hasAttribute('data-stillfeed-hidden');

function feed(url, platform, html) {
  return load({ url, html, rules: defaultRules(platform, { hide_sponsored: true }) });
}

test('hide_sponsored ships off by default on every social platform', () => {
  for (const id of ['instagram', 'facebook', 'x', 'reddit', 'threads', 'tiktok', 'linkedin']) {
    assert.ok(!defaultRules(id).some(r => r.key === 'hide_sponsored'), id);
    assert.ok(defaultRules(id, { hide_sponsored: true }).some(r => r.key === 'hide_sponsored'), id);
  }
});

test('Facebook: a post labelled exactly "Sponsored" is hidden; a post that mentions sponsorship is not', async () => {
  const page = feed('https://m.facebook.com/', 'facebook',
    '<div role="article" id="ad"><a>Brand</a><span>Sponsored</span><p>Buy now</p></div>' +
    '<div role="article" id="post"><a>Friend</a><p>Sponsored by my local bakery, what a day!</p></div>');
  try {
    await tick();
    assert.ok(HIDDEN(page.document.getElementById('ad')));
    assert.ok(!HIDDEN(page.document.getElementById('post')));
  } finally { page.close(); }
});

test('X: an exact "Ad" label hides the post; the word inside a sentence does not', async () => {
  const page = feed('https://x.com/home', 'x',
    '<article data-testid="tweet" id="ad"><span>Brand</span><span>Ad</span></article>' +
    '<article data-testid="tweet" id="post"><span>Friend</span><span>Ad campaigns are everywhere</span></article>');
  try {
    await tick();
    assert.ok(HIDDEN(page.document.getElementById('ad')));
    assert.ok(!HIDDEN(page.document.getElementById('post')));
  } finally { page.close(); }
});

test('LinkedIn: an aria-label of exactly "Promoted" counts as the label', async () => {
  const page = feed('https://www.linkedin.com/feed/', 'linkedin',
    '<div class="feed-shared-update-v2" id="ad"><a aria-label="Promoted">·</a><p>Hiring now</p></div>' +
    '<div class="feed-shared-update-v2" id="post"><p>Promoted to manager today!</p></div>');
  try {
    await tick();
    assert.ok(HIDDEN(page.document.getElementById('ad')));
    assert.ok(!HIDDEN(page.document.getElementById('post')));
  } finally { page.close(); }
});

test('Reddit: a label that renders after its post still hides the post', async () => {
  const page = feed('https://www.reddit.com/', 'reddit', '<shreddit-post id="ad"><a>r/brand</a></shreddit-post>');
  try {
    await tick();
    const post = page.document.getElementById('ad');
    assert.ok(!HIDDEN(post));
    const label = page.document.createElement('span');
    label.textContent = 'Promoted';
    post.append(label);
    await tick(200);
    assert.ok(HIDDEN(post));
  } finally { page.close(); }
});

test('With the switch off, nothing is hidden', async () => {
  const page = load({ url: 'https://m.facebook.com/', rules: defaultRules('facebook'),
    html: '<div role="article" id="ad"><span>Sponsored</span></div>' });
  try {
    await tick();
    assert.ok(!HIDDEN(page.document.getElementById('ad')));
  } finally { page.close(); }
});
