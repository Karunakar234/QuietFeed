// Facebook's app-style chrome (QuietFeed's header and footer replace Facebook's own top bar and tab strip).
// Swift sets window.__quietfeedFacebookOptions = { destinations, replaceHeader, footer, promotion } just before
// this file. Reports only destination IDs, unread counts Facebook itself shows in its tab labels, and whether
// its composer exists (with the avatar's CDN address). No post, name or message text leaves the page.
(function () {
  const hosts = ['facebook.com', 'm.facebook.com', 'www.facebook.com'];
  const options = window.__quietfeedFacebookOptions || {};
  delete window.__quietfeedFacebookOptions;
  if (location.protocol !== 'https:' || !hosts.includes(location.hostname) || window.__quietfeedFacebook) return;
  const destinations = Array.isArray(options.destinations) ? options.destinations : [];
  const navMarker = 'data-quietfeed-facebook-navigation';
  const promoMarker = 'data-quietfeed-facebook-promotion';
  const headerMarker = 'data-quietfeed-facebook-header';
  const tabsMarker = 'data-quietfeed-facebook-tabs';
  const composerMarker = 'data-quietfeed-facebook-composer';
  const destinationControls = 'a[href], button, [role="button"], [role="tab"]';
  let footerEnabled = false;
  let hidePromotion = false;
  let replaceHeader = options.replaceHeader !== false;
  let searchSession = null;
  let searchTimer;
  let header;
  let searchControl;
  let tabs;
  let composer;
  let composerControl;
  let photoControl;
  let launchTimes = new WeakMap();
  const launchDebounceMS = 450;
  let lastComposerReport;
  let row;
  let links = new Map();
  let pending = false;
  let lastReport;
  let reportedRoute;
  const style = document.createElement('style');
  style.textContent = `[${navMarker}], [${promoMarker}], [${headerMarker}], [${tabsMarker}], [${composerMarker}] { display: none !important; }`;
  // Style semantic content only. Never clip media, hide controls or override the site's text colours.
  const surface = 'data-quietfeed-social-surface';
  // Match Facebook's own controls so recycled posts retain their handlers and state.
  // Home and Groups share the reference design's post cards.
  const feed = ':is([data-quietfeed-social-surface="feed"],[data-quietfeed-social-surface="groups"])';
  // Set only while Facebook's own Dark mode is on (see pageTone), so dark surfaces never sit behind
  // Facebook's dark light-mode text.
  const toneMarker = 'data-quietfeed-facebook-tone';
  const dark = `[${toneMarker}="dark"]`;
  const outsideSheets = ':not(dialog *,[role="dialog"] *,[aria-modal="true"] *)';
  const topLevel = ':not(article *,[role="article"] *)' + outsideSheets;
  const card = `${feed} :is(main,[role="main"],[role="feed"]) :is(article,[role="article"])${topLevel}`;
  const story = `${feed} :is(main,[role="main"],[role="feed"],[aria-label="Stories"]) ` +
    `:is(a[href^="/stories/"],[aria-label="Stories"] a[href],[aria-label="Stories"] [role="button"],[aria-label="Stories"] button)${topLevel}:not([role="menu"] *,nav *)`;
  const action = `${card} :is(button,[role="button"])` +
    `:is([aria-label="Like"],[aria-label="Unlike"],[aria-label="Comment"],[aria-label="Share"])${outsideSheets}` +
    ':not(article article *,article [role="article"] *,[role="article"] article *,[role="article"] [role="article"] *,[role="menu"] *,[role="listitem"] *)';
  // Facebook's live mobile feed has no article, feed or main roles (iPhone 17 simulator, 2026-12-18). Each
  // post is a [data-tracking-duration-id] unit directly inside its vertical list (data-type="vscroller"),
  // laid out as relatively positioned flex items with inline widths. Cards therefore keep their full width
  // (side margins would overflow) and only gain vertical spacing, corners and a dark surface.
  const liveCard = `${feed} [data-type="vscroller"] > [data-tracking-duration-id]${outsideSheets}`;
  const liveAction = `${liveCard} :is(button,[role="button"])` +
    `:is([aria-label="Like"],[aria-label="Unlike"],[aria-label="Comment"],[aria-label="Share"]):not([role="menu"] *)`;
  const storyMarker = 'data-quietfeed-story';
  const composerPill = `${feed} [role="button"]:is([aria-label^="What's on your mind"],[aria-label^="What’s on your mind"])${outsideSheets}`;
  const market = '[data-quietfeed-social-surface="marketplace"] :is(main,[role="main"])';
  const listing = `${market} :is(a[href^="/marketplace/item/"],a[href^="https://www.facebook.com/marketplace/item/"],a[href^="https://m.facebook.com/marketplace/item/"])${outsideSheets}`;
  const filter = `${market} :is([aria-label="Filters"],[aria-label="Marketplace filters"]) :is(button,[role="button"])[aria-pressed]${outsideSheets}`;
  const savedCard = `:is([data-quietfeed-social-surface="menu"],[data-quietfeed-social-surface="saved"]) ` +
    `:is(main,[role="main"]) :is(a[href="/saved"],a[href^="/saved/"],a[href^="/saved?"])${topLevel}`;
  // Pages and Events lists: the outer card only. Follow, Like, Going, Interested and calendar
  // controls inside keep Facebook's own styling and handlers. Event IDs are numeric.
  const pageItem = '[data-quietfeed-social-surface="pages"] :is(main,[role="main"]) :is([role="listitem"],article,[role="article"])' +
    ':not([role="listitem"] *,article *,[role="article"] *,[role="menu"] *)' + outsideSheets;
  const eventLinks = ['', 'https://www.facebook.com', 'https://m.facebook.com'].flatMap(origin =>
    [...'123456789'].map(digit => `[data-quietfeed-social-surface="events"] :is(main,[role="main"]) ` +
      `a[href^="${origin}/events/${digit}"]:not([role="menu"] *)${outsideSheets}`));
  const eventCard = (suffix = '') => eventLinks.map(link => link + suffix).join(',\n    ');
  style.textContent += `
    ${liveCard} {
      margin-block: 6px !important;
      border-radius: 18px !important;
      outline: 1px solid var(--qf-border,rgba(85,157,180,.24));
      outline-offset: -1px;
    }
    ${liveCard.replace(feed, feed + dark)} {
      background-color: #171E27 !important;
      outline-color: rgba(255,255,255,.1);
    }
    ${liveAction} {
      min-height: 44px;
      border-radius: 12px !important;
    }
    ${liveAction}[aria-pressed="true"], ${liveAction}[aria-label="Unlike"] {
      box-shadow: inset 0 0 0 1px rgba(10,186,204,.45);
    }
    /* Outlines paint above the tile's own image, where an inset shadow would be covered. */
    ${feed} [${storyMarker}] {
      border-radius: 16px !important;
      overflow: hidden !important;
      outline: 1px solid rgba(255,255,255,.1);
      outline-offset: -1px;
    }
    ${feed} [${storyMarker}="unseen"] {
      outline: 2px solid var(--qf-cyan,#20E6F2) !important;
      outline-offset: -2px;
    }
    /* Facebook positions the tile's picture above its own box; a ring layer sits above that picture.
       Only tiles that are already positioned get it, so no tile's layout changes. */
    ${feed} [${storyMarker}="unseen"][${storyMarker}-positioned]::after {
      content: '';
      position: absolute;
      inset: 0;
      border: 2px solid var(--qf-cyan,#20E6F2);
      border-radius: 16px;
      pointer-events: none;
      z-index: 1;
    }
    ${feed} [${storyMarker}]:active {
      outline: 2px solid var(--qf-cyan,#0abacc);
      outline-offset: -2px;
    }
    ${composerPill},
    :is(header,[role="banner"],[role="search"],form[action^="/search"]) input:is([type="search"],[role="searchbox"],[aria-label="Search Facebook" i]):not([role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
    }
    ${feed} :is([role="search"],form[action^="/search"]) input:is([type="search"],[role="searchbox"],[aria-label="Search Facebook" i]):not([role="dialog"] *,[type="password"]) {
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
      background-clip: padding-box;
    }
    ${composerPill.replace(feed, feed + dark)} {
      background-color: rgba(255,255,255,.06) !important;
      box-shadow: inset 0 0 0 1px rgba(255,255,255,.1);
    }
    ${pageItem} {
      margin-block: 8px !important;
      border-radius: 16px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24), 0 3px 10px rgba(5,16,30,.10);
      scroll-margin-block: 12px;
    }
    ${eventCard()} {
      border-radius: 16px !important;
      box-shadow: 0 4px 12px rgba(5,16,30,.14), inset 0 0 0 1px rgba(128,165,185,.22);
      scroll-margin-block: 12px;
    }
    ${eventCard(' > img')} { border-radius: 14px; }
    ${eventCard(':active')} {
      box-shadow: inset 0 0 0 2px var(--qf-cyan,#0abacc);
    }`;
  style.textContent += `
    ${savedCard} {
      border-radius: 16px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24), 0 3px 10px rgba(5,16,30,.10);
      scroll-margin-block: 12px;
    }
    ${savedCard}:active, ${savedCard}[aria-current="page"] {
      box-shadow: inset 0 0 0 2px var(--qf-cyan,#0abacc);
    }
    ${listing} {
      border-radius: 16px !important;
      box-shadow: 0 4px 12px rgba(5,16,30,.14), inset 0 0 0 1px rgba(128,165,185,.22);
      scroll-margin-block: 12px;
    }
    ${listing} > img { border-radius: 14px; }
    ${filter} {
      min-height: 44px;
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.3);
    }
    ${filter}[aria-pressed="true"], ${listing}:active {
      box-shadow: inset 0 0 0 2px var(--qf-cyan,#0abacc);
    }
    ${card} {
      margin-block: 12px !important;
      border-radius: 18px !important;
      outline: 1px solid var(--qf-border,rgba(85,157,180,.24));
      outline-offset: -1px;
      box-shadow: 0 5px 16px rgba(5,16,30,.14);
    }
    html${dark}[${surface}], html${dark}[${surface}] body {
      background-color: #090F16 !important;
    }
    ${card.replace(feed, feed + dark)} {
      background-color: #171E27 !important;
      outline-color: rgba(255,255,255,.1);
    }
    ${story} {
      border-radius: 16px !important;
      box-shadow: 0 3px 10px rgba(5,16,30,.18), inset 0 0 0 1px rgba(120,208,226,.22);
      scroll-margin-inline: 12px;
    }
    ${story} > img:only-child { border-radius: inherit; }
    ${feed} [${storyMarker}] :is(img,video):not([class*="avatar" i], [class*="avatar" i] *, [alt*="profile picture" i], [style*="50%"]) {
      border-radius: 16px;
    }
    ${action} {
      min-height: 44px;
      border-radius: 12px !important;
      background-color: transparent;
      box-shadow: none;
    }
    ${action}[aria-pressed="true"], ${action}[aria-label="Unlike"] {
      background-color: rgba(10,186,204,.12);
      box-shadow: inset 0 0 0 1px rgba(10,186,204,.45);
    }
    ${action}:active, ${story}:active {
      box-shadow: inset 0 0 0 2px var(--qf-cyan,#0abacc);
    }
    [data-quietfeed-social-surface] [role="tablist"]:not([role="dialog"] *,[aria-modal="true"] *) [role="tab"][aria-selected="true"] {
      border-radius: 16px;
      box-shadow: inset 0 -3px var(--qf-cyan,#0abacc);
    }
    [data-quietfeed-social-surface] :is(main,[role="main"]) :is(a,button,[role="button"]):focus-visible {
      outline: 3px solid var(--qf-cyan,#0abacc) !important;
      outline-offset: 2px;
    }`;
  document.head.appendChild(style);

  function marketplaceBrowse() {
    return /^\/marketplace(?:\/(?:search|category)(?:\/.*)?|\/)?$/.test(location.pathname) &&
      !new URLSearchParams(location.search).has('item_id');
  }

  // Event lists (/events, /events/calendar, ...) but not an individual event (/events/123 or ?event_id=).
  function eventsList() {
    return /^\/events(?:\/(?!\d+\/?$)[^/]+)?\/?$/.test(location.pathname) &&
      !new URLSearchParams(location.search).has('event_id');
  }

  // Facebook's mobile site declares its theme on its screen container (data-theme-color="#242526" in Dark
  // mode, iPhone 17 simulator 2026-12-18); its body keeps black text either way. Other layouts fall back to
  // the body's text colour. QuietFeed never changes either value, so the reading cannot feed back.
  function pageTone() {
    const theme = document.querySelector('[data-theme-color]')?.getAttribute('data-theme-color')?.trim() || '';
    const hex = theme.match(/^#([\da-f]{2})([\da-f]{2})([\da-f]{2})$/i);
    if (hex) {
      const [r, g, b] = hex.slice(1).map(part => parseInt(part, 16));
      return 0.2126 * r + 0.7152 * g + 0.0722 * b < 96 ? 'dark' : 'light';
    }
    const match = getComputedStyle(document.body || document.documentElement).color.match(/(\d+(?:\.\d+)?)/g);
    if (!match || match.length < 3) return '';
    const [r, g, b] = match.map(Number);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b > 160 ? 'dark' : 'light';
  }

  // Story tiles are role="button" tiles labelled "View <name>'s story. 1 unseen story". Only the label's
  // shape is checked; names are never read or reported. Sibling tiles in the same row (Create story) share
  // the card shape. Unseen state comes from Facebook's own label.
  const storyLabel = /^view .+['’]s stor(?:y|ies)\.?(?:\s+\d+\s+(unseen|new)\s+stor(?:y|ies))?\.?$/i;
  let storyTiles = new Set();
  function syncStories() {
    const next = new Map();
    if (document.documentElement.getAttribute(surface) === 'feed') {
      for (const tile of document.querySelectorAll('[role="button"][aria-label]')) {
        const match = tile.getAttribute('aria-label').replace(/\s+/g, ' ').trim().match(storyLabel);
        if (!match || !tile.closest('[data-type="vscroller"]') ||
            tile.closest('[role="dialog"],[aria-modal="true"],[data-tracking-duration-id]')) continue;
        next.set(tile, match[1] ? 'unseen' : '');
        const row = tile.parentElement?.parentElement;
        for (const sibling of row ? row.querySelectorAll(':scope > * > [role="button"]') : []) {
          if (!next.has(sibling)) next.set(sibling, '');
        }
      }
    }
    for (const tile of storyTiles) {
      if (!next.has(tile)) { tile.removeAttribute(storyMarker); tile.removeAttribute(storyMarker + '-positioned'); }
    }
    for (const [tile, state] of next) {
      if (tile.getAttribute(storyMarker) !== state) tile.setAttribute(storyMarker, state);
      tile.toggleAttribute(storyMarker + '-positioned', ['relative', 'absolute', 'fixed', 'sticky'].includes(getComputedStyle(tile).position));
    }
    storyTiles = new Set(next.keys());
  }

  function syncSurface() {
    const tone = replaceHeader ? pageTone() : '';
    const html = document.documentElement;
    if (!tone) html.removeAttribute(toneMarker);
    else if (html.getAttribute(toneMarker) !== tone) html.setAttribute(toneMarker, tone);
    const path = location.pathname.replace(/\/+$/, '');
    const mode = !replaceHeader ? '' : /^(?:|\/home\.php)$/.test(path) ? 'feed'
      : /^\/(?:bookmarks|menu)$/.test(path) ? 'menu'
      : /^\/saved(?:\/|$)/.test(path) ? 'saved'
      : marketplaceBrowse() ? 'marketplace'
      : path === '/pages' ? 'pages'
      : eventsList() ? 'events'
      : /^\/groups(?:\/|$)/.test(path) ? 'groups'
      : /^\/(friends|profile\.php|me|marketplace|notifications(?:\.php)?|pages|events)(?:\/|$)/.test(path) ? 'section' : '';
    const root = document.documentElement;
    if (!mode) root.removeAttribute(surface);
    else if (root.getAttribute(surface) !== mode) root.setAttribute(surface, mode);
  }


  function isVisible(node) {
    return node.getClientRects().length > 0 && getComputedStyle(node).visibility === 'visible';
  }

  // Controls inside a row QuietFeed hid itself still count, so the row is not lost and re-shown.
  function isShown(node) {
    if (!node?.isConnected) return false;
    const replaced = node.closest(`[${navMarker}], [${tabsMarker}]`);
    if (!replaced && !isVisible(node)) return false;
    // Facebook can leave an old row mounted underneath its replacement. Ignore only our
    // own display:none rule, never a provider-hidden ancestor or a disabled transition.
    for (let parent = node; parent; parent = parent.parentElement) {
      const style = getComputedStyle(parent);
      if (style.visibility === 'hidden' || (style.opacity === '0' && style.pointerEvents === 'none')) return false;
      if (style.display === 'none' && (parent.style.display === 'none' ||
          !(parent.hasAttribute(navMarker) || parent.hasAttribute(tabsMarker)))) return false;
    }
    return true;
  }

  function destinationCount(node) {
    const ids = new Set();
    for (const control of node.querySelectorAll(destinationControls)) {
      const id = destinationID(control);
      if (id && isShown(control)) ids.add(id);
    }
    return ids.size;
  }

  // Facebook's tab strip under its top bar (Home, Video, Friends, ...): QuietFeed's footer
  // replaces it. Found by position: a compact full-width strip at the top of the page that
  // holds at least three recognized destinations.
  function syncTabs() {
    if (!tabs?.isConnected || destinationCount(tabs) < 3) {
      tabs?.removeAttribute(tabsMarker);
      tabs = undefined;
      for (const control of document.querySelectorAll(destinationControls)) {
        if (control.closest('article, [role="article"], [role="dialog"]')) continue;
        if (!isVisible(control) || !destinationID(control)) continue;
        if (control.getBoundingClientRect().top + scrollY > 260) continue;
        let strip;
        for (let depth = 0, candidate = control.parentElement; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
          if (candidate === document.body || candidate === document.documentElement) break;
          const rect = candidate.getBoundingClientRect();
          if (rect.height > 90) break;
          if (rect.width >= innerWidth * 0.9 && destinationCount(candidate) >= 3) strip = candidate;
        }
        if (!strip) continue;
        tabs = strip;
        break;
      }
    }
    const hide = tabs && replaceHeader;
    if (hide && !tabs.hasAttribute(tabsMarker)) tabs.setAttribute(tabsMarker, '');
    if (!hide) tabs?.removeAttribute(tabsMarker);
  }

  function controlLabel(control) {
    return (control.getAttribute('aria-label') || control.getAttribute('title') || control.textContent || '')
      .replace(/\s+/g, ' ').trim();
  }

  // Facebook's "What's on your mind?" row stays in the feed, separate from the header; QuietFeed's Create
  // button presses its composer. Found by its composer label near the top of the page; only the avatar's CDN
  // address (the header's profile picture) and whether a Photo control exists are reported.
  function usable(control) {
    return control?.isConnected && isVisible(control) &&
      !control.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],:disabled,article,[role="article"],[role="dialog"],[aria-modal="true"]');
  }

  function openSheet() {
    return shownModal() || [...document.querySelectorAll('[role="dialog"]')].some(shownDialog);
  }

  // Some Messenger reply fields have only the short "Aa" prompt or a body name.
  function conversationInput(el) {
    if (el.type !== 'text' || el.closest('[role="search"],[role="searchbox"],form[action*="/search"]')) return false;
    if (el.name !== 'body' && el.placeholder.trim() !== 'Aa') return false;
    return /^\/messages\/(?:e2ee\/)?t\/[^/]+/.test(location.pathname) ||
      (/^\/messages\/?$/.test(location.pathname) && !!new URLSearchParams(location.search).get('tid'));
  }

  // iPhone's native video player can open without setting document.fullscreenElement.
  let nativePlayer;
  function inFullscreen() {
    return !!(document.fullscreenElement || document.webkitFullscreenElement || nativePlayer?.isConnected);
  }

  function navigationBlock() {
    if (inFullscreen() || openSheet()) return 'sheet';
    // The feed launcher can announce itself as a textbox while still showing only its static prompt.
    const emptyPrompt = validComposer() && composerControl.matches('[role="textbox"]:not(input,textarea)') &&
      !composerControl.isContentEditable && !composerControl.closest('[contenteditable]:not([contenteditable="false"])') &&
      /^what['’]?s on your mind\?$/i.test(composerControl.textContent.trim()) ? composerControl : null;
    if (unsentDraft(emptyPrompt, conversationInput)) return 'draft';
    const focus = document.activeElement;
    if (focus?.isContentEditable || focus?.matches('input,textarea,select,[role="textbox"]')) return 'editing';
    return null;
  }

  function canCreate() {
    const focus = document.activeElement;
    return !inFullscreen() && !focus?.isContentEditable && !focus?.matches('input,textarea,select,[role="textbox"]') && !openSheet();
  }

  const launchers = 'a[href], button, [role="button"], [role="textbox"], [tabindex]';
  const photoLaunchers = 'a[href], button, [role="button"], label';

  function mediaPicker(input) {
    // File inputs are often visually hidden behind a visible label. Check the association and
    // accepted media without opening a picker, reading a selection or touching the files.
    if (!(input instanceof HTMLInputElement) || !input.isConnected || input.type !== 'file' ||
        input.closest(':disabled,[aria-disabled="true"],[inert],article,[role="article"],[role="dialog"],[aria-modal="true"]') ||
        input.hasAttribute('webkitdirectory')) return false;
    const accept = input.accept.trim();
    return !accept || accept.split(',').some(part =>
      /^(?:(?:image|video)\/[\w.+*-]+|\*\/\*|\.(?:jpe?g|png|gif|webp|avif|heic|heif|mov|mp4|m4v|webm))$/i.test(part.trim()));
  }

  function usableLauncher(node, selector) {
    if (!usable(node) || !node.matches(selector) || getComputedStyle(node).pointerEvents === 'none' ||
        node.closest('[contenteditable]:not([contenteditable="false"])')) return false;
    const anchor = node.closest('a[href]');
    if (anchor && !localURL(anchor)) return false;
    const label = node.closest('label');
    if (label) return node === label && selector === photoLaunchers && mediaPicker(label.control);
    // A retained button can acquire a form owner even outside the form.
    const target = node.closest('button,input') || node;
    return !(target.form && ['submit','reset','image'].includes(target.type));
  }

  function validComposer() {
    return sectionRoot(location, 'home') && composer?.contains(composerControl) && usableLauncher(composerControl, launchers) &&
      /^what['’]?s on your mind/i.test(controlLabel(composerControl));
  }

  function validPhoto(node) {
    return composer?.contains(node) && !composerControl.contains(node) && !node.contains(composerControl) &&
      usableLauncher(node, photoLaunchers) &&
      /^(?:add )?photos?(?:\s*\/\s*videos?)?$/i.test(controlLabel(node));
  }

  // Mark only separate list rows. Leave the horizontal scroller and its handlers in place.
  let feedRows = new Map();
  function syncFeedRows() {
    const next = new Map();
    const unit = '[data-type="vscroller"] > *';
    if (document.documentElement.getAttribute(surface) === 'feed') {
      const prompt = composerControl?.closest(unit);
      const rail = storyTiles.values().next().value?.closest(unit);
      for (const [row, kind] of [[prompt, 'composer'], [rail, 'stories']]) {
        if (!row || prompt === rail || row === composerControl || storyTiles.has(row) ||
            row.matches('[role="button"],[role="dialog"],[role="tablist"],[data-tracking-duration-id]') ||
            row.querySelector('[data-tracking-duration-id],[data-type="vscroller"],[role="tablist"]')) continue;
        next.set(row, kind);
      }
    }
    for (const row of feedRows.keys()) if (!next.has(row)) row.removeAttribute('data-qf-feed-row');
    for (const [row, kind] of next) {
      if (row.getAttribute('data-qf-feed-row') !== kind) row.setAttribute('data-qf-feed-row', kind);
    }
    feedRows = next;
  }

  function syncComposer() {
    if (!validComposer()) {
      composer?.removeAttribute(composerMarker);
      composer = composerControl = photoControl = undefined;
      for (const control of sectionRoot(location, 'home') ? document.querySelectorAll(launchers) : []) {
        if (control.closest('article, [role="article"], [role="dialog"]')) continue;
        if (!usableLauncher(control, launchers) || !/^what['’]?s on your mind/i.test(controlLabel(control))) continue;
        if (control.getBoundingClientRect().top + scrollY > 400) continue;
        let row;
        for (let depth = 0, candidate = control.parentElement; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
          if (candidate === document.body || candidate === document.documentElement) break;
          const rect = candidate.getBoundingClientRect();
          if (rect.height > 110) break;
          if (rect.width >= innerWidth * 0.9) row = candidate;
        }
        if (!row) continue;
        composer = row;
        composerControl = control;
        break;
      }
    }
    photoControl = composer ? [...composer.querySelectorAll(photoLaunchers)].find(validPhoto) : undefined;
    // Earlier versions hid the row; never leave it hidden.
    composer?.removeAttribute(composerMarker);

    let avatar = '';
    const image = composer?.querySelector('img, image');
    const source = image?.currentSrc || image?.src || image?.getAttribute('href') || image?.getAttribute('xlink:href') || '';
    const parsed = URL.parse(source);
    if (parsed?.protocol === 'https:' && /(^|\.)fbcdn\.net$/i.test(parsed.hostname)) avatar = parsed.href;
    const report = composer && canCreate() ? { available: true, avatar, photos: !!photoControl } : { available: false };
    const key = JSON.stringify(report);
    if (key !== lastComposerReport) {
      lastComposerReport = key;
      window.webkit.messageHandlers.stillfeed.postMessage({ type: 'facebookComposer', ...report });
    }
  }

  function localURL(control) {
    const url = URL.parse(control.href);
    if (url?.protocol === 'https:' && hosts.includes(url.hostname) && !url.port && !url.username && !url.password &&
        (!control.target || control.target === '_self') && !control.hasAttribute('download')) return url;
  }

  // QuietFeed hides its own replacement rows, so geometry alone cannot validate a cached target.
  function eligible(control) {
    return control?.isConnected && !control.closest(
      '[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],:disabled,article,[role="article"],[role="dialog"],[aria-modal="true"]'
    );
  }

  function isSearchControl(control) {
    if (!eligible(control)) return false;
    if (control instanceof HTMLAnchorElement) {
      const url = localURL(control);
      return !!url && /^\/search\/?$/.test(url.pathname);
    }
    const label = (control.getAttribute('aria-label') || control.getAttribute('title') || '').trim();
    return control.matches('button,[role="button"]') && /^search(?: facebook)?$/i.test(label);
  }

  // Only the provider's header and explicit search forms on results pages qualify.
  // Never copy a query, modify a selection or submit a form.
  function searchField(node) {
    if (!(node instanceof HTMLInputElement) || !['text', 'search'].includes(node.type) ||
        !eligible(node) || node.readOnly || node.autocomplete === 'one-time-code' ||
        node.closest('[aria-readonly="true"],[role="listbox"],[role="option"]') ||
        messageInput(node) || !isVisible(node)) return false;
    const label = (node.getAttribute('aria-label') || node.placeholder || '').trim();
    const references = (node.getAttribute('aria-labelledby') || '').split(/\s+/).filter(Boolean)
      .map(id => document.getElementById(id)?.textContent || '');
    if ([label, node.placeholder, node.name, ...references].some(text =>
      /\b(comment|reply|message|password|email)\b/i.test(text))) return false;
    return node.type === 'search' || node.getAttribute('role') === 'searchbox' ||
      /^search(?: facebook)?$/i.test(label) || (marketplaceBrowse() && /^search marketplace$/i.test(label));
  }

  function findSearchField(scope) {
    if (!scope?.isConnected) return;
    return [...scope.querySelectorAll('input')].find(searchField);
  }

  function endSearch() {
    clearTimeout(searchTimer);
    searchSession = null;
  }

  function expireSearch(ms) {
    clearTimeout(searchTimer);
    searchTimer = setTimeout(() => { endSearch(); schedule(); }, ms);
  }

  function focusSearch(field) {
    clearTimeout(searchTimer);
    searchSession = { field };
    if (document.activeElement !== field) field.focus({ preventScroll: true });
    if (!searchField(field) || document.activeElement !== field) {
      endSearch();
      schedule();
      return false;
    }
    return true;
  }

  function syncSearch() {
    if (!searchSession) return;
    const { field, scope, path } = searchSession;
    if (field) {
      if (!searchField(field)) endSearch();
      return;
    }
    if (!scope.isConnected || location.pathname !== path || document.hidden || openSheet()) {
      endSearch();
      return;
    }
    const candidate = findSearchField(scope);
    if (candidate && candidate === document.activeElement) { focusSearch(candidate); return; }
    if (navigationBlock()) { endSearch(); return; }
    if (candidate) focusSearch(candidate);
  }

  // Facebook's own top bar (logo, create, search, Messenger) is replaced by QuietFeed's header.
  // It is the outermost compact, full-width strip near the top that holds Facebook's Search.
  function syncHeader() {
    syncSearch();
    if (!header?.contains(searchControl) || !isSearchControl(searchControl)) {
      header?.removeAttribute(headerMarker);
      header = undefined;
      searchControl = undefined;
      for (const control of document.querySelectorAll('a[href], button, [role="button"]')) {
        if (control.closest('article, [role="article"], [role="dialog"], main, [role="main"]')) continue;
        if (!isVisible(control) || !isSearchControl(control)) continue;
        if (control.getBoundingClientRect().top > 160) continue;
        let strip;
        for (let depth = 0, candidate = control.parentElement; depth < 10 && candidate; depth++, candidate = candidate.parentElement) {
          if (candidate === document.body || candidate === document.documentElement) break;
          if (candidate.matches('main, [role="main"], article, [role="article"]')) break;
          const rect = candidate.getBoundingClientRect();
          if (rect.height > 72) break;
          if (rect.width >= innerWidth * 0.9 && rect.top < 120) strip = candidate;
        }
        if (!strip) continue;
        header = strip;
        searchControl = control;
        break;
      }
    }
    // Keep Facebook's bar visible while a field inside it (its search box) is in use.
    const focused = header?.contains(document.activeElement);
    const revealing = searchSession && (searchSession.scope === header || header?.contains(searchSession.field));
    const hide = header && replaceHeader && !focused && !revealing;
    if (hide && !header.hasAttribute(headerMarker)) header.setAttribute(headerMarker, '');
    if (!hide) header?.removeAttribute(headerMarker);
  }

  // Some paths identify a section for highlighting but open a subsection when pressed.
  // A tracking query is harmless. Unknown queries can carry item IDs, searches or filters.
  const trackingKeys = new Set(['ref', 'refid', 'refsrc', 'ref_source', 'ref_component', 'fbclid', 'mibextid', '__tn__']);
  function sectionRoot(url, id) {
    if (!url || (url.hash && url.hash !== '#_=_')) return false;
    if (url.search && !url.search.slice(1).split('&').every(pair =>
      trackingKeys.has(pair.split('=', 1)[0].toLowerCase()))) return false;
    const path = '/' + url.pathname.split('/').filter(Boolean).join('/');
    if (path === '/friends/requests' || path === '/messages/t') return false;
    return destinations.some(item => item.id === id && item.paths.includes(path));
  }

  // Exact labels only: "Discover" never matches "Discover people" or a group's own "Feed settings".
  const groupsFilters = {
    feed: { path: '/groups/feed', label: /^(?:groups )?feed$/i },
    joins: { path: '/groups/joins', label: /^your groups$/i },
    discover: { path: '/groups/discover', label: /^discover(?: groups)?$/i }
  };

  function groupsFilterRoot(url, filter) {
    if (!url || (url.hash && url.hash !== '#_=_')) return false;
    if (url.search && !url.search.slice(1).split('&').every(pair =>
      trackingKeys.has(pair.split('=', 1)[0].toLowerCase()))) return false;
    return '/' + url.pathname.split('/').filter(Boolean).join('/') === filter.path;
  }

  const rootOnly = new Set(['notifications', 'messages', 'friends', 'profile', 'groups', 'marketplace', 'watch', 'saved', 'menu',
    'pages', 'events']);
  const friendsTab = /^friends(?:[, ]+(\d[\d,.]*)\+?\s+(?:(?:new|unread|pending)(?: (?:friend )?requests?)?|(?:friend )?requests?))?[.!]?$/i;

  // Facebook's live tab strip (role="tab" in a tablist) appends its position: "Friends, 2 of 6",
  // "Notifications, 1 new, 5 of 6" (iPhone 17 simulator, 2026-12-18). Only a trailing position on a tab
  // is removed, so "Groups you may like" and similar controls stay unrecognized.
  function tabLabel(text) {
    return text.replace(/\s+/g, ' ').trim().replace(/[,،]\s*(?:tab\s+)?\d+\s+of\s+\d+$/i, '').trim();
  }

  function destinationID(control) {
    if (!eligible(control)) return;
    if (control instanceof HTMLAnchorElement) {
      const url = localURL(control);
      if (!url) return;
      const path = '/' + url.pathname.split('/').filter(Boolean).join('/');
      // Nested post, listing and individual Reel URLs are never top-level shortcuts.
      const id = destinations.find(destination => destination.paths.includes(path))?.id;
      // Skip secondary destinations before choosing a tab or reading its badge.
      if (rootOnly.has(id) && !sectionRoot(url, id)) return;
      return id;
    }
    if (!control.matches('button,[role="button"],[role="tab"]')) return;
    const label = tabLabel(control.getAttribute('aria-label') || control.getAttribute('title') || control.textContent || '');
    if (/^home\b/i.test(label)) return 'home';
    if (/^(?:reels?|रील्स|రీల్స్|ريلز)(?=$|[\s,،])/iu.test(label)) return 'reels';
    if (/^(?:watch|v[ií]d[eé]os?|वीडियो|వీడియోలు|فيديو)(?:[ ,،]+\p{Nd}[\p{Nd},.]*\+?(?:\s+[^,،]+)?)?$/iu.test(label)) return 'watch';
    if (friendsTab.test(label)) return 'friends';
    if (/^groups(?: feed)?(?:[, ]+\d[\d,.]*\+?\s+(?:new|unread)(?: (?:posts?|updates?|notifications?))?)?[.!]?$/i.test(label)) return 'groups';
    if (/^(?:messenger|messages?)(?:[, ]+\d[\d,.]*\+?(?: (?:new|unread)(?: messages?)?)?)?[.!]?$/i.test(label)) return 'messages';
    if (/^(?:notifications?|alerts?)(?:[, ]+\d[\d,.]*\+?(?: (?:new|unread)(?: notifications?| alerts?)?)?)?[.!]?$/i.test(label)) return 'notifications';
    if (/^marketplace(?:[, ]+\d[\d,.]*\+?\s+(?:new|unread)(?: (?:listings?|updates?|notifications?))?)?[.!]?$/i.test(label)) return 'marketplace';
    // Only the shortcut itself: never "Pages you may like", "Create event", "Events near you" or RSVP buttons.
    if (/^pages(?:[, ]+\d[\d,.]*\+?\s+(?:new|unread)(?: (?:notifications?|messages?|updates?))?)?[.!]?$/i.test(label)) return 'pages';
    if (/^events(?:[, ]+\d[\d,.]*\+?\s+(?:new|unread)(?: (?:invit(?:ations?|es?)|notifications?|updates?))?)?[.!]?$/i.test(label)) return 'events';
    if (/^(?:facebook )?menu(?:[, ]+\d+\+? (?:new|unread)(?: notifications?)?)?$/i.test(label)) return 'menu';
  }

  // The unread count Facebook itself announces in a tab's label ("Notifications, 5 new", "Friends, 2 unread").
  // Only the number is read; a label without one reports nothing.
  function unreadCount(control, id) {
    const label = tabLabel(control.getAttribute('aria-label') || control.getAttribute('title') || '');
    // A Friends tab may also advertise suggestions. Count only explicit requests
    // or the tab's own new/unread total, preserving localized labels below.
    const match = id === 'friends' && /^friends\b/i.test(label.trim())
      ? label.trim().match(friendsTab)
      : label.match(/(\d[\d,.]*)\s*\+?\s+(?:new|unread|nuev[oa]s?|sin leer|nouvelles?|non lu(?:e)?s?|nov[oa]s?|n[ãa]o lid[oa]s?)(?=$|[\s,.!])/iu);
    if (!match?.[1]) return 0;
    const count = Number.parseInt(match[1].replace(/[,.]/g, ''), 10);
    return Number.isFinite(count) && count > 0 ? Math.min(count, 999) : 0;
  }

  function findLinks(candidate) {
    const found = new Map();
    // Notification badges and menu buttons can sit inside the same navigation row. They
    // are not destinations themselves, so inspect only recognized provider anchors.
    for (const control of candidate.querySelectorAll(destinationControls)) {
      const id = destinationID(control);
      if (!id || found.has(id) || !isShown(control)) continue;
      found.set(id, control);
    }
    if (found.has('home') && found.size >= 4 && found.size <= 8) return found;
  }

  function navigationCandidates() {
    const candidates = new Set(document.querySelectorAll('nav, [role="navigation"], [role="tablist"]'));
    if (row?.isConnected) candidates.add(row);
    if (tabs?.isConnected) candidates.add(tabs);
    // Facebook sometimes renders its primary strip as plain divs. Walk up from recognized
    // visible links and consider only compact ancestors outside feed content and dialogs.
    for (const control of document.querySelectorAll(destinationControls)) {
      if (!isVisible(control) || !destinationID(control)) continue;
      for (let depth = 0, candidate = control.parentElement; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
        if (candidate === document.body || candidate === document.documentElement) break;
        if (candidate.matches('article, [role="article"], [role="dialog"], main, [role="main"]')) break;
        const rect = candidate.getBoundingClientRect();
        if (rect.width > 0 && rect.height >= 40 && rect.height <= 160) candidates.add(candidate);
      }
    }
    return candidates;
  }

  function syncPromotion() {
    const promotions = new Set();
    if (hidePromotion) {
      for (const control of document.querySelectorAll('a[href], button, [role="button"]')) {
        if (control.closest('article, [role="article"], [role="dialog"], form')) continue;
        const label = (control.getAttribute('aria-label') || control.textContent).trim();
        if (!/^open app$/i.test(label)) continue;

        let banner;
        for (let depth = 0, candidate = control; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
          const position = getComputedStyle(candidate).position;
          if (!['fixed', 'sticky'].includes(position)) continue;
          const actions = [...candidate.querySelectorAll('a[href], button, [role="button"]')];
          if (actions.every(action => action === control || action.contains(control) || control.contains(action))) {
            banner = candidate;
          }
          break;
        }
        if (banner) {
          promotions.add(banner);
          continue;
        }

        // Facebook can render the promotion as a plain button or wrap it with extra actions.
        // Hiding the exact-label control is the safe fallback when the whole banner is ambiguous.
        promotions.add(control);
      }
    }
    // Facebook may reuse these elements as its routes and prompts change.
    for (const node of document.querySelectorAll(`[${promoMarker}]`)) {
      if (!promotions.has(node)) node.removeAttribute(promoMarker);
    }
    for (const node of promotions) {
      if (!node.hasAttribute(promoMarker)) node.setAttribute(promoMarker, '');
    }
  }

  function sync() {
    pending = false;
    syncSurface();
    syncStories();
    syncPromotion();
    syncHeader();
    syncTabs();
    syncComposer();
    syncFeedRows();
    let nextRow;
    let nextLinks;
    const focus = document.activeElement;
    const editing = focus?.isContentEditable || focus?.matches('input, textarea, select');
    const blocked = openSheet();
    const fullscreen = inFullscreen();
    // A temporary overlay does not mean "zero unread". Keep the last report for the
    // same mounted row only. press() independently guards dialogs and focused fields.
    if (footerEnabled && !fullscreen && (editing || blocked) && row?.isConnected &&
        lastReport && reportedRoute === location.href &&
        [...links.values()].every(link => row.contains(link))) return;
    if (footerEnabled && !editing && !blocked && !fullscreen) {
      for (const candidate of navigationCandidates()) {
        // The positional tab strip may sit inside Facebook's main region; it is still navigation.
        if (candidate !== tabs && candidate.closest('article, [role="article"], [role="dialog"], main, [role="main"]')) continue;
        if (candidate !== row && candidate !== tabs && !isVisible(candidate)) continue;
        const found = findLinks(candidate);
        if (!found) continue;
        nextRow = candidate;
        nextLinks = found;
        break;
      }
    }
    if (row !== nextRow) row?.removeAttribute(navMarker);
    row = nextRow;
    links = nextLinks || new Map();
    if (row && !row.hasAttribute(navMarker)) row.setAttribute(navMarker, '');
    const ids = [...links.keys()].sort();
    const badges = {};
    for (const id of ids) {
      const count = unreadCount(links.get(id), id);
      if (count) badges[id] = count;
    }
    reportedRoute = row ? location.href : undefined;
    const report = JSON.stringify([ids, badges]);
    if (report !== lastReport) {
      lastReport = report;
      window.webkit.messageHandlers.stillfeed.postMessage({type: 'facebookNavigation', ids, badges});
    }
  }

  function schedule() {
    if (pending || !window.document) return;
    pending = true;
    requestAnimationFrame(sync);
  }

  window.__quietfeedFacebook = {
    configure(footer, promotion) {
      footerEnabled = footer;
      hidePromotion = promotion;
      schedule();
    },
    refresh() {
      lastReport = undefined;
      lastComposerReport = undefined;
      launchTimes = new WeakMap();
      endSearch();
      schedule();
    },
    setHeaderReplaced(value) {
      replaceHeader = value;
      schedule();
    },
    press(id, allowReselect = false) {
      const blocked = navigationBlock();
      if (blocked) return blocked;
      if (allowReselect && sectionRoot(location, id)) return 'scroll';
      let link = links.get(id);
      if (!link || !row?.contains(link) || !isShown(link) || destinationID(link) !== id) {
        // Refresh once synchronously if Facebook replaced the row since our last animation frame.
        sync();
        link = links.get(id);
      }
      if (!link || !row?.contains(link) || !isShown(link) || destinationID(link) !== id) return 'missing';
      if (link instanceof HTMLAnchorElement && !sectionRoot(localURL(link), id)) return 'missing';
      link.click();
      return 'pressed';
    },
    // The Groups chips (Feed, Your groups, Discover): Facebook's own control for that view, never a
    // constructed query. 'missing' lets QuietFeed open the view's path in place.
    groupsFilter(id) {
      const filter = groupsFilters[id];
      if (!filter) return 'unavailable';
      const blocked = navigationBlock();
      if (blocked) return blocked;
      if (groupsFilterRoot(location, filter) || (id === 'feed' && groupsFilterRoot(location, { path: '/groups' }))) return 'scroll';
      if (!/^\/groups(?:\/|$)/.test(location.pathname)) return 'missing';
      const control = [...document.querySelectorAll('a[href], button, [role="button"], [role="tab"]')].find(node => {
        if (!eligible(node) || !isVisible(node) || node.closest('[role="menu"],[role="listbox"],form')) return false;
        if (node instanceof HTMLAnchorElement) return groupsFilterRoot(localURL(node), filter);
        if (node.matches('a *') || (node instanceof HTMLButtonElement && ['submit', 'reset'].includes(node.type) && node.form)) return false;
        return filter.label.test(controlLabel(node));
      });
      if (!control) return 'missing';
      control.click();
      return 'pressed';
    },
    // QuietFeed's composer row presses Facebook's own composer or Photo control.
    compose(photos) {
      const control = photos ? photoControl : composerControl;
      const blocked = navigationBlock();
      if (blocked) return blocked;
      if (!validComposer() || (photos && !validPhoto(control))) {
        schedule();
        return 'missing';
      }
      const now = performance.now();
      if (now - (launchTimes.get(control) ?? -Infinity) < launchDebounceMS) return 'pressed';
      launchTimes.set(control, now);
      control.click();
      return 'pressed';
    },
    // QuietFeed's Search: Facebook's own search page or control, never a constructed query.
    search() {
      if (inFullscreen()) return 'sheet';
      const active = document.activeElement;
      const results = /^\/search(?:\/|$)/.test(location.pathname);
      if (searchField(active) && (header?.contains(active) || searchSession?.field === active ||
          (results && active.closest('[role="search"],form')))) return 'pressed';
      const blocked = navigationBlock();
      if (blocked) return blocked;
      // Keep the provider's selected filters and selection range. Never submit a search.
      if (marketplaceBrowse()) {
        const field = [...document.querySelectorAll('input')].find(node =>
          (/^search marketplace$/i.test((node.getAttribute('aria-label') || node.placeholder || '').trim()) ||
           node.closest('form[action^="/marketplace/search"]')) && searchField(node));
        if (field) {
          endSearch();
          return focusSearch(field) ? 'pressed' : 'unavailable';
        }
        const launcher = [...document.querySelectorAll('button[aria-label="Search Marketplace"],[role="button"][aria-label="Search Marketplace"]')]
          .find(node => !node.matches('a, input, button[type="submit"]') &&
            !(node instanceof HTMLButtonElement && node.form && node.type === 'submit') &&
            eligible(node) && isVisible(node));
        if (launcher) {
          endSearch();
          launcher.click();
          return 'pressed';
        }
        if (!sectionRoot(location, 'marketplace')) return 'unavailable';
      }
      if (searchSession?.scope && isSearchControl(searchControl) && searchSession.scope.contains(searchControl)) {
        return 'pressed';
      }
      endSearch();
      syncHeader();
      if (results) {
        header?.removeAttribute(headerMarker);
        const field = [...document.querySelectorAll('[role="search"],form[action*="/search"]')]
          .map(findSearchField).find(Boolean);
        const existing = field || findSearchField(header);
        if (existing) return focusSearch(existing) ? 'pressed' : 'unavailable';
        // Never discard the current results by falling back to an empty search page.
        if (!isSearchControl(searchControl) || searchControl instanceof HTMLAnchorElement) {
          schedule();
          return 'unavailable';
        }
      }
      if (!isSearchControl(searchControl)) return 'missing';
      if (searchControl instanceof HTMLAnchorElement) {
        location.assign(searchControl.href);
      } else {
        header.removeAttribute(headerMarker);
        const field = findSearchField(header);
        if (field) {
          return focusSearch(field) ? 'pressed' : 'unavailable';
        } else {
          // A bounded handoff allows a delayed insertion without polling or a second press.
          searchSession = { scope: header, path: location.pathname };
          expireSearch(1200);
          searchControl.click();
          syncSearch();
        }
      }
      return 'pressed';
    }
  };
  document.addEventListener('focusout', event => {
    if (event.target === searchSession?.field) expireSearch(300);
  });
  document.addEventListener('focusin', event => {
    if (event.target === searchSession?.field) clearTimeout(searchTimer);
    else if (searchSession?.scope && event.target !== searchControl &&
             !(searchSession.scope.contains(event.target) && searchField(event.target))) endSearch();
  });
  document.addEventListener('webkitbeginfullscreen', event => {
    if (!(event.target instanceof HTMLVideoElement)) return;
    nativePlayer = event.target;
    endSearch();
    schedule();
  }, true);
  document.addEventListener('webkitendfullscreen', event => {
    if (event.target !== nativePlayer) return;
    nativePlayer = undefined;
    schedule();
  }, true);
  window.addEventListener('pagehide', () => { nativePlayer = undefined; endSearch(); });
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) endSearch();
    else schedule();
  });
  new MutationObserver(schedule).observe(document.documentElement, {
    childList: true, subtree: true, characterData: true, attributes: true,
    attributeFilter: ['href', 'role', 'title', 'aria-label', 'aria-hidden', 'hidden', 'class', 'style', 'aria-disabled', 'disabled', 'inert', 'aria-modal', 'open', 'type', 'form', 'for', 'id', 'accept', 'webkitdirectory', 'contenteditable', 'tabindex', 'readonly', 'placeholder', 'aria-readonly', 'data-theme-color']
  });
  for (const event of ['focusin', 'focusout', 'fullscreenchange', 'webkitfullscreenchange']) {
    document.addEventListener(event, schedule);
  }
  window.addEventListener('pageshow', window.__quietfeedFacebook.refresh);
  window.addEventListener('resize', schedule);
  window.addEventListener('popstate', window.__quietfeedFacebook.refresh);
  window.__quietfeedFacebook.configure(options.footer !== false, !!options.promotion);
})();
// TEMPORARY LAYOUT PROBE 2 (QF-FB-CARDS, remove before commit): structure and geometry only, no text, names or URLs.
(function () {
  if (location.protocol !== 'https:' || !/(^|\.)facebook\.com$/.test(location.hostname)) return;
  const say = (m) => { try { window.webkit.messageHandlers.stillfeed.postMessage({ type: 'debug', message: 'FBPROBE2 ' + m }); } catch (_) {} };
  const kind = (l) => /^(like|unlike)\b/i.test(l) ? 'LIKE' : /react/i.test(l) ? 'REACT' : /^comment/i.test(l) ? 'COMMENT' : /^share|send/i.test(l) ? 'SHARE' : /more|option|action/i.test(l) ? 'MORE' : /follow|join/i.test(l) ? 'FOLLOW' : 'other';
  const geo = (el) => {
    const r = el.getBoundingClientRect(); const cs = getComputedStyle(el); const st = el.style;
    const labels = [...el.querySelectorAll('[aria-label]')].map(e => kind(e.getAttribute('aria-label')));
    const tally = {}; labels.forEach(k => { if (k !== 'other') tally[k] = (tally[k] || 0) + 1; });
    const own = el.getAttribute('aria-label');
    return `${el.tagName.toLowerCase()} role=${el.getAttribute('role') || ''} dtype=${el.getAttribute('data-type') || ''} mc=${el.getAttribute('data-mcomponent') || ''} ` +
      `own=${own ? kind(own) : '-'} rect=${Math.round(r.x)},${Math.round(r.y)},${Math.round(r.width)}x${Math.round(r.height)} ` +
      `pos=${cs.position} disp=${cs.display} inl[w=${st.width} h=${st.height} t=${st.top} l=${st.left} pos=${st.position} pad=${st.padding}] ` +
      `bg=${cs.backgroundColor} rad=${cs.borderRadius} fit=${cs.objectFit} kids=${el.childElementCount} img=${el.querySelectorAll('img').length} vid=${el.querySelectorAll('video').length} ` +
      `btn=${el.querySelectorAll('[role="button"],button').length} lbl=${JSON.stringify(tally)} txt=${(el.textContent || '').trim().length > 0 ? 1 : 0}` +
      (el.tagName === 'IMG' ? ` nat=${el.naturalWidth}x${el.naturalHeight}` : '');
  };
  function walk(el, depth, max, path) {
    say(`${path} ${geo(el)}`);
    if (depth >= max) return;
    [...el.children].slice(0, 8).forEach((c, i) => walk(c, depth + 1, max, path + '.' + i));
  }
  function run() {
    const posts = [...document.querySelectorAll('[data-type="vscroller"] > [data-tracking-duration-id]')];
    say(`--- path=${location.pathname.replace(/\d+/g, 'N')} posts=${posts.length}`);
    posts.slice(0, 4).forEach((p, i) => walk(p, 0, i < 2 ? 5 : 2, `P${i}`));
    // Any Like-ish control anywhere: its ancestry up to the post.
    const like = document.querySelector('[data-tracking-duration-id] [aria-label]');
    const anyLabels = {}; document.querySelectorAll('[data-tracking-duration-id] [aria-label]').forEach(e => { const k = kind(e.getAttribute('aria-label')); anyLabels[k] = (anyLabels[k] || 0) + 1; });
    say(`labels in posts ${JSON.stringify(anyLabels)} firstLabelled=${like ? like.tagName : '-'}`);
  }
  setTimeout(run, 9000);
})();
