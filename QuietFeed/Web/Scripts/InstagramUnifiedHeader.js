(function () {
  if (!/(^|\.)instagram\.com$/i.test(location.hostname)) return;
  const headerMarker = 'data-quietfeed-instagram-header';
  const navMarker = 'data-quietfeed-instagram-nav';
  if (document.querySelector('style[data-qf-instagram-chrome]')) return;
  const style = document.createElement('style');
  style.setAttribute('data-qf-instagram-chrome', '');
  // The top row collapses and turns invisible rather than display:none: Instagram anchors its create menu
  // to its +, which needs a real position, so the menu opens just below QuietFeed's header.
  // On Reels, Instagram sizes each reel to leave room for its own tab bar, and QuietFeed's footer is
  // hidden there, so the tab bar stays (as in the app) instead of leaving a gap showing the next reel.
  style.textContent = `html:not([data-quietfeed-reels]) [${navMarker}] { display: none !important; }
    [${headerMarker}] { visibility: hidden !important; height: 0 !important; min-height: 0 !important;
      max-height: 0 !important; padding: 0 !important; border: 0 !important; overflow: visible !important; }
    [${headerMarker}] [role="dialog"], [${headerMarker}] [role="menu"], [${headerMarker}] [role="listbox"] {
      visibility: visible !important; }`;
  document.head.appendChild(style);
  function markReels() {
    document.documentElement.toggleAttribute('data-quietfeed-reels', /^\/reels?(\/|$)/.test(location.pathname));
  }
  markReels();
  addEventListener('popstate', markReels);
  addEventListener('pageshow', markReels);
  addEventListener('hashchange', markReels);
  let header, nav;
  let controls = {};
  let links = {};
  let reported = null;
  // The person's own profile path, kept only in this page so Profile works where Instagram
  // draws no tab bar (Messages, Notifications). Never sent to the app.
  let profilePath = null;
  let revealTimer;
  let revealed = false;
  let avatar = null;
  let pending = false;
  let lastScan = 0;

  // Every accessible name on the control and inside it (Instagram puts the chevron's
  // "Down chevron icon" next to the "Instagram" logo label, so the first label is not enough).
  // Read here only to recognise the control; never sent to the app.
  function labels(node) {
    if (!node) return [];
    const nodes = [node, ...node.querySelectorAll('[aria-label], [title], title, img[alt]')];
    const found = nodes.map(n => n.tagName === 'title' ? n.textContent
      : (n.getAttribute('aria-label') || n.getAttribute('title') || n.getAttribute('alt') || ''));
    found.push(node.textContent || '');
    return found.map(v => (v || '').replace(/\s+/g, ' ').trim()).filter(Boolean);
  }
  function matches(node, pattern) { return labels(node).some(v => pattern.test(v)); }
  // A full touch-like press for controls that ignore a plain click (Instagram's +).
  function tap(node) {
    const target = node.querySelector('svg') || node;
    const init = { bubbles: true, cancelable: true, composed: true, view: window, button: 0, buttons: 1,
      pointerId: 1, pointerType: 'touch', isPrimary: true };
    for (const [Type, name] of [[window.PointerEvent || MouseEvent, 'pointerdown'], [MouseEvent, 'mousedown'],
                                [window.PointerEvent || MouseEvent, 'pointerup'], [MouseEvent, 'mouseup']]) {
      try { target.dispatchEvent(new Type(name, init)); } catch (e) {}
    }
    node.click();
  }
  // A control in a row QuietFeed hid still counts as present, so the row is not re-shown.
  function inHeader(node) { return !!node.closest(`[${headerMarker}]`); }
  function inNav(node) { return !!node.closest(`[${navMarker}]`); }
  function insideHidden(node) { return inHeader(node) || inNav(node); }
  function visible(node) {
    return insideHidden(node)
      || (node.getClientRects().length > 0 && getComputedStyle(node).visibility === 'visible');
  }
  function fresh(row, nodes) {
    return row?.isConnected && nodes.length > 0 && nodes.every(n => n?.isConnected && row.contains(n));
  }
  // The outermost compact row holding every control, so a fixed bar's own box goes too (no empty strip).
  function commonRow(values, fits) {
    let row;
    for (let candidate = values[0]?.parentElement, depth = 0;
         candidate && depth < 12; candidate = candidate.parentElement, depth++) {
      if (candidate === document.body || candidate === document.documentElement) break;
      if (!values.every(v => candidate.contains(v))) continue;
      if (candidate.hasAttribute(headerMarker) || candidate.hasAttribute(navMarker)) return candidate;
      const rect = candidate.getBoundingClientRect();
      if (rect.height > 0 && rect.height <= 100 && rect.width >= innerWidth * 0.7 && fits(rect)) row = candidate;
      else if (row) break;
    }
    return row;
  }
  // Instagram's bottom tab links, by route. Profile is the one-segment link labelled as a profile.
  function navKind(link) {
    const href = (link.getAttribute('href') || '').split(/[?#]/)[0];
    if (href === '/') return 'home';
    if (/^\/explore\/?$/.test(href)) return 'explore';
    if (/^\/reels\/?$/.test(href)) return 'reels';
    if (/^\/direct\/inbox\/?$/.test(href)) return 'direct';
    if (/^\/[A-Za-z0-9._]+\/?$/.test(href) && matches(link, /profile/i)) return 'profile';
  }
  function syncHeader(candidates) {
    header?.removeAttribute(headerMarker);
    header = undefined;
    controls = {};
    const top = candidates.filter(c => !inNav(c) && (inHeader(c) || c.getBoundingClientRect().top < 180
      && c.getBoundingClientRect().height <= 80));
    controls.accountMenu = top.find(c => matches(c, /chevron|switch accounts?|account menu|select account/i));
    controls.create = top.find(c => matches(c, /^(new post|create|create new post|new)$/i));
    controls.activity = top.find(c => matches(c, /^(notifications?|activity|activity feed)$/i));
    // The account chevron exists only with several accounts; Create and Activity are always there.
    if (!controls.accountMenu) delete controls.accountMenu;
    if (!controls.create || !controls.activity) { controls = {}; return; }
    header = commonRow(Object.values(controls), rect => rect.top < 180);
    if (header) header.setAttribute(headerMarker, ''); else controls = {};
  }
  function syncNav(candidates) {
    nav?.removeAttribute(navMarker);
    nav = undefined;
    links = {};
    const bottom = candidates.filter(link => link.tagName === 'A' && !inHeader(link)
      && (inNav(link) || link.getBoundingClientRect().top >= innerHeight - 140));
    // Fixed routes first; they locate the tab bar.
    for (const link of bottom) {
      const kind = navKind(link);
      if (kind && kind !== 'profile' && !links[kind]) links[kind] = link;
    }
    // Hidden only when Home and at least two other tabs are found in one bottom row.
    if (links.home && Object.keys(links).length >= 3) {
      nav = commonRow(Object.values(links), rect => rect.bottom >= innerHeight - 8);
    }
    if (!nav) { links = {}; return; }
    // Profile only from inside that bar: feed suggestions near the bottom also link to profiles.
    links.profile = bottom.find(link => nav.contains(link) && navKind(link) === 'profile');
    if (links.profile) {
      profilePath = links.profile.getAttribute('href').split(/[?#]/)[0].replace(/\/?$/, '/');
      const img = links.profile.querySelector('img[src^="https://"]');
      if (img) avatar = img.getAttribute('src');
    }
    else delete links.profile;
    nav.setAttribute(navMarker, '');
  }
  function report() {
    const ids = Object.keys(links);
    if (profilePath && !ids.includes('profile')) ids.push('profile');
    ids.sort();
    const onProfile = !!profilePath && (location.pathname.replace(/\/?$/, '/') === profilePath);
    const headerIDs = Object.keys(controls).sort();
    const key = ids.join(',') + '|' + headerIDs.join(',') + '|' + onProfile + '|' + avatar;
    if (key === reported) return;
    reported = key;
    try {
      window.webkit.messageHandlers.stillfeed.postMessage({ type: 'instagramNavigation', ids, header: headerIDs, onProfile, avatar });
    } catch (e) {}
  }
  // Instagram sometimes draws a second copy of a row (on scroll or after navigating) while the hidden
  // one stays connected. Once a row is replaced, any visible copy of its controls is hidden too.
  function shown(node) {
    if (insideHidden(node) || !node.getClientRects().length) return false;
    const rect = node.getBoundingClientRect();
    return rect.height > 0 && rect.bottom > 0 && rect.top < innerHeight;
  }
  function hideStrays() {
    if (header && !revealed) {
      for (const icon of document.querySelectorAll('svg[aria-label="New post"], svg[aria-label="Create"], svg[aria-label="Notifications"]')) {
        if (!shown(icon) || icon.getBoundingClientRect().top >= 180) continue;
        commonRow([icon], rect => rect.top < 180)?.setAttribute(headerMarker, '');
      }
    }
    if (nav && !document.documentElement.hasAttribute('data-quietfeed-reels')) {
      for (const link of document.querySelectorAll('a[href="/"], a[href="/explore/"], a[href="/direct/inbox/"], a[href="/reels/"]')) {
        if (!shown(link) || link.getBoundingClientRect().top < innerHeight - 140) continue;
        commonRow([link], rect => rect.bottom >= innerHeight - 8)?.setAttribute(navMarker, '');
      }
    }
  }
  function sync() {
    pending = false;
    markReels();
    const headerOK = fresh(header, Object.values(controls));
    const navOK = fresh(nav, Object.values(links));
    if (!(headerOK && navOK)) {
      // One query for both rows, and only when one of them changed.
      lastScan = Date.now();
      const candidates = [...document.querySelectorAll('a[href], button, [role="button"]')].filter(visible);
      if (!headerOK) syncHeader(candidates);
      if (!navOK) syncNav(candidates);
    }
    hideStrays();
    report();
  }
  // Coalesced to one pass per frame, and at most one full scan every 250 ms while a row is missing.
  function schedule() {
    if (pending || document.hidden) return;
    pending = true;
    const wait = 250 - (Date.now() - lastScan);
    if (wait > 0) setTimeout(() => requestAnimationFrame(sync), wait); else requestAnimationFrame(sync);
  }
  window.__quietfeedInstagramHeader = {
    press(kind) {
      sync();
      const control = controls[kind] || links[kind];
      if (!control) {
        if (kind === 'profile' && profilePath) { location.assign(profilePath); return true; }
        return false;
      }
      // Instagram's + opens its Post / Reel / Story menu on touch and pointer events, not a plain click.
      // The menu renders outside the hidden row, just below QuietFeed's header; choosing an option there is
      // a real tap, so Instagram's photo picker may open. If no menu appears, Instagram's own row is shown
      // for a few seconds so the next tap reaches its + directly.
      if (kind === 'create' && header) {
        const before = document.querySelectorAll('[role="dialog"], [role="menu"]').length;
        const pressedHeader = header;
        const pressedPath = location.pathname;
        tap(control);
        setTimeout(() => {
          if (header !== pressedHeader || !pressedHeader.isConnected || location.pathname !== pressedPath) return;
          const menus = [...document.querySelectorAll('[role="dialog"], [role="menu"]')]
            .filter(d => d.getBoundingClientRect().height > 0);
          if (menus.length > 0 && document.querySelectorAll('[role="dialog"], [role="menu"]').length >= before) return;
          header.removeAttribute(headerMarker);
          revealed = true;
          clearTimeout(revealTimer);
          revealTimer = setTimeout(() => {
            revealed = false;
            if (header === pressedHeader && pressedHeader.isConnected && location.pathname === pressedPath) pressedHeader.setAttribute(headerMarker, '');
            schedule();
          }, 8000);
        }, 450);
        return true;
      }
      control.click();
      return true;
    }
  };
  // Copies of replaced rows are hidden on the next frame (cheap: a handful of icons), so they never
  // flash while the throttled full scan waits.
  let strayPending = false;
  function scheduleStrays() {
    if (strayPending || document.hidden) return;
    strayPending = true;
    requestAnimationFrame(() => { strayPending = false; hideStrays(); });
  }
  new MutationObserver(() => { scheduleStrays(); schedule(); }).observe(document.documentElement, { childList: true, subtree: true, attributes: true,
    attributeFilter: ['aria-label', 'title', 'href'] });
  addEventListener('resize', schedule, { passive: true });
  document.addEventListener('visibilitychange', () => {
    if (!document.hidden) {
      pending = false;
      strayPending = false;
      schedule();
    }
  });
  addEventListener('pageshow', schedule);
  addEventListener('popstate', schedule);
  addEventListener('hashchange', schedule);
  // Instagram can change routes without a popstate event or a DOM mutation.
  for (const name of ['pushState', 'replaceState']) {
    const original = history[name];
    if (typeof original !== 'function') continue;
    history[name] = function () {
      const result = original.apply(this, arguments);
      markReels();
      schedule();
      return result;
    };
  }
  sync();
})();