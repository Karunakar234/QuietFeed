// Experimental hide_sponsored rules (off by default): a feed post is hidden only when one of its short
// labels is exactly the ad label. The markup here is synthetic; real feeds are not yet verified.
const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

const HIDDEN = el => el.hasAttribute('data-stillfeed-hidden');

function feed(url, platform, html) {
  return load({ url, html, rules: defaultRules(platform, { hide_sponsored: true }) });
}

test('hide_sponsored is on for Facebook and ships off on the other social platforms', () => {
  assert.ok(defaultRules('facebook').some(r => r.key === 'hide_sponsored'));
  for (const id of ['instagram', 'x', 'reddit', 'threads', 'tiktok', 'linkedin']) {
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
  const page = load({ url: 'https://m.facebook.com/', rules: defaultRules('facebook', { hide_sponsored: false }),
    html: '<div role="article" id="ad"><span>Sponsored</span></div>' });
  try {
    await tick();
    assert.ok(!HIDDEN(page.document.getElementById('ad')));
  } finally { page.close(); }
});

// DEBUG-only label probe: structure evidence for fixing selectors, with no post content.
const probeLines = page => page.messages.filter(m => m.type === 'debug' && m.message.includes('mode=label-probe')).map(m => m.message);
// The app always adds the global press-only ad rule (RuleSet.withGlobalAdProtection); rules.json does not.
const GLOBAL = { platform_id: 'facebook', key: 'skip_ads', title: 'Skip ads', action: 'skip_ads', selectors: [],
  url_patterns: [], text_matches: [], media_untouched: true, is_pro: false, default_on: true };
function probed(rules, diagnostics = true) {
  return load({
    url: 'https://m.facebook.com/', rules: [GLOBAL, ...rules],
    html: '<div data-pagelet="FeedUnit_3"><div role="article"><span>Brand Name 123</span>' +
      '<span>Sponsored</span><p>Secret post text https://example.com/x</p></div></div>',
    afterEngine: w => w.__stillfeed.setAdDiagnostics(diagnostics)
  });
}

test('label probe logs the label and masked ancestor structure, never post content', async () => {
  const page = probed(defaultRules('facebook', { hide_sponsored: false }));
  try {
    await tick(3300);
    const lines = probeLines(page);
    assert.equal(lines.length, 1);
    assert.match(lines[0], /label=sponsored via=text rule=off covered=no chain=div\[role=article\]>div\[data-pagelet=FeedUnit_#\]/);
    assert.ok(!/Brand|Secret|example|123|https/.test(lines[0]), lines[0]);
  } finally { page.close(); }
});

test('label probe reports whether hide_sponsored reaches the labelled post', async () => {
  const page = probed(defaultRules('facebook', { hide_sponsored: true }));
  try {
    await tick(3300);
    assert.match(probeLines(page)[0], /rule=on covered=depth1/);
  } finally { page.close(); }
});

test('label probe is silent without diagnostics', async () => {
  const page = probed(defaultRules('facebook', { hide_sponsored: false }), false);
  try {
    await tick(3300);
    assert.equal(probeLines(page).length, 0);
  } finally { page.close(); }
});

// QF-SOCIAL-004: app-like social layout support.
test('Stay in QuietFeed presses only the dialog\'s own decline, never Open app or Log in', async () => {
  const clicks = [];
  const page = load({
    url: 'https://www.tiktok.com/', rules: defaultRules('tiktok'),
    html: '<div role="dialog"><p>Get the full app experience</p>' +
      '<button id="open">Open TikTok</button><button id="later">Not now</button><button id="login">Log in</button></div>' +
      '<button id="outside">Not now</button>'
  });
  try {
    for (const id of ['open', 'later', 'login', 'outside']) page.document.getElementById(id).addEventListener('click', () => clicks.push(id));
    await tick(200);
    assert.deepEqual(clicks, ['later']);
  } finally { page.close(); }
});

test('an inner feed scroller reports scrolling down, then reveals controls after a pause', async () => {
  const page = load({ url: 'https://www.tiktok.com/', rules: defaultRules('tiktok'),
    html: '<div id="feed" style="overflow:auto"></div>',
    beforeBoot: w => { w.document.elementFromPoint = () => w.document.body; } });
  try {
    const feed = page.document.getElementById('feed');
    const scrollMessages = () => page.messages.filter(m => m.type === 'pageScroll').map(m => m.immersive);
    for (let y = 100; y <= 900; y += 200) {
      Object.defineProperty(feed, 'scrollTop', { value: y, configurable: true });
      feed.dispatchEvent(new page.window.Event('scroll'));
    }
    assert.deepEqual(scrollMessages(), [true]);
    await tick(1400);
    assert.deepEqual(scrollMessages(), [true, false]);
  } finally { page.close(); }
});

// QF-SOCIAL-008: Facebook comments are role="article" inside the post. A comment reading exactly
// "Sponsored" must not hide the regular post that contains it.
test('Facebook: a comment that says "Sponsored" never hides the post around it', async () => {
  const page = feed('https://m.facebook.com/', 'facebook',
    '<div role="article" id="post"><a>Friend</a><p>Holiday photos</p>' +
      '<div role="article" id="comment"><a>Someone</a><span>Sponsored</span></div></div>' +
    '<div role="article" id="ad"><a>Brand</a><span>Sponsored</span>' +
      '<div role="article" id="ad-comment"><a>Someone</a><span>Nice</span></div></div>');
  try {
    await tick();
    assert.ok(!HIDDEN(page.document.getElementById('post')), 'regular post stays');
    assert.ok(HIDDEN(page.document.getElementById('ad')), 'post labelled Sponsored in its own header is hidden');
  } finally { page.close(); }
});
