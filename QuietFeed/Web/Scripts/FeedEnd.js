// "A feed that ends": after N posts a listing page stops, and a calm card replaces the rest.
// Runs in its own content world as `(function (options, env) { … })(options)`. `options` is
// {platform, host, enabled, limit}. The app never passes `env`; it exists for tests only, because jsdom
// cannot make a trusted click. The page can reach neither these variables nor the message handler.
const trusted = env?.isTrusted ?? (event => event.isTrusted === true);
const EXTENSION = 10;
const MARK = 'data-qf-feed-end';
const BOX = 'data-qf-feed-end-box';
const STORE = 'qf-feed-end';
const FILTERED = '[data-stillfeed-hidden]';
const DIALOGS = 'dialog,[role="dialog"],[aria-modal="true"]';
const REDDIT_SORTS = '(?:best|hot|new|top|rising|controversial)';

// Feed units come from RoundedContent.js and rules.json; permalink shapes from PlaybackStatus.js;
// home routes from PlatformTabs. `route` returns a name for each listing page, or null anywhere else.
const site = {
  facebook: {
    posts: '[data-type="vscroller"] > [data-tracking-duration-id], [data-pagelet^="FeedUnit_"]',
    keyAttribute: 'data-tracking-duration-id',
    route: path => path === '/' || path === '/home.php' ? 'home' : null
  },
  instagram: {
    posts: 'main article',
    link: /\/(?:p|reel|tv)\/([\w-]+)/,
    route: path => path === '/' ? 'home' : null
  },
  x: {
    posts: '[data-testid="tweet"]',
    link: /\/status(?:es)?\/([\w-]+)/,
    route: path => path === '/home' ? 'home' : null
  },
  reddit: {
    posts: 'shreddit-post',
    link: /\/comments\/([\w-]+)/,
    route: path => {
      if (path === '/' || new RegExp('^/' + REDDIT_SORTS + '$').test(path)) return 'home';
      const match = new RegExp('^/r/([\\w-]+)(?:/' + REDDIT_SORTS + ')?$', 'i').exec(path);
      return match ? 'r/' + match[1].toLowerCase() : null;
    }
  },
  threads: {
    posts: '[data-pressable-container="true"]',
    link: /\/post\/([\w-]+)/,
    route: path => path === '/' ? 'home' : null
  },
  linkedin: {
    posts: '.feed-shared-update-v2',
    link: /urn:li:activity:(\d+)/,
    route: path => path === '/feed' ? 'home' : null
  }
}[options.platform];
const canonical = name => name.replace(/^(?:www|m)\./, '');
if (!site || window.__quietfeedFeedEnd || location.protocol !== 'https:' || location.port ||
    canonical(location.hostname) !== canonical(options.host)) return;

let enabled = false;
let limit = 20;
let observer = null;
let queued = false;
let route = null;
let ended = false;
let box = null;
let boxHeight = 0;
let card = null;
const marked = new Map();
const unkeyed = new WeakMap();
let unkeyedCount = 0;

// One record per listing route, so returning from a post continues the same allowance.
// counted: posts used from this visit's allowance. past: posts from earlier visits, always shown.
// Session storage also covers sites that load the post, and then the feed, as new documents.
const visits = restore();

function restore() {
  const out = new Map();
  const words = (list, cap) => Array.isArray(list) ? list.filter(k => typeof k === 'string' && k.length <= 200).slice(-cap) : [];
  try {
    for (const [name, saved] of Object.entries(JSON.parse(sessionStorage.getItem(STORE)) || {}).slice(0, 12)) {
      out.set(name, {
        counted: new Set(words(saved.counted, 100)),
        past: new Set(words(saved.past, 200)),
        extra: Number.isFinite(saved.extra) ? Math.min(100, Math.max(0, saved.extra)) : 0,
        end: typeof saved.end === 'string' ? saved.end : null
      });
    }
  } catch (_) { /* storage blocked or damaged: this document still counts */ }
  return out;
}

