const test = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const { adapterSource, layoutViolations } = require('./skin-rules');

// The YouTube skin lives in WebModel.swift as a Swift multi-line string; the test reads the shipped script.
const { source: SOURCE, version: VERSION } = adapterSource('youTubeStyleSource', 'youTubeStyleVersion');

function open(url) {
  const dom = new JSDOM('<!doctype html><html><head></head><body><main>page</main></body></html>', {
    url, runScripts: 'outside-only'
  });
  dom.window.eval(SOURCE);
  return dom;
}
const styles = dom => dom.window.document.querySelectorAll('#qf-youtube-style');
const css = dom => styles(dom)[0].textContent;

test('every YouTube page gets one versioned skin, not only feed and watch', () => {
  for (const url of ['https://m.youtube.com/', 'https://m.youtube.com/watch?v=abc', 'https://www.youtube.com/results?search_query=x',
    'https://m.youtube.com/feed/subscriptions', 'https://m.youtube.com/channel/UC123', 'https://m.youtube.com/shorts/abc',
    'https://m.youtube.com/playlist?list=WL', 'https://m.youtube.com/feed/library']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 1, url);
    assert.equal(styles(dom)[0].getAttribute('data-version'), VERSION);
    dom.window.close();
  }
});

test('sign-in, account, and consent pages keep YouTube\'s own appearance', () => {
  for (const url of ['https://accounts.google.com/ServiceLogin', 'https://m.youtube.com/signin?next=/',
    'https://consent.youtube.com/m?continue=x', 'https://m.youtube.com/accounts/logout']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

test('other hosts never receive the YouTube skin', () => {
  for (const url of ['https://music.youtube.com/', 'https://example.com/watch', 'https://youtube.example.org/']) {
    const dom = open(url);
    assert.equal(styles(dom).length, 0, url);
    dom.window.close();
  }
});

// QF-OBSIDIAN-SKIN-003 allows exactly these layout changes; everything else stays YouTube's.
const feedCard = 'body:not([faux-fullscreen="true"]) :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media)';
const menu = feedCard + ' :is(.yt-lockup-metadata-view-model__menu-button,.ytLockupMetadataViewModelMenuButton,.media-item-menu)';
const ALLOWED_LAYOUT = {
  [feedCard + ' :is(.yt-lockup-view-model__content-image,.ytThumbnailViewModelHost):not(:fullscreen):not(:has(:fullscreen))']: ['overflow', 'max-width'],
  [feedCard + ' .yt-lockup-view-model__metadata']: ['padding', 'margin'],
  [feedCard + ' :is(.yt-lockup-metadata-view-model__text-container,.ytLockupMetadataViewModelTextContainer,.media-item-metadata,:where(#meta))']: ['min-width'],
  [feedCard + ' :is(.yt-lockup-metadata-view-model__title,.ytLockupMetadataViewModelTitle,.media-item-headline,:where(#video-title))']: ['overflow-wrap'],
  [feedCard + ' :is(.yt-content-metadata-view-model__metadata-row,.ytContentMetadataViewModelMetadataRow,.media-item-byline,:where(#metadata-line))']: ['overflow-wrap'],
  [menu]: ['flex-shrink'],
  [menu + ' :is(button,[role="button"]):not([role="dialog"] *)']: ['min-width', 'min-height'],
  ':is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2,ytd-reel-item-renderer):active': ['scale'],
  ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media):active:not(:has(ytm-media-item,button:active,:fullscreen))': ['scale'],
  'ytm-reel-shelf-renderer .reel-shelf-items:has(> :is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2))': ['display','flex-wrap','overflow-x'],
  'ytm-reel-shelf-renderer .reel-shelf-items > :is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2)': ['flex'],
  'ytm-reel-shelf-renderer:has(.reel-shelf-items:empty):not(:has([aria-busy="true"],ytm-continuation-item-renderer))': ['display'],
  'ytm-pivot-bar-renderer': ['display'],
  // QF-UNIFIED-HEADER-010: QuietFeed's capsule is the only header row. The bar is hidden, and the space
  // the page kept for it (ytm-app padding, the sticky chip bar and watch player offsets) is closed.
  'ytm-mobile-topbar-renderer': ['display'],
  'ytm-app': ['padding-top'],
  'ytm-feed-filter-chip-bar-renderer, .chip-bar': ['top'],
  '.sticky-player #player-container-id, .sticky-player .player-container': ['top'],
  'ytm-rich-item-renderer, ytm-media-item': ['margin', 'max-width'],
  'ytm-rich-item-renderer ytm-media-item': ['margin', 'max-width'],
  'ytm-rich-item-renderer, ytm-media-item:not(ytm-rich-item-renderer *), ytd-rich-grid-media': ['padding-bottom'],
  'ytm-rich-item-renderer :is(yt-lockup-view-model,.ytLockupViewModelHost,ytm-media-item)': ['max-width', 'padding-bottom', 'margin-bottom'],
  ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail)': ['overflow', 'max-width', 'margin-bottom'],
  ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytLockupViewModelMetadata,.media-item-info,.media-item-metadata,:where(#details))': ['padding', 'margin', 'min-height'],
  ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytLockupMetadataViewModelHost,.ytLockupMetadataViewModelTextContainer,.media-item-info .media-item-metadata,.ytLockupMetadataViewModelAvatar,.ytLockupMetadataViewModelMenuButton)': ['margin', 'padding', 'min-height'],
  ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytLockupMetadataViewModelMenuButton,.media-item-menu)': ['margin-inline-start'],
  'yt-thumbnail-badge-view-model [class*="BadgeShape"], ytm-thumbnail-overlay-time-status-renderer': ['padding'],
  ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytProgressBarLineProgressBarPlayed,.ytp-play-progress,.thumbnail-overlay-resume-playback-progress)': ['max-height'],
  'body[faux-fullscreen="true"] :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media), :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media):fullscreen, :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media):has(:fullscreen)': ['margin', 'max-width'],
  'body[faux-fullscreen="true"] :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail), :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail):is(:fullscreen,:has(:fullscreen))': ['overflow'],
};

