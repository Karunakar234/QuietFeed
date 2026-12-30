const test = require('node:test');
const assert = require('node:assert/strict');
const { load, defaultRules, tick } = require('./harness');

test('YouTube: a Shorts link becomes the normal watch page', () => {
  const page = load({ url: 'https://m.youtube.com/shorts/abc_123', rules: defaultRules('youtube') });
  assert.deepEqual(page.navigations, ['/watch?v=abc_123']);
  page.close();
});

test('YouTube: the Shorts feed itself goes home', () => {
  const page = load({ url: 'https://m.youtube.com/shorts', rules: defaultRules('youtube') });
  assert.deepEqual(page.navigations, ['/']);
  page.close();
});

test('YouTube: disabling Hide Shorts preserves the feed and subsequent swipes', async t => {
  const page = load({url: 'https://m.youtube.com/shorts', rules: defaultRules('youtube', {hide_shorts:false})});
  t.after(page.close);
  for (const id of ['first', 'second']) {
    page.window.history.pushState({}, '', '/shorts/' + id);
    await tick();
    assert.equal(page.window.location.pathname, '/shorts/' + id);
    assert.deepEqual(page.navigations, []);
  }
});

test('YouTube: a normal watch page is left alone', () => {
  const page = load({ url: 'https://m.youtube.com/watch?v=xyz', rules: defaultRules('youtube') });
  assert.deepEqual(page.navigations, []);
  page.close();
});

test('Instagram: Explore redirects to search without looping', () => {
  const explore = load({ url: 'https://www.instagram.com/explore/', rules: defaultRules('instagram') });
  assert.deepEqual(explore.navigations, ['/explore/search/']);
  explore.close();
  const search = load({ url: 'https://www.instagram.com/explore/search/', rules: defaultRules('instagram') });
  assert.deepEqual(search.navigations, []);
  search.close();
});

test('Instagram: Reels open by default', () => {
  const page = load({ url: 'https://www.instagram.com/reels/', rules: defaultRules('instagram') });
  assert.deepEqual(page.navigations, []);
  page.close();
});

test('Instagram: enabling Hide Reels stops a link before the site router sees it', () => {
  const page = load({
    url: 'https://www.instagram.com/',
    html: '<a id="reels" href="/reels/">Reels</a>',
    rules: defaultRules('instagram', { hide_reels: true })
  });
  let siteSawClick = false;
  page.document.getElementById('reels').addEventListener('click', () => { siteSawClick = true; });
  const event = new page.window.MouseEvent('click', { bubbles: true, cancelable: true });
  page.document.getElementById('reels').dispatchEvent(event);
  assert.equal(event.defaultPrevented, true);
  assert.equal(siteSawClick, false);
  assert.deepEqual(page.navigations, ['/']);
  page.close();
});

test('Instagram: shared Reels swipe by default and lock only when requested', () => {
  const page = load({ url: 'https://www.instagram.com/reel/AbC-12/', rules: defaultRules('instagram') });
  assert.ok(!page.document.documentElement.classList.contains('stillfeed-single'));
  page.close();
  const locked = load({ url: 'https://www.instagram.com/reel/AbC-12/', rules: defaultRules('instagram', { lock_single_reel: true }) });
  assert.ok(locked.document.documentElement.classList.contains('stillfeed-single'));
  locked.close();
});

test('Instagram: suggested posts are hidden and counted once', async () => {
  const page = load({
    url: 'https://www.instagram.com/',
    html: '<article id="suggested">Suggested for you</article><article id="friend">A friend posted</article>',
    rules: defaultRules('instagram')
  });
  await tick();
  assert.ok(page.document.getElementById('suggested').hasAttribute('data-stillfeed-hidden'));
  assert.ok(!page.document.getElementById('friend').hasAttribute('data-stillfeed-hidden'));
  const total = page.messages.filter(message => message.type === 'hidden').reduce((count, message) => count + message.count, 0);
  assert.equal(total, 1);
  page.close();
});

test('Updating rules does not recount an already-hidden post', async () => {
  const page = load({
    url: 'https://www.instagram.com/',
    html: '<article>Suggested for you</article>',
    rules: defaultRules('instagram')
  });
  await tick();
  page.window.__stillfeed.update(defaultRules('instagram'));
  await tick();
  const total = page.messages.filter(message => message.type === 'hidden').reduce((count, message) => count + message.count, 0);
  assert.equal(total, 1);
  page.close();
});