function save() {
  try {
    const out = {};
    for (const [name, v] of [...visits].slice(-12)) {
      out[name] = { counted: [...v.counted], past: [...v.past].slice(-200), extra: v.extra, end: v.end };
    }
    sessionStorage.setItem(STORE, JSON.stringify(out));
  } catch (_) { /* as above */ }
}

function currentRoute() {
  const path = '/' + location.pathname.split('/').filter(Boolean).join('/');
  return document.querySelector('input[type="password"]') ? null : site.route(path);
}

function topPosts() {
  return [...document.querySelectorAll(site.posts)].filter(post =>
    !post.parentElement?.closest(site.posts) && !post.closest(DIALOGS));
}

/** A post's permalink identity. Lists recycle their elements, so the element itself is only a fallback. */
function keyOf(post) {
  const own = site.keyAttribute && post.getAttribute(site.keyAttribute);
  if (own) return own.slice(0, 200);
  if (!site.link) return null;
  for (const link of post.querySelectorAll('a[href]')) {
    let url;
    try { url = new URL(link.getAttribute('href'), location.href); } catch (_) { continue; }
    if (canonical(url.hostname) !== canonical(location.hostname)) continue;
    let path;
    try { path = decodeURIComponent(url.pathname); } catch (_) { continue; }
    const match = site.link.exec(path);
    if (match) return match[1];
  }
  return null;
}

function tokenOf(post, visit) {
  const key = keyOf(post);
  const stand = unkeyed.get(post);
  if (key) {
    // The permalink rendered after the post was counted: same post, not a second one.
    if (stand) {
      unkeyed.delete(post);
      if (visit.counted.delete(stand)) visit.counted.add(key);
      if (visit.end === stand) visit.end = key;
    }
    return key;
  }
  if (stand) return stand;
  const made = 'el:' + Date.now().toString(36) + ':' + unkeyedCount++;
  unkeyed.set(post, made);
  return made;
}

function isFiltered(post) {
  if (post.closest(FILTERED)) return true;
  // Rules that are plain CSS leave no attribute. Skip posts this script itself hides.
  return !post.closest('[' + MARK + ']') && getComputedStyle(post).display === 'none';
}

/** The smallest element holding every rendered post; falls back to the last one found. */
function feedBox(posts) {
  if (posts.length > 1) {
    let node = posts[0].parentElement;
    while (node && !node.contains(posts[posts.length - 1])) node = node.parentElement;
    if (node) return node;
  }
  return box?.isConnected && box.contains(posts[0]) ? box : posts[0].parentElement;
}

/** The post with its own wrappers, such as a list cell, but never another post. */
function cellOf(post, within) {
  let node = post;
  while (node.parentElement && node.parentElement !== within && within.contains(node.parentElement) &&
         node.parentElement.querySelectorAll(site.posts).length === node.querySelectorAll(site.posts).length + (node === post ? 1 : 0)) {
    node = node.parentElement;
  }
  return node;
}

function childOf(node, within) {
  while (node.parentElement && node.parentElement !== within) node = node.parentElement;
  return node;
}

// Navigation, dialogs, composers and anything pinned to the screen are never part of the feed's tail.
function isProtected(node) {
  const kept = DIALOGS + ',nav,[role="navigation"],[role="tablist"],[role="banner"],[contenteditable="true"],textarea';
  if (node === card || node.matches('script,style,link,template') || node.matches(kept) || node.querySelector(kept)) return true;
  if (document.fullscreenElement && node.contains(document.fullscreenElement)) return true;
  return ['fixed', 'sticky'].includes(getComputedStyle(node).position);
}

// Outside the list only a spinner or loading sentinel may go: nothing a person could press.
const isLoader = node => !node.querySelector('a[href],button,input,select,[role="button"],[role="link"]') &&
  !node.matches('a[href],button,input,select,[role="button"],[role="link"]');

function pauseMedia(root) {
  if (root.matches?.('video,audio')) root.pause();
  for (const node of root.querySelectorAll('*')) {
    if (node.matches('video,audio')) node.pause();
    if (node.shadowRoot) pauseMedia(node.shadowRoot);
  }
}

