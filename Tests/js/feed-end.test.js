// "A feed that ends" (FeedEnd.js). Markup is synthetic, using the selectors the app already relies on;
// it does not prove how the live sites lay out or load their feeds.
const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { bundledScript } = require('./bundled-script');

// Exactly the wrapper WebModel.feedEndSource builds; only tests pass `env`.
const source = '(function (options, env) {\n' + bundledScript('FeedEnd') + '\n})';
const wait = (ms = 60) => new Promise(r => setTimeout(r, ms));
const range = (from, to) => Array.from({ length: to - from + 1 }, (_, i) => from + i);
const HOSTS = { x: 'x.com', reddit: 'www.reddit.com', facebook: 'm.facebook.com', instagram: 'www.instagram.com',
  threads: 'www.threads.com', linkedin: 'www.linkedin.com' };

const unit = {
  x: n => `<div class="cell"><article data-testid="tweet" id="p${n}"><a href="/friend/status/${n}">1h</a><video></video></article></div>`,
  reddit: n => `<article><shreddit-post id="p${n}"><a href="/r/calm/comments/a${n}/title/">Post</a></shreddit-post></article>`,
  facebook: n => `<div data-tracking-duration-id="t${n}" id="p${n}">Post</div>`,
  instagram: n => `<article id="p${n}"><a href="/friend/p/C${n}/">1h</a></article>`,
  threads: n => `<div><div data-pressable-container="true" id="p${n}"><a href="/@friend/post/D${n}">1h</a></div></div>`,
  linkedin: n => `<div><div class="feed-shared-update-v2" id="p${n}"><a href="/feed/update/urn:li:activity:${n}/">1h</a></div></div>`
};
const units = (id, from, to) => range(from, to).map(unit[id]).join('');

function open(t, id, path, html, { options = {}, env = { isTrusted: () => true }, storage, before } = {}) {
  const list = id === 'facebook' ? '<div data-type="vscroller" id="list">' : '<div id="list">';
  const dom = new JSDOM(`<nav id="tabs"><a href="/">Home</a></nav><main>${list}${html}</div><div id="loader"></div></main>`, {
    url: `https://${HOSTS[id]}${path}`, runScripts: 'outside-only', pretendToBeVisual: true
  });
  const w = dom.window;
  t.after(() => w.close());
  const messages = [];
  const paused = [];
  let card;
  w.webkit = { messageHandlers: { qfFeedEnd: { postMessage: m => messages.push(JSON.parse(JSON.stringify(m))) } } };
  w.HTMLMediaElement.prototype.pause = function () { paused.push(this); };
  const attach = w.Element.prototype.attachShadow;
  w.Element.prototype.attachShadow = function (init) {
    assert.equal(init.mode, 'closed');
    return (card = attach.call(this, init));
  };
  if (storage) w.sessionStorage.setItem('qf-feed-end', storage);
  if (before) before(w);
  w.eval(source)({ platform: id, host: HOSTS[id], enabled: true, limit: 10, ...options }, env);
  const $ = s => w.document.querySelector(s);
  const visible = () => [...w.document.querySelectorAll('[id^="p"]')].filter(post => {
    for (let n = post; n && n.nodeType === 1; n = n.parentElement) {
      const css = w.getComputedStyle(n);
      if (css.display === 'none' || css.visibility === 'hidden') return false;
    }
    return true;
  }).map(post => +post.id.slice(1));
  return {
    w, $, messages, paused, visible,
    host: () => $('[data-qf-feed-end-card]'),
    card: s => ($('[data-qf-feed-end-card]') ? card.querySelector(s) : null),
    add: markup => $('#list').insertAdjacentHTML('beforeend', markup),
    go: next => { w.history.pushState({}, '', next); w.document.body.append(w.document.createElement('i')); }
  };
}