test('DOM mutations scope hide-rule scans to newly added subtrees', async () => {
  let documentScans = 0;
  const page = load({
    url: 'https://www.instagram.com/',
    html: '<main><article>Existing post</article></main>',
    rules: [{
      platform_id: 'instagram', key: 'suggested', title: 'Suggested', action: 'hide',
      selectors: ['article'], url_patterns: [], text_matches: ['Suggested'],
      is_pro: false, default_on: true
    }],
    beforeBoot: window => {
      const original = window.Document.prototype.querySelectorAll;
      window.Document.prototype.querySelectorAll = function (selector) {
        if (selector === 'article') documentScans++;
        return original.call(this, selector);
      };
    }
  });
  await tick();
  documentScans = 0;
  const wrapper = page.document.createElement('section');
  wrapper.innerHTML = '<article>Suggested for you</article>';
  page.document.querySelector('main').appendChild(wrapper);
  await tick();
  assert.equal(documentScans, 0, 'a subtree mutation should not rescan the whole document');
  assert.ok(wrapper.querySelector('article').hasAttribute('data-stillfeed-hidden'));
  page.close();
});

test('YouTube: during an ad, the Skip Ad control is pressed and the media is not seeked, muted, or sped up', async () => {
  let pressed = 0;
  const page = load({
    url: 'https://m.youtube.com/watch?v=test',
    html: '<div id="movie_player" class="ad-showing"><video></video><button class="ytp-ad-skip-button">Skip Ad</button></div>',
    rules: defaultRules('youtube', { skip_ads: true }),
    // The engine's first check runs during boot, so the listener must exist before boot.
    beforeBoot: w => { w.document.addEventListener('click', e => { if (e.target.classList.contains('ytp-ad-skip-button')) pressed++; }, true); }
  });
  const media = page.document.querySelector('video');
  Object.defineProperty(media, 'duration', { configurable: true, value: 30 });
  await tick(250);
  assert.equal(pressed, 1);
  assert.equal(media.currentTime, 0);
  assert.equal(media.muted, false);
  assert.equal(media.playbackRate, 1);
  page.close();
});

test('YouTube: an unskippable ad is fast-forwarded, then restored when it ends', async () => {
  const page = load({
    url: 'https://m.youtube.com/watch?v=test',
    html: '<div id="movie_player" class="ad-showing"><video></video></div>',
    rules: defaultRules('youtube', { skip_ads: true })
  });
  const media = page.document.querySelector('video');
  Object.defineProperty(media, 'duration', { configurable: true, value: 30 });
  await tick(250);
  assert.ok(media.currentTime > 29, `currentTime should be advanced: ${media.currentTime}`);
  assert.equal(media.muted, true);
  assert.equal(media.playbackRate, 16);
  // The ad ends and the player swaps its controls, a child-list change the engine watches.
  const player = page.document.getElementById('movie_player');
  player.classList.remove('ad-showing');
  player.appendChild(page.document.createElement('div'));
  await tick(700);
  assert.equal(media.muted, false);
  assert.equal(media.playbackRate, 1);
  page.close();
});

test('YouTube: ad filtering does not replace or recursively rewrite native JSON parsing', () => {
  let nativeParse;
  const page = load({
    url: 'https://m.youtube.com/',
    rules: defaultRules('youtube', { skip_ads: true }),
    beforeBoot: window => { nativeParse = window.JSON.parse; }
  });
  assert.equal(page.window.JSON.parse, nativeParse);
  const payload = page.window.JSON.parse('{"player":{"adPlacements":[{"id":"provider-owned"}]}}');
  assert.equal(payload.player.adPlacements[0].id, 'provider-owned');
  page.close();
});

test('YouTube: ad skip does not alter playback when disabled', async () => {
  const page = load({
    url: 'https://m.youtube.com/watch?v=test',
    html: '<div id="movie_player" class="ad-showing"><video></video></div>',
    rules: defaultRules('youtube', { skip_ads: false })
  });
  const media = page.document.querySelector('video');
  Object.defineProperty(media, 'duration', { configurable: true, value: 30 });
  await tick(250);
  assert.equal(media.currentTime, 0);
  assert.equal(media.muted, false);
  assert.equal(media.playbackRate, 1);
  page.close();
});