function applyMarks(next) {
  for (const node of marked.keys()) {
    if (!next.has(node)) { node.removeAttribute(MARK); marked.delete(node); }
  }
  for (const [node, mode] of next) {
    if (node.getAttribute(MARK) !== mode) node.setAttribute(MARK, mode);
    if (!marked.has(node)) pauseMedia(node);
    marked.set(node, mode);
  }
}

function writeStyle() {
  let style = document.querySelector('style[' + MARK + '-style]');
  if (!style) {
    style = document.createElement('style');
    style.setAttribute(MARK + '-style', '');
    (document.head || document.documentElement).appendChild(style);
  }
  // Sites that place rows themselves measure each row. Those rows keep their size and the list is cut
  // below the last allowed one; collapsing them would make the site load page after page to fill the gap.
  const css = `[${MARK}="hide"]{display:none!important}` +
    `[${MARK}="clip"]{visibility:hidden!important;pointer-events:none!important}` +
    (boxHeight ? `[${BOX}]{height:${boxHeight}px!important;min-height:0!important;max-height:none!important;overflow:clip!important}` : '');
  if (style.textContent !== css) style.textContent = css;
}

function clear() {
  applyMarks(new Map());
  document.querySelectorAll('[' + BOX + ']').forEach(node => node.removeAttribute(BOX));
  document.querySelector('style[' + MARK + '-style]')?.remove();
  card?.remove();
  card = null;
  box = null;
  boxHeight = 0;
  ended = false;
}

function pass() {
  queued = false;
  if (!enabled || !window.document) return;
  const now = currentRoute();
  if (now !== route) { clear(); route = now; }
  if (!route) return;
  const posts = topPosts();
  if (!posts.length) return;

  if (!visits.has(route)) visits.set(route, { counted: new Set(), past: new Set(), extra: 0, end: null });
  const visit = visits.get(route);
  const before = JSON.stringify([visit.counted.size, visit.end, [...visit.counted].pop()]);
  const live = [];
  for (const post of posts) {
    const token = tokenOf(post, visit);
    // An ad can be counted for a moment before its filter runs; give that place back.
    if (isFiltered(post)) visit.counted.delete(token);
    else live.push({ post, token });
  }
  const cap = limit + visit.extra;
  let added = false;
  for (const item of live) {
    item.shown = visit.counted.has(item.token) || visit.past.has(item.token);
    if (item.shown || visit.counted.size >= cap) continue;
    visit.counted.add(item.token);
    item.shown = added = true;
  }
  ended = visit.counted.size >= cap;
  const shown = live.filter(item => item.shown);
  const last = shown[shown.length - 1];
  if (!ended) visit.end = null;
  else if (last && (added || !visit.end)) visit.end = last.token;
  if (before !== JSON.stringify([visit.counted.size, visit.end, [...visit.counted].pop()])) save();
  if (!ended) { clear(); return; }
  layOut(posts, live, last, visit);
}

function layOut(posts, live, last, visit) {
  box = feedBox(posts);
  const beyond = live.filter(item => !item.shown);
  const lastIndex = live.indexOf(last);
  const tailLoaded = beyond.some(item => live.indexOf(item) > lastIndex);
  // While scrolled up, a recycling list may not hold the final post. Leave its spacers alone then.
  const atEnd = last && (tailLoaded || last.token === visit.end);
  const anchor = atEnd ? cellOf(last.post, box) : !last && beyond.length ? cellOf(beyond[0].post, box) : null;
  const placed = getComputedStyle(childOf(posts[0], box)).position === 'absolute';
  const mode = placed ? 'clip' : 'hide';
  const next = new Map(beyond.map(item => [cellOf(item.post, box), mode]));

  if (anchor) {
    const kept = new Set(live.filter(item => item.shown).map(item => item.post));
    let outside = 0;
    for (let node = anchor; node && node !== document.body && outside < 4; node = node.parentElement) {
      if (node.matches('main,[role="main"]')) break;
      const inside = node !== box && box.contains(node);
      if (!inside) outside++;
      for (let sibling = node.nextElementSibling; sibling; sibling = sibling.nextElementSibling) {
        if (next.has(sibling) || isProtected(sibling)) continue;
        if ([...kept].some(post => sibling.contains(post))) continue;
        if (inside || isLoader(sibling)) next.set(sibling, inside ? mode : 'hide');
      }
    }
  }
  applyMarks(next);

  if (placed) {
    if (anchor) {
      const edge = atEnd ? anchor.getBoundingClientRect().bottom : anchor.getBoundingClientRect().top;
      boxHeight = Math.max(1, Math.round(edge - box.getBoundingClientRect().top));
    }
    if (boxHeight && !box.hasAttribute(BOX)) {
      document.querySelectorAll('[' + BOX + ']').forEach(node => node.removeAttribute(BOX));
      box.setAttribute(BOX, '');
    }
  }
  writeStyle();

  if (!anchor && !(placed && boxHeight)) return;
  const node = showCard(visit);
  if (placed) { if (box.nextElementSibling !== node) box.after(node); }
  else if (atEnd) { if (anchor.nextElementSibling !== node) anchor.after(node); }
  else if (anchor.previousElementSibling !== node) anchor.before(node);
}