for (const [id, path] of [['facebook', '/'], ['instagram', '/'], ['x', '/home'], ['reddit', '/r/calm/'], ['threads', '/'], ['linkedin', '/feed/']]) {
  test(`${id}: ten posts, then the card; later posts and the loader stay out`, async t => {
    const page = open(t, id, path, units(id, 1, 8));
    assert.equal(page.host(), null);
    assert.equal(page.w.getComputedStyle(page.$('#loader')).display, 'block');
    page.add(units(id, 9, 14));
    await wait();
    assert.deepEqual(page.visible(), range(1, 10));
    assert.equal(page.card('h2').textContent, 'You\u2019ve reached the end');
    assert.equal(page.card('p').textContent, 'That was 10 posts. Everything else can wait.');
    assert.equal(page.w.getComputedStyle(page.$('#loader')).display, 'none');
    assert.notEqual(page.w.getComputedStyle(page.$('#tabs')).display, 'none');
    page.add(units(id, 15, 20));
    await wait();
    assert.deepEqual(page.visible(), range(1, 10));
    // The card stands after the tenth post.
    const order = page.$('#p10').compareDocumentPosition(page.host());
    assert.ok(order & page.w.Node.DOCUMENT_POSITION_FOLLOWING);
  });
}

test('the feed ends when the last allowed post arrives, before another is loaded', t => {
  const page = open(t, 'x', '/home', units('x', 1, 10));
  assert.ok(page.host());
  assert.equal(page.w.getComputedStyle(page.$('#loader')).display, 'none');
});

test('the card is a labelled region with real buttons, and focus stays where it was', t => {
  const page = open(t, 'x', '/home', units('x', 1, 12));
  assert.equal(page.card('section').getAttribute('role'), 'region');
  assert.equal(page.card('section').getAttribute('aria-label'), 'End of feed');
  assert.deepEqual([...page.card('section').querySelectorAll('button')].map(b => b.textContent), ['Done', '10 more']);
  assert.equal(page.w.document.activeElement, page.w.document.body);
});

test('10 more works once, then only Done is left', async t => {
  const page = open(t, 'reddit', '/', units('reddit', 1, 35));
  page.card('.more').click();
  assert.deepEqual(page.visible(), range(1, 20));
  assert.equal(page.card('.more'), null);
  assert.equal(page.card('p').textContent, 'That was 20 posts. Everything else can wait.');
  page.add(units('reddit', 36, 40));
  await wait();
  assert.deepEqual(page.visible(), range(1, 20));
  page.card('.done').click();
  assert.deepEqual(page.messages, [{ type: 'done' }]);
});

test('clicks the page makes itself are ignored', t => {
  const page = open(t, 'x', '/home', units('x', 1, 15), { env: null });
  page.card('.done').click();
  page.card('.more').click();
  assert.deepEqual(page.messages, []);
  assert.deepEqual(page.visible(), range(1, 10));
  assert.ok(page.card('.more'));
});

test('a recycling list counts distinct posts, not elements', async t => {
  // Six cells, positioned by the site, showing a moving window of posts.
  const page = open(t, 'x', '/home', units('x', 1, 6), { before: w => {
    w.document.head.innerHTML = '<style>.cell{position:absolute}</style>';
    w.Element.prototype.getBoundingClientRect = function () {
      const post = this.querySelector?.('article');
      const n = this.id === 'list' || !post ? 0 : +post.id.slice(1);
      return { top: (n - 1) * 100, bottom: n * 100 };
    };
    w.document.getElementById('list').getBoundingClientRect = () => ({ top: 0, bottom: 5000 });
  } });
  const show = async first => {
    [...page.w.document.querySelectorAll('article')].forEach((post, i) => {
      post.id = 'p' + (first + i);
      post.querySelector('a').setAttribute('href', '/friend/status/' + (first + i));
    });
    await wait();
  };
  await show(3);
  await show(1);
  assert.equal(page.host(), null, 'eight distinct posts so far');
  await show(8);
  assert.deepEqual(page.visible(), [8, 9, 10]);
  assert.ok(page.host());
  assert.equal(page.$('#p11').closest('.cell').getAttribute('data-qf-feed-end'), 'clip', 'keeps its size for the site to measure');
  assert.equal(page.$('#list').nextElementSibling, page.host());
  const height = page.w.getComputedStyle(page.$('#list')).height;
  assert.equal(height, '1000px');
  await show(2);
  assert.deepEqual(page.visible(), range(2, 7), 'scrolling back up shows every post already seen');
  assert.equal(page.w.getComputedStyle(page.$('#list')).height, height);
});