test('YouTube: while an ad plays, its video and overlay are invisible but keep their layout; content is not hidden', async () => {
  const page = load({
    url: 'https://m.youtube.com/watch?v=test',
    html: '<div id="movie_player" class="ad-showing"><video></video><div class="ytp-ad-player-overlay">Ad</div></div>',
    rules: defaultRules('youtube', { skip_ads: true })
  });
  const w = page.window;
  const video = page.document.querySelector('video');
  const overlay = page.document.querySelector('.ytp-ad-player-overlay');
  await tick(50);
  assert.equal(w.getComputedStyle(video).visibility, 'hidden');
  assert.equal(w.getComputedStyle(overlay).visibility, 'hidden');
  assert.notEqual(w.getComputedStyle(video).display, 'none', 'display:none would change playback and layout');
  // The ad ends: the player removes its ad class and overlay, and swaps its controls.
  const player = page.document.getElementById('movie_player');
  player.classList.remove('ad-showing');
  overlay.remove();
  player.appendChild(page.document.createElement('div'));
  await tick(700);
  assert.equal(w.getComputedStyle(video).visibility, 'visible');
  page.close();
});

test('YouTube: turning ad skipping on presses Skip Ad from then on, and off stops it', async () => {
  let pressed = 0;
  const page = load({
    url: 'https://m.youtube.com/watch?v=test',
    html: '<div id="movie_player" class="ad-showing"><video></video><button class="ytp-ad-skip-button">Skip Ad</button></div>',
    rules: defaultRules('youtube', { skip_ads: false }),
    beforeBoot: w => { w.document.addEventListener('click', e => { if (e.target.classList.contains('ytp-ad-skip-button')) pressed++; }, true); }
  });
  await tick(250);
  assert.equal(pressed, 0, 'ad skipping is off, so nothing is pressed');
  // User toggles skip_ads on in the filter module
  page.window.__stillfeed.update(defaultRules('youtube', { skip_ads: true }));
  await tick(250);
  assert.equal(pressed, 1);
  page.close();
});

test('YouTube Music: a promo pop-up is dismissed using its button', async () => {
  const page = load({
    url: 'https://music.youtube.com/',
    html: '<tp-yt-paper-dialog><ytmusic-mealbar-promo-renderer>Get the app<button id="no">No thanks</button></ytmusic-mealbar-promo-renderer></tp-yt-paper-dialog>',
    rules: defaultRules('youtube_music')
  });
  let pressed = 0;
  page.document.getElementById('no').addEventListener('click', () => { pressed++; });
  await tick();
  assert.equal(pressed, 1);
  assert.equal(page.document.querySelector('tp-yt-paper-dialog').hasAttribute('data-stillfeed-hidden'), false);
  page.close();
});

test('YouTube Music: a reused pop-up is dismissed again', async () => {
  const page = load({
    url: 'https://music.youtube.com/',
    html: '<tp-yt-paper-dialog><button id="no">Not now</button></tp-yt-paper-dialog>',
    rules: defaultRules('youtube_music')
  });
  let pressed = 0;
  page.document.getElementById('no').addEventListener('click', () => { pressed++; });
  await tick();
  assert.equal(pressed, 1);
  await tick(1050);
  page.document.body.appendChild(page.document.createElement('div'));
  await tick();
  assert.equal(pressed, 2);
  page.close();
});

test('YouTube Music: an invisible button is not pressed', async () => {
  const page = load({
    url: 'https://music.youtube.com/',
    html: '<button id="no">No thanks</button>',
    rules: defaultRules('youtube_music'),
    beforeBoot: window => {
      const real = window.Element.prototype.getClientRects;
      window.Element.prototype.getClientRects = function () {
        return this.id === 'no' ? [] : real.call(this);
      };
    }
  });
  let pressed = 0;
  page.document.getElementById('no').addEventListener('click', () => { pressed++; });
  await tick();
  assert.equal(pressed, 0);
  page.close();
});