// The page's own background decides, because a site's dark mode can differ from the system's.
function pageIsDark() {
  const rgb = /^rgb\((\d+), (\d+), (\d+)\)$/.exec(document.body ? getComputedStyle(document.body).backgroundColor : '');
  if (rgb) return 0.299 * rgb[1] + 0.587 * rgb[2] + 0.114 * rgb[3] < 128;
  return !!window.matchMedia?.('(prefers-color-scheme: dark)').matches;
}

function showCard(visit) {
  const total = Math.max(limit + visit.extra, visit.counted.size);
  const state = [total, visit.extra > 0, pageIsDark()].join();
  if (card?.dataset.state === state) return card;
  const host = document.createElement('div');
  host.setAttribute('data-qf-feed-end-card', '');
  host.dataset.state = state;
  host.style.cssText = 'display:block!important;flex:none!important;align-self:stretch!important;grid-column:1/-1;' +
    'box-sizing:border-box!important;margin:16px 12px 120px!important;width:auto!important';
  const root = host.attachShadow({ mode: 'closed' });
  const style = document.createElement('style');
  style.textContent = `
    :host { color-scheme: light; }
    section {
      --surface: radial-gradient(ellipse at 12% 0%, #dce7ff, transparent 58%), linear-gradient(128deg, #fff, #edf2ff 58%, #f4efff);
      --ink: #17144c; --soft: #414574; --edge: rgba(73,101,222,.26); --accent: #1845d9; --quiet: #fff;
      box-sizing: border-box; max-width: 560px; margin: 0 auto; padding: 28px 20px 20px; border-radius: 28px;
      background: var(--surface); color: var(--ink); text-align: center;
      font: 400 17px/1.4 -apple-system, system-ui, sans-serif;
      box-shadow: inset 0 1px 0 rgba(255,255,255,.7), inset 0 0 0 1px var(--edge), 0 8px 24px rgba(43,63,161,.16);
    }
    section[data-dark] {
      --surface: linear-gradient(128deg, #1b1f3d, #171a33 58%, #221c40);
      --ink: #f3f5ff; --soft: #c3c9ee; --edge: rgba(151,170,255,.34); --accent: #2f5cf0; --quiet: rgba(255,255,255,.08);
      box-shadow: inset 0 1px 0 rgba(255,255,255,.14), inset 0 0 0 1px var(--edge), 0 8px 24px rgba(0,0,0,.4);
    }
    h2 { margin: 0 0 6px; font-size: 22px; font-weight: 700; line-height: 1.25; }
    p { margin: 0 0 20px; color: var(--soft); }
    div { display: flex; flex-wrap: wrap; gap: 10px; }
    button {
      flex: 1 1 130px; min-height: 48px; min-width: 44px; padding: 10px 18px; border: 0; border-radius: 999px;
      font: inherit; font-weight: 600; cursor: pointer; -webkit-tap-highlight-color: transparent;
      background: var(--quiet); color: var(--ink); box-shadow: inset 0 0 0 1px var(--edge);
    }
    button.done { background: var(--accent); color: #fff; }
    button:active { opacity: .8; }
    button:focus-visible { outline: 3px solid var(--accent); outline-offset: 3px; }
    @media (prefers-reduced-motion: no-preference) {
      section { animation: settle .35s ease-out; }
      @keyframes settle { from { opacity: 0; transform: translateY(8px); } }
    }
    @media (prefers-contrast: more), (forced-colors: active) {
      section, button { box-shadow: inset 0 0 0 2px currentColor; }
    }`;
  const section = document.createElement('section');
  section.setAttribute('role', 'region');
  section.setAttribute('aria-label', 'End of feed');
  section.toggleAttribute('data-dark', pageIsDark());
  const title = document.createElement('h2');
  title.textContent = 'You\u2019ve reached the end';
  const text = document.createElement('p');
  text.textContent = 'That was ' + total + ' posts. Everything else can wait.';
  const buttons = document.createElement('div');
  buttons.append(button('Done', 'done', finish));
  if (!visit.extra) buttons.append(button(EXTENSION + ' more', 'more', () => extend(visit)));
  section.append(title, text, buttons);
  root.append(style, section);
  card?.remove();
  card = host;
  return host;
}