test('scrolled up in a recycling list, the site\'s spacer is left alone', async t => {
  const page = open(t, 'instagram', '/', units('instagram', 1, 12) + '<div id="spacer"></div>');
  assert.equal(page.w.getComputedStyle(page.$('#spacer')).display, 'none');
  for (const n of range(8, 12)) page.$('#p' + n).remove();
  await wait();
  assert.equal(page.w.getComputedStyle(page.$('#spacer')).display, 'block');
  page.$('#spacer').insertAdjacentHTML('beforebegin', units('instagram', 8, 11));
  await wait();
  assert.deepEqual(page.visible(), range(1, 10));
  assert.equal(page.$('#p10').nextElementSibling, page.host());
});

test('posts without a permalink count once each, also when the link arrives late', async t => {
  const bare = n => `<article data-testid="tweet" id="p${n}"></article>`;
  const page = open(t, 'x', '/home', range(1, 9).map(bare).join(''));
  page.$('#p1').innerHTML = '<a href="/friend/status/1">1h</a>';
  await wait();
  assert.equal(page.host(), null);
  page.add(range(10, 12).map(bare).join(''));
  await wait();
  assert.deepEqual(page.visible(), range(1, 10));
});

test('posts hidden by filters do not count, even when the filter runs late', async t => {
  const page = open(t, 'x', '/home', units('x', 1, 12), { before: w => {
    w.document.getElementById('p2').setAttribute('data-stillfeed-hidden', 'hide_sponsored');
    w.document.head.innerHTML = '<style>[data-stillfeed-hidden]{display:none!important}#p3{display:none}</style>';
  } });
  assert.deepEqual(page.visible(), [1, ...range(4, 12)]);
  page.add(units('x', 13, 15));
  page.$('#p5').setAttribute('data-stillfeed-hidden', 'hide_sponsored');
  await wait();
  assert.deepEqual(page.visible(), [1, 4, ...range(6, 13)]);
});

test('a post page is left alone, and going back continues the same allowance', async t => {
  const page = open(t, 'x', '/home', units('x', 1, 14));
  assert.ok(page.host());
  page.go('/friend/status/3');
  await wait();
  assert.equal(page.host(), null);
  assert.deepEqual(page.visible(), range(1, 14), 'replies use the same markup and are never hidden');
  page.$('#list').innerHTML = units('x', 9, 16);
  page.go('/home');
  await wait();
  assert.deepEqual(page.visible(), [9, 10]);
  assert.ok(page.host());
});

test('a different feed starts its own count; the first one keeps its own', async t => {
  const page = open(t, 'reddit', '/r/calm/', units('reddit', 1, 12));
  page.go('/r/quiet/');
  page.$('#list').innerHTML = units('reddit', 21, 28);
  await wait();
  assert.equal(page.host(), null);
  assert.deepEqual(page.visible(), range(21, 28));
  page.go('/r/calm/new/');
  page.$('#list').innerHTML = units('reddit', 31, 34);
  await wait();
  assert.deepEqual(page.visible(), [], 'sorting the same community is not a new feed');
  assert.ok(page.host());
});

test('the allowance also survives a full page load', t => {
  const first = open(t, 'reddit', '/', units('reddit', 1, 12));
  first.card('.more').click();
  const storage = first.w.sessionStorage.getItem('qf-feed-end');
  const second = open(t, 'reddit', '/', units('reddit', 5, 30), { storage });
  assert.deepEqual(second.visible(), [...range(5, 12), ...range(13, 20)]);
  assert.equal(second.card('.more'), null);
  const damaged = open(t, 'reddit', '/', units('reddit', 1, 12), { storage: '{"home":{"counted":7,"extra":"x"},"z":null}' });
  assert.deepEqual(damaged.visible(), range(1, 10));
});

test('opening the platform again gives a new allowance after the posts already seen', t => {
  const page = open(t, 'x', '/home', units('x', 1, 25));
  page.card('.more').click();
  page.w.__quietfeedFeedEnd.newVisit();
  assert.deepEqual(page.visible(), range(1, 25));
  assert.equal(page.host(), null, 'twenty seen before, five of the new ten');
  page.w.__quietfeedFeedEnd.newVisit();
  assert.equal(page.host(), null);
});