test('layout changes are limited to the allowlist', () => {
  const dom = open('https://m.youtube.com/');
  assert.deepEqual(layoutViolations(css(dom), ALLOWED_LAYOUT), []);
  dom.window.close();
});

test('QuietFeed\'s capsule and bottom bar replace the provider\'s bars, with no gap left behind', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytm-pivot-bar-renderer \{ display: none !important; \}/);
  // The bar's ⋮ and avatar are pressed from the capsule's page actions; their sheets are YouTube's own.
  assert.match(sheet, /ytm-mobile-topbar-renderer \{ display: none !important; \}/);
  assert.match(sheet, /ytm-app \{ padding-top: 0 !important; \}/);
  // Only the bar goes: chips, search results, and sign-in are untouched.
  assert.doesNotMatch(sheet, /chip[^{]*\{[^}]*display: none/);
  dom.window.close();
});

test('chips are glass pills and the selected chip uses the Sapphire gradient', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /\.ytChipShapeChip \{ background: var\(--qf-chip\)[^}]*border: 1px solid var\(--qf-border\)[^}]*border-radius: var\(--qf-radius-pill\)/);
  assert.match(sheet, /\.ytChipShapeChip\.ytChipShapeActive \{ background: var\(--qf-selected-chip\) !important; color: var\(--qf-selected-chip-text\)/);
  dom.window.close();
});

test('feed cards are inset 12pt with continuous top corners; video fit is untouched', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /ytm-rich-item-renderer, ytm-media-item \{ margin: 0 12px 13px !important; max-width: calc\(100% - 24px\) !important; \}/);
  assert.match(sheet, /yt-thumbnail-view-model[^{]*\{ border-radius: 22px 22px 0 0/);
  assert.doesNotMatch(sheet, /object-fit|aspect-ratio/);
  dom.window.close();
});