function button(label, name, action) {
  const node = document.createElement('button');
  node.type = 'button';
  node.className = name;
  node.textContent = label;
  node.addEventListener('click', event => {
    event.stopPropagation();
    if (trusted(event)) action();
  });
  return node;
}

function finish() {
  try { window.webkit.messageHandlers.qfFeedEnd.postMessage({ type: 'done' }); } catch (_) { /* no bridge */ }
}

function extend(visit) {
  if (visit.extra) return;
  // Measured from what was shown, so ten more is ten even if the number in Settings went down.
  visit.extra = Math.max(visit.counted.size, limit) - limit + EXTENSION;
  save();
  pass();
}

function schedule() {
  if (queued || !enabled || !window.document) return;
  queued = true;
  // Before the next paint, so posts past the end never flash. Hidden pages have no frames.
  if (document.hidden || !window.requestAnimationFrame) setTimeout(pass, 0);
  else window.requestAnimationFrame(pass);
}

const onPlay = event => { if (ended && event.target.closest?.('[' + MARK + ']')) event.target.pause?.(); };
const onScroll = () => { if (ended && boxHeight) schedule(); };
const onVisibility = () => { queued = false; schedule(); };
const windowEvents = ['popstate', 'hashchange', 'pageshow', 'resize'];

function start() {
  if (observer) return;
  // Route changes are seen here too, without wrapping the site's history functions.
  observer = new MutationObserver(records => {
    if (records.some(record => record.type === 'attributes' ||
        [...record.addedNodes, ...record.removedNodes].some(node => node.nodeType === 1 && node !== card))) schedule();
  });
  observer.observe(document.documentElement, {
    childList: true, subtree: true, attributes: true,
    attributeFilter: ['href', 'data-stillfeed-hidden', 'data-tracking-duration-id']
  });
  windowEvents.forEach(name => window.addEventListener(name, schedule));
  window.addEventListener('scroll', onScroll, { capture: true, passive: true });
  document.addEventListener('play', onPlay, true);
  document.addEventListener('visibilitychange', onVisibility);
}

function stop() {
  observer?.disconnect();
  observer = null;
  windowEvents.forEach(name => window.removeEventListener(name, schedule));
  window.removeEventListener('scroll', onScroll, { capture: true });
  document.removeEventListener('play', onPlay, true);
  document.removeEventListener('visibilitychange', onVisibility);
  clear();
}

window.__quietfeedFeedEnd = {
  /** A changed setting, applied to the open page. */
  configure(value) {
    limit = [10, 20, 30, 50].includes(value?.limit) ? value.limit : 20;
    enabled = value?.enabled === true;
    if (enabled) { start(); pass(); } else stop();
  },
  /** The person closed the platform and opened it again: a new allowance, after what they already saw. */
  newVisit() {
    for (const visit of visits.values()) {
      for (const token of visit.counted) visit.past.add(token);
      visit.counted.clear();
      visit.extra = 0;
      visit.end = null;
    }
    save();
    pass();
  }
};
window.__quietfeedFeedEnd.configure(options);