// Counts ad checks: each check looks up the YouTube ad indicator once.
function countPlayerLookups(window) {
  const counter = { n: 0 };
  const original = window.Document.prototype.querySelectorAll;
  window.Document.prototype.querySelectorAll = function (selector) {
    if (selector === '#movie_player.ad-showing') counter.n++;
    return original.call(this, selector);
  };
  return counter;
}

test('YouTube: with no video on the page, ad checks never query the player', async () => {
  let lookups;
  const page = load({
    url: 'https://m.youtube.com/',
    html: '<ytm-browse><ytm-rich-item-renderer>Video</ytm-rich-item-renderer></ytm-browse>',
    rules: defaultRules('youtube', { skip_ads: true }),
    beforeBoot: window => { lookups = countPlayerLookups(window); }
  });
  for (let i = 0; i < 20; i++) {
    page.document.querySelector('ytm-browse').appendChild(page.document.createElement('ytm-rich-item-renderer'));
    await tick(20);
  }
  await tick(1200);
  assert.equal(lookups.n, 0, 'the feed has no media, so there is no ad to look for');
  page.close();
});

test('YouTube: a burst of page changes runs at most two ad checks per second', async () => {
  let lookups;
  const page = load({
    url: 'https://m.youtube.com/watch?v=test',
    html: '<div id="movie_player"><video></video></div><div id="list"></div>',
    rules: defaultRules('youtube', { skip_ads: true }),
    beforeBoot: window => { lookups = countPlayerLookups(window); }
  });
  await tick(300);
  lookups.n = 0;
  // About 50 DOM changes over one second, like a playing video's progress UI.
  for (let i = 0; i < 50; i++) {
    page.document.getElementById('list').appendChild(page.document.createElement('span'));
    await tick(20);
  }
  assert.ok(lookups.n <= 3, `expected at most ~2 checks per second, got ${lookups.n}`);
  assert.ok(lookups.n >= 1, 'changes on a page with a player still trigger a check');
  page.close();
});

test('history fallback shares the player timer and survives repeated rule changes', t => {
  const intervals = new Map();
  let next = 0, changePath;
  const enabled = defaultRules('youtube', { skip_ads: true });
  const disabled = enabled.filter(r => !['skip_ads', 'skip_ad_button'].includes(r.action));
  const page = load({
    url: 'https://m.youtube.com/', rules: disabled,
    beforeBoot(w) {
      changePath = w.history.replaceState.bind(w.history);
      w.setInterval = (fn, delay) => { intervals.set(++next, { fn, delay }); return next; };
      w.clearInterval = id => intervals.delete(id);
    }
  });
  t.after(page.close);
  for (const [rules, delay] of [[disabled, 2000], [enabled, 1000], [enabled, 1000], [disabled, 2000]]) {
    page.window.__stillfeed.update(rules);
    assert.equal(intervals.size, 1);
    const timer = [...intervals.values()][0];
    assert.equal(timer.delay, delay);
    const id = 'clip' + page.navigations.length;
    changePath({}, '', '/shorts/' + id);
    const before = page.navigations.length;
    if (delay === 1000) {
      timer.fn();
      assert.equal(page.navigations.length, before);
    }
    timer.fn();
    assert.equal(page.navigations.at(-1), '/watch?v=' + id);
    changePath({}, '', '/');
  }
});


test('Recommendation shelf filtering preserves YouTube and YouTube Music search routes', async () => {
  const rule = {
    platform_id: 'youtube', key: 'hide_recommendation_rows', action: 'hide',
    selectors: ['section'], text_matches: ['^recommended for you$']
  };
  for (const url of [
    'https://m.youtube.com/',
    'https://m.youtube.com/results?search_query=music',
    'https://music.youtube.com/search?q=music'
  ]) {
    const page = load({
      url,
      html: '<section id="shelf" aria-label="Recommended for you"><h2>Recommended for you</h2><p>Music result</p></section>',
      rules: [{ ...rule, platform_id: url.includes('music.youtube.com') ? 'youtube_music' : 'youtube' }]
    });
    try {
      await tick();
      assert.equal(page.document.getElementById('shelf').hasAttribute('data-stillfeed-hidden'),
        new URL(url).pathname === '/', url);
      assert.deepEqual(page.navigations, []);
    } finally {
      page.close();
    }
  }
});