test('YouTube\'s theme variables map to the shared Obsidian Glass tokens; no colours are invented', () => {
  const dom = open('https://m.youtube.com/');
  const sheet = css(dom);
  assert.match(sheet, /--yt-spec-base-background: var\(--qf-bg\) !important/);
  assert.match(sheet, /--yt-spec-text-primary: var\(--qf-text\) !important/);
  assert.match(sheet, /--yt-spec-call-to-action: var\(--qf-cyan\) !important/);
  assert.doesNotMatch(sheet, /#[0-9a-f]{3,8}\b/i, 'colours come from --qf-* tokens');
  dom.window.close();
});

test('the player keeps its video untouched; only progress, popovers, and its top offset change', () => {
  const dom = open('https://m.youtube.com/watch?v=abc');
  const sheet = css(dom);
  assert.match(sheet, /\.ytp-play-progress[^{]*\{ background: var\(--qf-feed-accent\)/);
  assert.doesNotMatch(sheet, /(^|[\s,])video[\s,{]/m, 'the video element is never styled');
  // The sticky player sat below the hidden bar; only its top moves, never its size or fit.
  const player = sheet.split('\n').filter(line => line.includes('#player-container'));
  assert.deepEqual(player, ['.sticky-player #player-container-id, .sticky-player .player-container { top: 0 !important; }']);
  dom.window.close();
});

test('in-app navigation removes the skin on sign-in and restores it on return', () => {
  const dom = open('https://m.youtube.com/watch?v=abc');
  dom.window.history.pushState({}, '', '/signin');
  assert.equal(styles(dom).length, 0);
  dom.window.history.pushState({}, '', '/feed/subscriptions');
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

test('evaluating the skin again does not duplicate the style or the listeners', () => {
  const dom = open('https://m.youtube.com/');
  dom.window.eval(SOURCE);
  dom.window.eval(SOURCE);
  assert.equal(styles(dom).length, 1);
  dom.window.close();
});

test('an older style version is replaced in place', () => {
  const dom = new JSDOM('<!doctype html><html><head><style id="qf-youtube-style" data-version="3">old</style></head><body></body></html>', {
    url: 'https://m.youtube.com/', runScripts: 'outside-only'
  });
  dom.window.eval(SOURCE);
  assert.equal(styles(dom).length, 1);
  assert.equal(styles(dom)[0].getAttribute('data-version'), VERSION);
  assert.notEqual(css(dom), 'old');
  dom.window.close();
});

// ytm-bottom-sheet-renderer also wraps each result's ⋮ button (captured on the simulator), so the skin
// styles only the open sheet's container; styling the wrapper drew a bubble behind every ⋮.
test('the inline ⋮ wrapper is never styled as a sheet', () => {
  const dom = open('https://m.youtube.com/results?search_query=x');
  assert.doesNotMatch(css(dom), /ytm-bottom-sheet-renderer[^{]*\{/);
  assert.match(css(dom), /\.ytSpecBottomSheetLayoutContainer \{ background: var\(--qf-sheet\)/);
  dom.window.close();
});

// Watch page: the pinned chips row kept YouTube's offset for its hidden 48px bar, leaving a gap under the player
// where related videos showed through. It is pinned at the player's bottom edge instead.
function watch(chipTop, url = 'https://m.youtube.com/watch?v=abc', videoBottom = 0) {
  const dom = new JSDOM(`<!doctype html><html><head></head><body>
    <div class="player-container"><div id="movie_player"><video></video></div></div>
    <div id="row" style="position: sticky; top: ${chipTop}px"><div><button class="ytChipShapeChip">Related</button></div></div>
    <div id="other" style="position: sticky; top: 400px"><p>not a chip row</p></div>
  </body></html>`, { url, runScripts: 'outside-only' });
  const w = dom.window;
  w.Element.prototype.getBoundingClientRect = function () {
    if (this.classList.contains('player-container')) return { top: 0, bottom: 247, height: 247 };
    if (this.tagName === 'VIDEO' && videoBottom) return { top: 0, bottom: videoBottom, height: videoBottom };
    return { top: 0, bottom: 0, height: 0 };
  };
  w.eval(SOURCE);
  return dom;
}

test('the watch page chips row is pinned at the player bottom, closing the gap', () => {
  const dom = watch(295);
  const row = dom.window.document.getElementById('row');
  assert.equal(row.style.top, '247px');
  assert.equal(row.style.getPropertyPriority('top'), 'important');
  assert.equal(dom.window.document.getElementById('other').style.top, '400px', 'rows without chips are untouched');
  dom.window.close();
});

test('a tall video taller than the player container keeps the row below it, never over its controls', () => {
  const dom = watch(410, 'https://m.youtube.com/watch?v=abc', 362);
  assert.equal(dom.window.document.getElementById('row').style.top, '362px');
  dom.window.close();
});

test('rows already at or above the player edge, and other pages, are left alone', () => {
  let dom = watch(247);
  assert.equal(dom.window.document.getElementById('row').hasAttribute('data-quietfeed-under-player'), false);
  dom.window.close();
  dom = watch(295, 'https://m.youtube.com/');
  assert.equal(dom.window.document.getElementById('row').style.top, '295px');
  dom.window.close();
});

test('feed styles follow same-document navigation and leave watch and search alone', t => {
  const dom = open('https://m.youtube.com/');
  const w = dom.window;
  t.after(() => w.close());
  const sheet = styles(dom)[0];
  for (const [route, feed] of [['/', true], ['/watch?v=abc', false], ['/results?search_query=x', false],
    ['/feed/subscriptions', true], ['/shorts/abc', false], ['/?app=m', true]]) {
    w.history.replaceState({}, '', route);
    assert.equal(styles(dom).length, 1);
    assert.equal(styles(dom)[0], sheet);
    assert.equal(css(dom).includes(feedCard), feed, route);
    assert.deepEqual(layoutViolations(css(dom), ALLOWED_LAYOUT), []);
  }
});

for (const [variant, title, text, menuClass] of [
  ['modern', 'yt-lockup-metadata-view-model__title', 'yt-lockup-metadata-view-model__text-container', 'yt-lockup-metadata-view-model__menu-button'],
  ['mobile', 'ytLockupMetadataViewModelTitle', 'ytLockupMetadataViewModelTextContainer', 'ytLockupMetadataViewModelMenuButton'],
  ['legacy', 'media-item-headline', 'media-item-metadata', 'media-item-menu']
]) {
  test(variant + ' feed keeps long titles flexible and the original menu tappable', t => {
    const dom = open('https://m.youtube.com/');
    const w = dom.window;
    t.after(() => w.close());
    const main = w.document.querySelector('main');
    main.innerHTML = '<ytm-rich-item-renderer><div class="' + text + '"><a class="' + title +
      '" href="/watch?v=abc">LongUnbrokenTitle</a></div><div class="' + menuClass +
      '"><button>More</button><div role="dialog"><button>Close</button></div></div></ytm-rich-item-renderer>';
    const style = selector => w.getComputedStyle(main.querySelector(selector));
    assert.equal(style('a').overflowWrap, 'anywhere');
    assert.match(style('.' + text).minWidth, /^0(px)?$/);
    assert.equal(style('button').minWidth, '44px');
    assert.equal(style('button').minHeight, '44px');
    assert.notEqual(style('[role="dialog"] button').minWidth, '44px');
    let taps = 0;
    main.querySelector('button').onclick = () => taps++;
    w.history.pushState({}, '', '/watch?v=abc');
    assert.notEqual(style('button').minHeight, '44px');
    w.history.pushState({}, '', '/');
    main.querySelector('button').click();
    assert.equal(taps, 1);
    assert.equal(main.querySelector('a').getAttribute('href'), '/watch?v=abc');
    w.document.body.setAttribute('faux-fullscreen', 'true');
    assert.notEqual(style('button').minHeight, '44px');
  });
}

test('RTL subscription cards preserve duration, progress, channel links and menu order', t => {
  const dom = open('https://m.youtube.com/feed/subscriptions');
  const w = dom.window;
  t.after(() => w.close());
  const main = w.document.querySelector('main');
  main.dir = 'rtl';
  main.innerHTML = '<ytm-rich-item-renderer><div class="yt-lockup-view-model__content-image">' +
    '<span class="yt-badge-shape__text">12:03</span><div class="thumbnail-overlay-resume-playback-progress" style="width:37%"></div></div>' +
    '<div class="yt-lockup-view-model__metadata"><a class="yt-lockup-metadata-view-model__avatar" href="/@creator"><img></a>' +
    '<h3 class="yt-lockup-metadata-view-model__title">فيديو</h3><div class="yt-lockup-metadata-view-model__menu-button"><button>⋮</button></div></div></ytm-rich-item-renderer>';
  const before = main.innerHTML;
  const style = selector => w.getComputedStyle(main.querySelector(selector));
  assert.equal(style('img').borderRadius, '50%');
  assert.equal(style('span').fontVariantNumeric, 'tabular-nums');
  assert.equal(style('.thumbnail-overlay-resume-playback-progress').width, '37%');
  assert.equal(style('.yt-lockup-view-model__metadata').padding, '10px 12px 12px');
  assert.equal(style('button').minWidth, '44px');
  assert.match(css(dom), /@media \(max-width: 360px\)[^\n]*column-gap: 6px/);
  assert.match(css(dom), /@media \(prefers-contrast: more\)[^\n]*var\(--qf-text\)/);
  w.eval(SOURCE);
  assert.equal(main.innerHTML, before);
});

test('newly loaded cards keep their source, actions and a single outer surface', t => {
  const dom = open('https://m.youtube.com/');
  t.after(() => dom.window.close());
  const w = dom.window;
  const generic = require('./bundled-script').bundledScript('RoundedContent');
  w.eval('(function(options){' + generic + '})')({ id: 'youtube', host: 'youtube.com' });
  w.document.querySelector('main').innerHTML =
    '<ytm-rich-item-renderer><ytm-media-item><yt-thumbnail-view-model><img src="/original.jpg"></yt-thumbnail-view-model><button>Menu</button></ytm-media-item></ytm-rich-item-renderer>';
  const card = w.document.querySelector('ytm-rich-item-renderer');
  assert.equal(w.getComputedStyle(card).borderRadius, '22px');
  assert.equal(w.getComputedStyle(card.querySelector('yt-thumbnail-view-model')).boxShadow, 'none');
  assert.equal(card.querySelector('img').getAttribute('src'), '/original.jpg');
  assert.equal(card.querySelector('button').textContent, 'Menu');
  assert.match(css(dom), /scroll-snap-type: x proximity/);
});

test('thumbnail, inline preview and restored thumbnail share one top edge', t => {
  const dom = open('https://m.youtube.com/');
  const w = dom.window;
  t.after(() => w.close());
  const main = w.document.querySelector('main');
  main.innerHTML = '<ytm-rich-item-renderer><div class="ytLockupViewModelContentImage"></div><div class="ytLockupViewModelMetadata"><div class="ytLockupMetadataViewModelHost"><button>Menu</button></div></div></ytm-rich-item-renderer>';
  const style = selector => w.getComputedStyle(main.querySelector(selector));
  const media = main.querySelector('.ytLockupViewModelContentImage');
  for (const name of ['yt-thumbnail-view-model', 'ytm-video-preview', 'yt-thumbnail-view-model']) {
    media.innerHTML = '<' + name + '><button>CC</button></' + name + '>';
    assert.equal(style(name).borderRadius, '22px 22px 0 0');
    assert.equal(style(name).overflow, 'hidden');
    assert.equal(style('.ytLockupViewModelMetadata').padding, '10px 12px 12px');
    assert.equal(style('.ytLockupMetadataViewModelHost').padding, '0px');
  }
  assert.match(css(dom), /body\[faux-fullscreen="true"\][^{}]*:fullscreen[^{}]*\{[^}]*overflow: visible/);
  assert.match(css(dom), /prefers-reduced-motion: no-preference/);
});

test('related video thumbnails do not reintroduce lower rounded edges or a colored seam', t => {
  const dom = open('https://m.youtube.com/watch?v=abc');
  t.after(() => dom.window.close());
  const w = dom.window;
  w.document.querySelector('main').innerHTML = '<ytm-media-item><div class="media-item-thumbnail-container"></div></ytm-media-item>';
  const style = w.getComputedStyle(w.document.querySelector('.media-item-thumbnail-container'));
  assert.equal(style.borderRadius, '22px 22px 0 0');
  assert.equal(style.backgroundColor, 'rgba(0, 0, 0, 0)');
  assert.equal(style.marginBottom, '0px');
});