test('only listing pages are touched', t => {
  for (const [id, path] of [['x', '/friend/status/1'], ['x', '/messages'], ['x', '/search'], ['x', '/compose/post'], ['x', '/friend'],
    ['reddit', '/r/calm/comments/a1/title/'], ['reddit', '/search/'], ['reddit', '/settings/'], ['facebook', '/messages/'], ['facebook', '/login/'],
    ['instagram', '/direct/inbox/'], ['instagram', '/p/C1/'], ['threads', '/@friend/post/D1'], ['linkedin', '/feed/update/urn:li:activity:1/']]) {
    const page = open(t, id, path, units(id, 1, 15));
    assert.equal(page.visible().length, 15, id + path);
    assert.equal(page.host(), null, id + path);
  }
  const login = open(t, 'x', '/home', units('x', 1, 15) + '<input type="password">');
  assert.equal(login.visible().length, 15);
});

test('other sites, insecure pages and unsupported platforms get nothing', t => {
  for (const options of [{ host: 'example.com' }, { platform: 'youtube' }]) {
    const page = open(t, 'x', '/home', units('x', 1, 15), { options });
    assert.equal(page.w.__quietfeedFeedEnd, undefined);
    assert.equal(page.visible().length, 15);
  }
});

test('off does nothing; turning it off restores the page, and back on applies at once', async t => {
  const page = open(t, 'x', '/home', units('x', 1, 15), { options: { enabled: false } });
  const untouched = page.w.document.documentElement.outerHTML;
  await wait();
  assert.equal(page.w.document.documentElement.outerHTML, untouched);
  page.w.__quietfeedFeedEnd.configure({ enabled: true, limit: 10 });
  assert.deepEqual(page.visible(), range(1, 10));
  page.w.__quietfeedFeedEnd.configure({ enabled: false, limit: 10 });
  assert.equal(page.w.document.documentElement.outerHTML, untouched);
  page.add(units('x', 16, 30));
  await wait();
  assert.equal(page.visible().length, 30);
  page.w.__quietfeedFeedEnd.configure({ enabled: true, limit: 20 });
  assert.deepEqual(page.visible(), range(1, 20));
  page.w.__quietfeedFeedEnd.configure({ enabled: true, limit: 7 });
  assert.equal(page.visible().length, 20, 'an unknown count falls back to twenty');
});

test('dialogs, composers, pinned bars and controls below the list are kept', t => {
  const page = open(t, 'x', '/home', units('x', 1, 12) +
    '<div id="sheet" role="dialog"><article data-testid="tweet" id="quoted"></article></div>' +
    '<div id="composer"><textarea></textarea></div><div id="bar" style="position:fixed">bar</div>', { before: w => {
    w.document.querySelector('main').insertAdjacentHTML('beforeend', '<div id="footer"><a href="/about">About</a></div>');
  } });
  assert.deepEqual(page.visible(), range(1, 10));
  for (const id of ['#sheet', '#quoted', '#composer', '#bar', '#footer', '#tabs']) {
    assert.notEqual(page.w.getComputedStyle(page.$(id)).display, 'none', id);
  }
});

test('media in posts past the end is paused, and paused again if the site starts it', t => {
  const page = open(t, 'x', '/home', units('x', 1, 11));
  const early = page.$('#p1 video');
  const late = page.$('#p11 video');
  assert.deepEqual(page.paused, [late]);
  late.dispatchEvent(new page.w.Event('play'));
  early.dispatchEvent(new page.w.Event('play'));
  assert.deepEqual(page.paused, [late, late]);
});

test('works with the filter engine on the same page', async t => {
  const { load, defaultRules, tick } = require('./harness');
  const ad = '<div class="cell"><article data-testid="tweet" id="ad"><span>Ad</span><a href="/brand/status/999">x</a></article></div>';
  const page = load({ url: 'https://x.com/home', rules: defaultRules('x', { hide_sponsored: true }),
    html: '<main><div id="list">' + units('x', 1, 5) + ad + units('x', 6, 13) + '</div></main>' });
  t.after(page.close);
  page.window.eval(source)({ platform: 'x', host: 'x.com', enabled: true, limit: 10 });
  await tick(200);
  const hidden = n => page.window.getComputedStyle(page.document.getElementById('p' + n).closest('.cell')).display === 'none';
  assert.ok(page.document.getElementById('ad').hasAttribute('data-stillfeed-hidden'));
  assert.deepEqual(range(1, 13).filter(n => !hidden(n)), range(1, 10));
});
