// QuietFeed for YouTube on Samsung TV. Built by build.js; edit src/ and QuietFeedFireTV, not this file.
(function () {
if (window.__quietFeedTizen || window.top !== window || !/(^|\.)youtube\.com$/.test(location.hostname)) return;
window.__quietFeedTizen = true;
// What the native side does on Fire TV: keeps switches, history and saves, and receives the scripts' messages.
(function () {
  var KEY = 'quietfeed.youtube';
  var ID = /^[A-Za-z0-9_-]{11}$/;
  var data = { hideShorts: true, skipAds: true, history: [], saved: [] };
  // Kept from before the page's scripts run: History.js and the engine wrap JSON.parse later.
  try {
    var saved = JSON.parse(localStorage.getItem(KEY) || '{}');
    for (var k in data) if (saved && typeof saved[k] === typeof data[k] && Array.isArray(saved[k]) === Array.isArray(data[k])) data[k] = saved[k];
  } catch (e) {}
  try {
    var pending = JSON.parse(sessionStorage.getItem('__qfPending') || 'null');
    sessionStorage.removeItem('__qfPending');
    if (pending && ID.test(pending.v) && pending.t > 0) window.__qfResume = pending;
  } catch (e) {}
  function save() { try { localStorage.setItem(KEY, JSON.stringify(data)); } catch (e) {} }
  function without(list, id) { return list.filter(function (v) { return v.id !== id; }); }

  var store = window.__qfStore = {
    current: null,
    get: function (key) { return data[key]; },
    set: function (key, value) { data[key] = value; save(); },
    /** Started, not nearly finished, and long enough to be worth resuming. */
    resumable: function () { return data.history.filter(function (v) { return v.d > 60 && v.t >= 10 && v.t / v.d < 0.95; }); },
    isSaved: function (id) { return data.saved.some(function (v) { return v.id === id; }); },
    toggleSaved: function (v) { data.saved = store.isSaved(v.id) ? without(data.saved, v.id) : [v].concat(data.saved).slice(0, 200); save(); },
    clearHistory: function () { data.history = []; save(); }
  };

  function receive(m) {
    if (m.type === 'idle') { store.current = null; return; }
    if (m.type !== 'playback' || !ID.test(m.v)) return;
    var known = data.history.filter(function (v) { return v.id === m.v; })[0] || {};
    store.current = { id: m.v, title: m.title || known.title || '', by: m.author || known.by || '', t: m.t || 0, d: m.d || 0 };
    data.history = [store.current].concat(without(data.history, m.v)).slice(0, 40);
    save();
  }
  try {
    if (!window.webkit) window.webkit = {};
    window.webkit.messageHandlers = { stillfeed: { postMessage: receive } };
  } catch (e) {}
})();

// Stillfeed filter engine. Bundled with the app and reviewed with each release.
// It takes rules as DATA (selectors, URL patterns, text patterns, one action from a
// fixed set) and never evaluates code that arrives from the server.
// Actions: hide | remove | redirect | block_navigation | disable_scroll
//          | skip_ads | autohide_top | autohide_bottom | click
(function () {
  'use strict';
  if (window.__stillfeed) return;

  var STYLE_ID = 'stillfeed-style';
  var HIDDEN = 'data-stillfeed-hidden';
  // Marks elements a plain CSS rule hides once they've been counted for weekly insights.
  var COUNTED = 'data-stillfeed-counted';
  // Marks buttons a `click` rule has already pressed, so each is pressed once.
  var CLICKED = 'data-stillfeed-clicked';
  var SINGLE = 'stillfeed-single';
  var state = {
    rules: [],
    locked: false,
    lastPath: null,
    timer: null,
    scanRoots: [],
    scanFull: false,
    observer: null,
    adTimer: null,
    adCheckTimer: null,
    adMedia: null
  };

  function post(msg) {
    try { window.webkit.messageHandlers.stillfeed.postMessage(msg); } catch (e) { /* not in the app */ }
  }
  function navigate(url) {
    if (typeof window.__stillfeedNavigate === 'function') return window.__stillfeedNavigate(url);
    window.location.replace(url);
  }
  function compile(list, flags) {
    return (list || []).map(function (p) {
      try { return new RegExp(p, flags || ''); } catch (e) { return null; }
    }).filter(Boolean);
  }
  function normalise(raw) {
    return (raw || []).map(function (r) {
      return {
        key: r.key, action: r.action,
        selectors: (r.selectors || []).filter(validSelector),
        url: compile(r.url_patterns),
        text: compile(r.text_matches, 'i'),
        redirectTo: r.redirect_to || '/'
      };
    });
  }
  function validSelector(s) {
    try { document.createDocumentFragment().querySelector(s); return true; } catch (e) { return false; }
  }
  function currentPath() { return window.location.pathname + window.location.search; }
  function firstMatch(list, path) {
    for (var i = 0; i < list.length; i++) if (list[i].test(path)) return list[i];
    return null;
  }

  // Where a path should go instead: a URL string, or null to leave it alone.
  function destinationFor(path) {
    for (var i = 0; i < state.rules.length; i++) {
      var r = state.rules[i];
      if (r.action !== 'redirect' && r.action !== 'block_navigation') continue;
      var re = firstMatch(r.url, path);
      if (!re) continue;
      var target = r.action === 'redirect' ? path.replace(re, r.redirectTo) : '/';
      if (target !== path) return target;
    }
    return null;
  }

  // CSS for plain hide rules. Injected first so nothing flashes on screen.
  function writeStyle() {
    var css = '[' + HIDDEN + ']{display:none!important}' +
      'html.' + SINGLE + ',html.' + SINGLE + ' body{overscroll-behavior:none!important}';
    state.rules.forEach(function (r) {
      if ((r.action === 'hide' || r.action === 'remove') && r.selectors.length && !r.text.length) {
        css += r.selectors.join(',') + '{display:none!important}';
      }
    });
    var el = document.getElementById(STYLE_ID);
    if (!el) {
      el = document.createElement('style');
      el.id = STYLE_ID;
      (document.head || document.documentElement).appendChild(el);
    }
    el.textContent = css;
  }

  // Rules that hide a container only when its text matches (e.g. a "suggested" label).
  function hasScanRules() {
    return state.rules.some(function (r) {
      return r.selectors.length && (r.action === 'hide' || r.action === 'remove' || r.action === 'click');
    });
  }
  function candidates(selector, roots) {
    if (!roots || !roots.length) return document.querySelectorAll(selector);
    var found = [];
    roots.forEach(function (root) {
      if (!root || root.nodeType !== 1) return;
      try { if (root.matches(selector)) found.push(root); } catch (e) {}
      try { found.push.apply(found, root.querySelectorAll(selector)); } catch (e) {}
    });
    return found;
  }
  // Click rules and text rules whose selector reaches an ancestor with :has() must inspect the
  // whole document: a reused pop-up's button, or a container whose text changes, isn't a new
  // subtree. Every other hide/remove rule only needs the subtrees that were just added.
  function needsDocumentScope(r) {
    if (r.action === 'click') return true;
    return r.text.length > 0 && r.selectors.some(function (s) { return s.indexOf(':has(') !== -1; });
  }
  function scan() {
    state.timer = null;
    var roots = state.scanRoots;
    var full = state.scanFull;
    state.scanRoots = [];
    state.scanFull = false;
    var hidden = 0;
    state.rules.forEach(function (r) {
      if (!r.selectors.length) return;
      if (r.action === 'click') {
        // Presses a button whose own label matches, e.g. "Not now" on an "open the app" pop-up.
        // Pressing lets the site close its pop-up itself; hiding a modal with CSS instead leaves
        // the rest of the page blocked from taps. Sites reuse the same pop-up, so a button is
        // pressed again whenever it's showing, at most once a second.
        // A reusable dialog can become visible without replacing its button, so click rules
        // intentionally inspect the document. Hide/remove rules stay scoped to added subtrees
        // unless they are :has() text rules (see needsDocumentScope).
        var buttons = document.querySelectorAll(r.selectors.join(','));
        var now = Date.now();
        for (var b = 0; b < buttons.length; b++) {
          var button = buttons[b];
          if (!button.getClientRects().length) continue;
          if (now - Number(button.getAttribute(CLICKED) || 0) < 1000) continue;
          if (!firstMatch(r.text, (button.textContent || '').trim())) continue;
          button.setAttribute(CLICKED, String(now));
          button.click();
        }
        return;
      }
      if (r.action !== 'hide' && r.action !== 'remove') return;
      // A batch that added no elements has nothing for a subtree rule to inspect.
      var documentScope = full || needsDocumentScope(r);
      if (!documentScope && !roots.length) return;
      var nodes = candidates(r.selectors.join(','), documentScope ? null : roots);
      if (!r.text.length) {
        // Plain CSS already hides these (writeStyle); count each one once for weekly insights.
        // Results come in document order, so an outer match is marked before anything inside it,
        // and an ad slot inside its already-counted feed item isn't counted twice.
        for (var j = 0; j < nodes.length; j++) {
          var node = nodes[j];
          if (node.hasAttribute(COUNTED)) continue;
          var insideCounted = node.parentElement && node.parentElement.closest('[' + COUNTED + ']');
          node.setAttribute(COUNTED, '');
          if (!insideCounted) hidden++;
        }
        return;
      }
      for (var i = 0; i < nodes.length; i++) {
        var n = nodes[i];
        if (n.hasAttribute(HIDDEN)) continue;
        var text = (n.textContent || '').slice(0, 400);
        if (!firstMatch(r.text, text)) continue;
        // Changing a switch unhides and rescans everything; count each post only the first time.
        var firstTime = !n.hasAttribute(COUNTED);
        n.setAttribute(COUNTED, '');
        if (r.action === 'remove') n.remove(); else n.setAttribute(HIDDEN, r.key);
        if (firstTime) hidden++;
      }
    });
    if (hidden) post({ type: 'hidden', count: hidden });
  }
  // Called without roots for a full pass (boot, rule changes, DOMContentLoaded); with roots
  // for a mutation batch, which may be empty when only click rules need a look.
  function scheduleScan(roots) {
    if (!hasScanRules()) return;
    if (roots && !roots.length && !state.rules.some(needsDocumentScope)) return;
    if (roots) state.scanRoots.push.apply(state.scanRoots, roots); else state.scanFull = true;
    if (state.timer === null) state.timer = setTimeout(scan, 50);
  }
  function unhideAll() {
    var nodes = document.querySelectorAll('[' + HIDDEN + ']');
    for (var i = 0; i < nodes.length; i++) nodes[i].removeAttribute(HIDDEN);
  }

  // Streaming services can serve playback ads from the same media hosts as the selected
  // program, so request blocking alone cannot distinguish them. Detect the player state and
  // site-owned ad controls before changing playback.
  function isVisible(node) {
    return !!(node && node.getClientRects().length && getComputedStyle(node).visibility !== 'hidden');
  }

  function queryDeep(selector, root) {
    root = root || document;
    var match = root.querySelector(selector);
    if (match) return match;
    var elements = root.querySelectorAll('*');
    for (var i = 0; i < elements.length; i++) {
      if (!elements[i].shadowRoot) continue;
      match = queryDeep(selector, elements[i].shadowRoot);
      if (match) return match;
    }
    return null;
  }

  function queryDeepVisible(selector, root) {
    root = root || document;
    var matches = root.querySelectorAll(selector);
    for (var i = 0; i < matches.length; i++) {
      if (isVisible(matches[i])) return matches[i];
    }
    var elements = root.querySelectorAll('*');
    for (var j = 0; j < elements.length; j++) {
      if (!elements[j].shadowRoot) continue;
      var match = queryDeepVisible(selector, elements[j].shadowRoot);
      if (match) return match;
    }
    return null;
  }

  function findVisibleControlByText(pattern, root) {
    root = root || document;
    var controls = root.querySelectorAll('button, [role="button"]');
    for (var i = 0; i < controls.length; i++) {
      var control = controls[i];
      var label = (control.getAttribute('aria-label') || control.textContent || '').trim();
      if (pattern.test(label) && isVisible(control)) return control;
    }
    var elements = root.querySelectorAll('*');
    for (var j = 0; j < elements.length; j++) {
      if (!elements[j].shadowRoot) continue;
      var match = findVisibleControlByText(pattern, elements[j].shadowRoot);
      if (match) return match;
    }
    return null;
  }

  function findPrimeAdLabel(root) {
    root = root || document;
    var candidates = root.querySelectorAll('[aria-label], [data-testid], span, p');
    var labelPattern = /^(ad|advertisement)(\s+\d+\s+of\s+\d+)?(?:\s*(?:[·•|\-]\s*)?\d{1,2}:\d{2})?(?:\s+(?:remaining|left))?$/i;
    for (var i = 0; i < candidates.length; i++) {
      var candidate = candidates[i];
      var testID = candidate.getAttribute('data-testid') || '';
      var label = candidate.getAttribute('aria-label') || (candidate.textContent || '').trim();
      if ((/ad[-_](timer|indicator|break)/i.test(testID) || labelPattern.test(label)) && isVisible(candidate)) {
        return candidate;
      }
    }
    var elements = root.querySelectorAll('*');
    for (var j = 0; j < elements.length; j++) {
      if (!elements[j].shadowRoot) continue;
      var match = findPrimeAdLabel(elements[j].shadowRoot);
      if (match) return match;
    }
    return null;
  }

  function findSpotifyAdLabel(root) {
    root = root || document;
    var candidates = root.querySelectorAll(
      '[data-testid="context-item-info-ad-subtitle"], [data-testid="ad-banner"], ' +
      '[data-testid="now-playing-widget"] [data-testid="context-item-info-title"], ' +
      '[data-testid*="ad" i], [aria-label*="advertisement" i], [aria-label="Ad" i]'
    );
    for (var i = 0; i < candidates.length; i++) {
      var candidate = candidates[i];
      var testID = candidate.getAttribute('data-testid') || '';
      var label = (candidate.getAttribute('aria-label') || candidate.textContent || '').trim();
      var hasAdTestID = /(^|[-_])(ad|advertisement)([-_]|$)/i.test(testID);
      var isTrackTitle = testID === 'context-item-info-title';
      var hasAdLabel = isTrackTitle
        ? /^(ad|advertisement|sponsored)$/i.test(label)
        : /^(ad|advertisement|sponsored)(\b|\s|$)/i.test(label);
      if ((hasAdTestID || hasAdLabel) && isVisible(candidate)) return candidate;
    }
    return null;
  }

  function restoreMedia() {
    if (!state.adMedia) return;
    var saved = state.adMedia;
    if (saved.media) {
      saved.media.defaultPlaybackRate = saved.defaultRate;
      saved.media.playbackRate = saved.rate;
      saved.media.muted = saved.muted;
    }
    state.adMedia = null;
  }

  function skipPlaybackAd() {
    // Runs every 200ms. Walking every element (for shadow roots and text labels) is only
    // needed on Prime Video; on other sites a plain lookup finds the player and its ad UI.
    var isPrimeVideo = /(^|\.)(primevideo\.com|amazon\.[a-z.]+)$/.test(location.hostname);
    var find = isPrimeVideo ? queryDeep : function (selector, root) { return (root || document).querySelector(selector); };
    var player = find(
      '#movie_player, .html5-video-player, #dv-web-player, ' +
      '[class*="atvwebplayersdk-player"], [class~="ad-showing"], [class~="ad-interrupting"]'
    );
    var scope = player || document;
    var adControl = find(
      '.ytp-ad-player-overlay, .ytp-ad-text, .ytp-ad-preview-text, ' +
      '.ytp-ad-simple-ad-badge, .ytp-ad-skip-button-container, ' +
      '[class*="adtimeindicator"], [class*="ad-time-indicator"], ' +
      '[class*="ad-timer"], [data-testid*="ad-timer"], ' +
      '[data-testid="context-item-info-ad-subtitle"], [data-testid="ad-banner"], ' +
      '[class*="ad-showing"], [class*="ad-interrupting"]', scope
    );
    var classes = player && player.classList;
    var isAd = !!(classes && (classes.contains('ad-showing') ||
      classes.contains('ad-interrupting'))) || isVisible(adControl);
    if (!isAd && isPrimeVideo) isAd = !!findPrimeAdLabel(scope);
    if (!isAd && /(^|\.)spotify\.com$/.test(location.hostname)) isAd = !!findSpotifyAdLabel(scope);

    if (!isAd) { restoreMedia(); return; }

    var skipSelector =
      '.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button, ' +
      '.ytp-ad-skip-button-slot button, button[class*="skip" i], ' +
      '[class*="ad-skip-button"], [class*="skipelement-button"], ' +
      '[data-testid*="skip-ad" i], button[aria-label*="skip ad" i], ' +
      '[role="button"][aria-label*="skip ad" i], button[aria-label*="skip advertisement" i], ' +
      '[data-testid*="skip-button" i], [data-testid*="skipButton"], ' +
      '[class*="skipElement" i] button, [class*="skipElement" i][role="button"]';
    var skip = queryDeepVisible(skipSelector, scope) ||
      findVisibleControlByText(/^(skip|skip ad|skip ads|skip advertisement|skip advertisements)(\s+now)?$/i, scope);
    if (skip) skip.click();

    if (isPrimeVideo) {
      // Prime owns the ad-to-content handoff. Muting, play(), seeking, or changing the rate on
      // its media element can freeze the countdown in WKWebView, so only press its real skip UI.
      restoreMedia();
      return;
    }

    var media = find('video, audio', scope) || find('video, audio');
    if (!media) return;
    if (!state.adMedia || state.adMedia.media !== media) {
      restoreMedia();
      state.adMedia = {
        media: media,
        defaultRate: media.defaultPlaybackRate,
        rate: media.playbackRate,
        muted: media.muted
      };
    }
    // Seeking removes most ads immediately. Fast, silent playback is the fallback for
    // streams that reject seeking until their skip threshold has elapsed.
    var isSpotify = /(^|\.)spotify\.com$/.test(location.hostname);
    if (!isPrimeVideo && isFinite(media.duration) && media.duration > 0) {
      try { media.currentTime = Math.max(0, media.duration - 0.05); } catch (e) {}
    }
    media.muted = true;
    if (!isSpotify) {
      try { media.playbackRate = 16; } catch (e) { media.playbackRate = 2; }
    }
    if (media.paused) media.play().catch(function () {});
  }

  // Ads only play through a media element, so with none on the page there is nothing to check.
  // Spotify is the exception: its player audio is not in the DOM, and its ads are found by
  // their labels. Both lookups are live collections, so this costs almost nothing.
  function mightBePlayingAd() {
    if (/(^|\.)spotify\.com$/.test(location.hostname)) return true;
    return document.getElementsByTagName('video').length > 0 || document.getElementsByTagName('audio').length > 0;
  }
  var AD_CHECK_INTERVAL = 500;
  var lastAdCheck = 0;
  function checkForAd() {
    state.adCheckTimer = null;
    lastAdCheck = Date.now();
    if (!mightBePlayingAd()) { restoreMedia(); return; }
    skipPlaybackAd();
  }
  // Page changes ask for a check, at most once per AD_CHECK_INTERVAL. YouTube changes its DOM
  // many times a second while scrolling or playing, and each check queries the whole player.
  function scheduleAdCheck() {
    if (state.adCheckTimer !== null) return;
    var wait = Math.max(100, AD_CHECK_INTERVAL - (Date.now() - lastAdCheck));
    state.adCheckTimer = setTimeout(checkForAd, wait);
  }

  function updateAdSkipping() {
    var enabled = state.rules.some(function (r) { return r.action === 'skip_ads'; });
    if (enabled && state.adTimer === null) {
      checkForAd();
      // One quick follow-up catches players initialized just after document start. Thereafter,
      // mutations drive checks and this low-frequency timer is only a safety net.
      state.adCheckTimer = setTimeout(checkForAd, 200);
      state.adTimer = setInterval(function () {
        if (state.adCheckTimer === null && Date.now() - lastAdCheck >= 900) checkForAd();
      }, 1000);
    } else if (!enabled && state.adTimer !== null) {
      clearInterval(state.adTimer);
      state.adTimer = null;
      if (state.adCheckTimer !== null) clearTimeout(state.adCheckTimer);
      state.adCheckTimer = null;
      restoreMedia();
    }
  }

  // MARK: autohide_top / autohide_bottom
  // While the person scrolls down, slide the site's own top and/or bottom bar out of view so
  // the page fills the screen; scrolling up, reaching the top, or a new page brings them back.
  // The bars are found by what's pinned to the screen edge rather than by site-specific
  // selectors, so it works on any platform. Anything taller than a fifth of the screen is left
  // alone (YouTube's pinned video player, dialogs). Moving them with `translate` doesn't change
  // the page's layout, so hiding can't shift the scroll position.
  var chrome = { hidden: false, lastY: 0, run: 0, bars: [] };

  function chromeEdges() {
    var edges = { top: false, bottom: false };
    state.rules.forEach(function (r) {
      if (r.action === 'autohide_top') edges.top = true;
      if (r.action === 'autohide_bottom') edges.bottom = true;
    });
    return edges;
  }
  function pinnedBarsAt(y) {
    var found = [];
    var nearTop = y < window.innerHeight / 2;
    function add(el) {
      if (!el || found.indexOf(el) !== -1) return;
      var box = el.getBoundingClientRect();
      var touchesEdge = nearTop ? box.top <= 8 : box.bottom >= window.innerHeight - 8;
      if (box.height > 0 && box.height < window.innerHeight * 0.2 && touchesEdge) found.push(el);
    }
    [0.15, 0.5, 0.85].forEach(function (fx) {
      var el = document.elementFromPoint(window.innerWidth * fx, y);
      while (el && el !== document.body && el !== document.documentElement) {
        var position = window.getComputedStyle(el).position;
        if (position === 'fixed' || position === 'sticky') { add(el); break; }
        el = el.parentElement;
      }
    });
    var selectors = nearTop
      // YouTube Music draws its bar's background and divider as separate pinned layers.
      ? 'header,[role="banner"],ytm-mobile-topbar-renderer,ytmusic-nav-bar,#nav-bar-background,#nav-bar-divider'
      : 'footer,nav,[role="navigation"],ytm-pivot-bar-renderer,ytmusic-player-bar';
    document.querySelectorAll(selectors).forEach(add);
    return found;
  }
  function hideChrome() {
    var edges = chromeEdges();
    chrome.bars = [];
    if (edges.top) pinnedBarsAt(2).forEach(function (el) { chrome.bars.push({ el: el, offset: '0 -110%' }); });
    if (edges.bottom) pinnedBarsAt(window.innerHeight - 2).forEach(function (el) { chrome.bars.push({ el: el, offset: '0 110%' }); });
    chrome.bars.forEach(function (bar) {
      bar.el.style.setProperty('transition', 'translate 0.25s ease', 'important');
      bar.el.style.setProperty('translate', bar.offset, 'important');
    });
    // Pages often create their navigation after the script boots. Keep retrying until
    // at least one matching bar exists instead of recording a false hidden state.
    chrome.hidden = chrome.bars.length > 0;
  }
  function showChrome() {
    chrome.bars.forEach(function (bar) { bar.el.style.removeProperty('translate'); });
    chrome.bars = [];
    chrome.hidden = false;
  }
  function chromeScrolled(event) {
    var target = event && event.target;
    var isDocumentScroll = !target || target === document || target === document.documentElement || target === document.body;
    var y = isDocumentScroll ? window.scrollY : (target.scrollTop || 0);
    var delta = y - chrome.lastY;
    chrome.lastY = y;
    var edges = chromeEdges();
    if (!edges.top && !edges.bottom) { if (chrome.hidden) showChrome(); return; }
    // Same feel as QuietFeed's own bar: ~30pt down hides, ~40pt up or near the top shows.
    chrome.run = (delta >= 0) === (chrome.run >= 0) ? chrome.run + delta : delta;
    if (y < 40 || chrome.run < -40) {
      if (chrome.hidden) showChrome();
    } else if (chrome.run > 30) {
      if (!chrome.hidden) hideChrome();
    }
  }

  function checkLocation() {
    var path = currentPath();
    state.lastPath = path;
    if (chrome.hidden) showChrome();
    var dest = destinationFor(path);
    if (dest) {
      post({ type: 'blocked', path: window.location.pathname });
      navigate(dest);
      return;
    }
    var lock = false;
    state.rules.forEach(function (r) {
      if (r.action === 'disable_scroll' && firstMatch(r.url, path)) lock = true;
    });
    state.locked = lock;
    document.documentElement.classList.toggle(SINGLE, lock);
  }

  function isTyping(t) {
    return t && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName || ''));
  }
  function blockScroll(e) { if (state.locked && e.cancelable) e.preventDefault(); }
  function blockKeys(e) {
    if (!state.locked || isTyping(e.target)) return;
    if (['ArrowDown', 'ArrowUp', 'PageDown', 'PageUp', ' '].indexOf(e.key) !== -1) e.preventDefault();
  }
  // Stop taps on links to blocked places before the site's router sees them.
  function interceptClick(e) {
    var a = e.target && e.target.closest ? e.target.closest('a[href]') : null;
    if (!a) return;
    var url;
    try { url = new URL(a.getAttribute('href'), window.location.href); } catch (err) { return; }
    if (url.origin !== window.location.origin) return;
    var dest = destinationFor(url.pathname + url.search);
    if (!dest) return;
    e.preventDefault();
    e.stopPropagation();
    post({ type: 'blocked', path: url.pathname });
    navigate(dest);
  }

  function hookHistory() {
    ['pushState', 'replaceState'].forEach(function (name) {
      var original = window.history[name];
      window.history[name] = function () {
        var out = original.apply(this, arguments);
        checkLocation();
        return out;
      };
    });
    window.addEventListener('popstate', checkLocation);
    // History hooks handle normal SPA navigation. This is only a fallback for sites that mutate
    // location without using those hooks, so it need not wake the page twice a second.
    setInterval(function () { if (currentPath() !== state.lastPath) checkLocation(); }, 2000);
  }

  function apply(raw) {
    state.rules = normalise(raw);
    writeStyle();
    checkLocation();
    updateAdSkipping();
    scheduleScan();
    // Separate header/footer scrolling modes start visible and react to the next scroll.
    if (chrome.hidden) showChrome();
  }

  window.__stillfeed = {
    boot: function (raw) {
      apply(raw);
      hookHistory();
      window.addEventListener('wheel', blockScroll, { capture: true, passive: false });
      window.addEventListener('touchmove', blockScroll, { capture: true, passive: false });
      window.addEventListener('keydown', blockKeys, true);
      document.addEventListener('click', interceptClick, true);
      // Scroll does not bubble, so capture on document to see the nested scrollers used by
      // YouTube, YouTube Music, Instagram, and Prime Video.
      document.addEventListener('scroll', chromeScrolled, { capture: true, passive: true });
      state.observer = new MutationObserver(function (records) {
        // One scan per batch: a node added twice, or inside another added node, is only queued once.
        var seen = new Set();
        var roots = [];
        function add(el) { if (!seen.has(el)) { seen.add(el); roots.push(el); } }
        records.forEach(function (record) {
          var addsText = false;
          record.addedNodes.forEach(function (node) {
            if (node.nodeType === 1) add(node); else if (node.nodeType === 3) addsText = true;
          });
          // Text added to an existing element can complete a text match on that element.
          if (addsText && record.target.nodeType === 1) add(record.target);
        });
        scheduleScan(roots);
        if (state.adTimer !== null) scheduleAdCheck();
      });
      state.observer.observe(document.documentElement, { childList: true, subtree: true });
      document.addEventListener('DOMContentLoaded', function () { writeStyle(); scheduleScan(); });
    },
    update: function (raw) { unhideAll(); apply(raw); }
  };
})();

if (window.__qfStore.get('skipAds')) (function () {
  var rules = [{"platform_id":"youtube","key":"skip_ads","title":"Skip ads","action":"skip_ads","selectors":[],"url_patterns":[],"text_matches":[],"is_pro":false,"default_on":true}];
  function boot() { window.__stillfeed.boot(rules); }
  if (document.documentElement) return boot();
  new MutationObserver(function (_, o) { if (document.documentElement) { o.disconnect(); boot(); } }).observe(document, { childList: true });
})();
window.__qfYtTvOptions = { hideShorts: window.__qfStore.get('hideShorts'), stripAds: window.__qfStore.get('skipAds') };
// QuietFeed for YouTube's TV interface (Fire TV only).
//
// YouTube and YouTube Music open in youtube.com/tv, the interface YouTube's own TV apps use, so
// they look and drive exactly like the app. Its page structure differs from the mobile site the
// shared rules describe, so Shorts are removed from YouTube's data instead, before the interface
// draws anything: every Short is marked by the same keys (reelWatchEndpoint and friends) on every
// YouTube client, so this doesn't depend on layout. FilterEngine.js strips ads from data read with
// JSON.parse and fetch; this also covers XHR responses read as JSON, which the TV interface can use.
//
// Configured by window.__qfYtTvOptions = { hideShorts: bool, stripAds: bool } before this runs.
(function () {
  if (window.__qfYtTv || window.top !== window) return;
  window.__qfYtTv = true;
  var options = window.__qfYtTvOptions || {};
  if (!options.hideShorts && !options.stripAds) return;

  var SHORTS = ['reelWatchEndpoint', 'reelShelfRenderer', 'reelItemRenderer',
                'shortsLockupViewModel', 'shortsLockupViewModelV2'];
  // The same keys FilterEngine.js strips.
  var ADS = ['adPlacements', 'playerAds', 'adSlots', 'adBreakHeartbeatParams',
             'adBreakParams', 'adParams', 'adPlacementRenderer', 'linearAdSequenceRenderer'];
  var MAX_DEPTH = 80;
  var OK = 0, SHORT = 1, EMPTIED = 2;

  // A list entry is a one-key wrapper such as { tileRenderer: {...} } or { shelfRenderer: {...} }.
  function isEntry(value) {
    if (!value || typeof value !== 'object' || Array.isArray(value)) return false;
    var keys = Object.keys(value);
    return keys.length === 1 || (keys.length === 2 && keys.indexOf('trackingParams') !== -1);
  }

  // Removes Short entries from lists. Returns SHORT if `value` itself is (or now only holds) Shorts,
  // EMPTIED if it's a list that held nothing but Shorts, OK otherwise.
  function clean(value, depth) {
    if (!value || typeof value !== 'object' || depth > MAX_DEPTH) return OK;
    if (Array.isArray(value)) {
      var before = value.length;
      for (var i = value.length - 1; i >= 0; i--) {
        if (clean(value[i], depth + 1) !== OK && isEntry(value[i])) value.splice(i, 1);
      }
      return before > 0 && value.length === 0 ? EMPTIED : OK;
    }
    var result = OK;
    if (options.stripAds) {
      for (var a = 0; a < ADS.length; a++) if (ADS[a] in value) { try { delete value[ADS[a]]; } catch (e) {} }
    }
    for (var key in value) {
      if (!Object.prototype.hasOwnProperty.call(value, key)) continue;
      if (options.hideShorts && SHORTS.indexOf(key) !== -1) { result = SHORT; continue; }
      if (clean(value[key], depth + 1) !== OK) result = SHORT;
    }
    return result;
  }

  function sanitize(data) {
    if (data && typeof data === 'object' && !Array.isArray(data) && 'responseContext' in data) {
      try { clean(data, 0); } catch (e) { /* leave the response as it came */ }
    }
    return data;
  }

  var parse = JSON.parse;
  JSON.parse = function () { return sanitize(parse.apply(this, arguments)); };

  if (window.Response && Response.prototype.json) {
    var json = Response.prototype.json;
    Response.prototype.json = function () { return json.apply(this, arguments).then(sanitize); };
  }

  var descriptor = Object.getOwnPropertyDescriptor(XMLHttpRequest.prototype, 'response');
  if (descriptor && descriptor.get) {
    Object.defineProperty(XMLHttpRequest.prototype, 'response', {
      configurable: true,
      get: function () {
        var value = descriptor.get.call(this);
        return this.responseType === 'json' ? sanitize(value) : value;
      }
    });
  }
})();

// QuietFeed history for YouTube's TV interface (Fire TV only).
//
// Reports which video is playing and how far along it is, so Home can show Continue and the menu can
// save a video to Watch Later. It only reads: the address (#/watch?v=…), the <video> element, and the
// title and channel in YouTube's own player data. The one thing it changes is the start position of a
// video opened from Continue: window.__qfResume = { v, t, token }, applied once.
//
// Messages: { type: 'playback', v, title, author, t, d } while watching, { type: 'idle' } after.
(function () {
  if (window.__qfHistory || window.top !== window) return;
  window.__qfHistory = true;

  var EVERY_MS = 5000;
  var ID = /^[A-Za-z0-9_-]{11}$/;
  var details = {};            // video id -> { title, author }
  var order = [];
  var watching = null;

  function post(message) {
    try { window.webkit.messageHandlers.stillfeed.postMessage(message); } catch (e) {}
  }

  // MARK: Titles, from the player response YouTube loads for each video

  function note(data) {
    try {
      var d = data && typeof data === 'object' && data.videoDetails;
      if (d && ID.test(d.videoId) && typeof d.title === 'string' && !details[d.videoId]) {
        details[d.videoId] = { title: d.title, author: String(d.author || '') };
        order.push(d.videoId);
        if (order.length > 60) delete details[order.shift()];
      }
    } catch (e) {}
    return data;
  }

  var parse = JSON.parse;
  JSON.parse = function () { return note(parse.apply(this, arguments)); };
  if (window.Response && Response.prototype.json) {
    var json = Response.prototype.json;
    Response.prototype.json = function () { return json.apply(this, arguments).then(note); };
  }

  function describe(id) {
    if (details[id]) return details[id];
    try {
      var data = document.querySelector('.html5-video-player').getVideoData();
      if (data.video_id === id && data.title) return { title: data.title, author: data.author || '' };
    } catch (e) {}
    return { title: '', author: '' };
  }

  // MARK: What is playing

  function currentId() {
    try {
      var url = new URL(location.hash.slice(1), location.origin);
      var id = url.searchParams.get('v');
      return url.pathname === '/watch' && ID.test(id) ? id : null;
    } catch (e) { return null; }
  }

  // Just after switching videos the address is already the new one while the player still holds the old.
  function playerIsOn(id) {
    try {
      var loaded = document.querySelector('.html5-video-player').getVideoData().video_id;
      return !loaded || loaded === id;
    } catch (e) { return true; }
  }

  function showingAd() {
    return !!document.querySelector('.html5-video-player.ad-showing, .html5-video-player.ad-interrupting');
  }

  function report() {
    var id = currentId();
    if (!id) {
      if (watching) { watching = null; post({ type: 'idle' }); }
      return;
    }
    watching = id;
    var video = document.querySelector('video');
    if (!video || showingAd() || !playerIsOn(id) || !(video.currentTime > 0)) return;
    resume(id, video);
    var info = describe(id);
    post({
      type: 'playback', v: id, title: info.title, author: info.author,
      t: Math.floor(video.currentTime),
      d: isFinite(video.duration) ? Math.floor(video.duration) : 0   // a live stream has no end
    });
  }

  // MARK: Resume, once per open, and only if the video really started from the beginning

  function resumed(token) {
    try {
      if (sessionStorage.getItem('__qfResumed') === token) return true;
      sessionStorage.setItem('__qfResumed', token);
      return false;
    } catch (e) { return false; }
  }

  function resume(id, video) {
    var want = window.__qfResume;
    if (!want || want.v !== id || !isFinite(video.duration)) return;
    window.__qfResume = null;
    if (resumed(want.token) || video.currentTime > 20 || want.t < 10 || want.t > video.duration - 5) return;
    video.currentTime = want.t;
  }

  setInterval(report, EVERY_MS);
  ['playing', 'pause', 'seeked'].forEach(function (name) {
    document.addEventListener(name, function () { setTimeout(report, 50); }, true);
  });
  window.addEventListener('hashchange', function () { setTimeout(report, 300); });
})();

// QuietFeed's menu over YouTube: channel up (on every Samsung remote) or green opens it. While it is open the remote belongs to it.
(function () {
  var OPEN = [427, 404], DOWN = 428, BACK = [10009, 27], OK = 13;
  var SLEEP = [0, 15, 30, 45, 60, 90];
  var store = window.__qfStore, host = null, rows = [], at = 0, sleepAt = 0, sleepTimer = null, changed = false, down = {};

  var CSS = ':host{all:initial}*{box-sizing:border-box;margin:0}' +
    '.scrim{position:fixed;top:0;left:0;right:0;bottom:0;background:rgba(23,20,76,.45);font-family:"SamsungOneUI",Roboto,sans-serif;color:#17144c}' +
    '.panel{position:absolute;top:0;left:0;bottom:0;width:46vw;max-width:900px;padding:5vh 2.700vw;overflow:hidden;background:linear-gradient(135deg,#f9faff,#eff3ff 55%,#ece6ff)}' +
    'h1{font-size:4.400vh;font-weight:900}h2{font-size:3vh;font-weight:700;margin:3.200vh 0 1vh}p{font-size:2.400vh;color:#414574;margin:.4vh 0 2vh}' +
    '.row{display:flex;align-items:center;min-height:9vh;padding:1.300vh 1.600vw;margin-top:1.200vh;border-radius:2.600vh;background:rgba(255,255,255,.5)}' +
    '.row div{flex:1;min-width:0}.row b,.row small{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.row b{font-size:3vh}.row small{font-size:2.300vh;color:#414574;margin-top:.3vh}' +
    '.row em{font-style:normal;font-weight:700;font-size:2.700vh;color:#1845d9;margin-left:1.500vw}' +
    '.on{background:#fff;box-shadow:0 0 0 .55vh #1845d9,0 1.400vh 3vh rgba(0,92,226,.25)}' +
    'i{position:relative;width:9.200vh;height:5.400vh;border-radius:2.700vh;margin-left:1.500vw;background:rgba(23,20,76,.24)}i:after{content:"";position:absolute;top:.6vh;left:.6vh;width:4.200vh;height:4.200vh;border-radius:50%;background:#fff}i.yes{background:#1845d9}i.yes:after{left:4.400vh}' +
    '.bar{height:.6vh;border-radius:.3vh;background:rgba(23,20,76,.16);margin-top:.9vh}.bar span{display:block;height:100%;border-radius:.3vh;background:#1845d9}';

  // Built with createElement and textContent: YouTube's page refuses HTML strings, and titles are not ours.
  function el(tag, cls, text) { var n = document.createElement(tag); if (cls) n.className = cls; if (text) n.textContent = text; return n; }
  function clock(s) { var h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = ('0' + Math.floor(s % 60)).slice(-2); return h ? h + ':' + ('0' + m).slice(-2) + ':' + x : m + ':' + x; }

  function go(v, from) {
    close(true);
    // A fresh load, so the place is set on this video and never on the one still playing.
    try { sessionStorage.setItem('__qfPending', JSON.stringify({ v: v.id, t: from, token: String(Date.now()) })); } catch (e) {}
    location.hash = '#/watch?v=' + v.id;
    location.reload();
  }

  function build() {
    var panel = el('div', 'panel');
    rows = [];
    function row(title, detail, end, pick) {
      var r = el('div', 'row'), words = el('div');
      words.appendChild(el('b', '', title));
      if (detail) words.appendChild(el('small', '', detail));
      r.appendChild(words);
      if (typeof end === 'boolean') r.appendChild(el('i', end ? 'yes' : ''));
      else if (end) r.appendChild(el('em', '', end));
      r.pick = pick;
      rows.push(r);
      panel.appendChild(r);
      return words;
    }
    panel.appendChild(el('h1', '', 'QuietFeed'));
    panel.appendChild(el('p', '', 'YouTube, without the pull.'));
    var now = store.current;
    if (now) row(store.isSaved(now.id) ? 'Saved to Watch Later' : 'Save to Watch Later', now.title, '', function () { store.toggleSaved(now); draw(); });
    row('Sleep timer', 'Pauses the video when the time runs out.', sleepAt ? SLEEP[sleepAt] + ' min' : 'Off', function () {
      sleepAt = (sleepAt + 1) % SLEEP.length;
      clearTimeout(sleepTimer);
      if (sleepAt) sleepTimer = setTimeout(function () { sleepAt = 0; var v = document.querySelector('video'); if (v) v.pause(); }, SLEEP[sleepAt] * 60000);
      draw();
    });
    panel.appendChild(el('h2', '', 'Filters'));
    [['hideShorts', 'Hide Shorts', 'Removes Shorts before YouTube draws them.'], ['skipAds', 'Skip ads', 'Uses the same filter as QuietFeed on Fire TV.']].forEach(function (f) {
      row(f[1], f[2], store.get(f[0]), function () { store.set(f[0], !store.get(f[0])); changed = true; draw(); });
    });
    var resume = store.resumable().filter(function (v) { return !now || v.id !== now.id; }).slice(0, 6);
    if (resume.length) panel.appendChild(el('h2', '', 'Continue'));
    resume.forEach(function (v) {
      var words = row(v.title || 'YouTube video', v.by, clock(v.d - v.t) + ' left', function () { go(v, v.t); });
      var bar = el('div', 'bar'), fill = el('span');
      fill.style.width = Math.round(v.t / v.d * 100) + '%';
      bar.appendChild(fill); words.appendChild(bar);
    });
    var saved = store.get('saved').slice(0, 20);
    if (saved.length) panel.appendChild(el('h2', '', 'Watch Later'));
    saved.forEach(function (v) { row(v.title || 'YouTube video', v.by, v.d ? clock(v.d) : '', function () { go(v, 0); }); });
    if (store.get('history').length) row('Clear watch history', 'Empties Continue. Watch Later is kept.', '', function () { store.clearHistory(); draw(); });
    row('Close menu', changed ? 'YouTube reloads to apply your filters.' : '', '', function () { close(); });
    return panel;
  }

  function draw() {
    var scrim = host.shadowRoot.querySelector('.scrim'), old = scrim.firstChild, scroll = old ? old.scrollTop : 0;
    var panel = build();
    if (old) scrim.replaceChild(panel, old); else scrim.appendChild(panel);
    panel.scrollTop = scroll;
    select(Math.min(at, rows.length - 1));
  }

  function select(i) {
    if (rows[at]) rows[at].classList.remove('on');
    at = Math.max(0, Math.min(rows.length - 1, i));
    var r = rows[at], panel = r.parentNode;
    r.classList.add('on');
    var margin = panel.clientHeight * 0.14;
    if (at === 0) panel.scrollTop = 0;
    else if (r.offsetTop - margin < panel.scrollTop) panel.scrollTop = r.offsetTop - margin;
    else if (r.offsetTop + r.offsetHeight + margin > panel.scrollTop + panel.clientHeight) panel.scrollTop = r.offsetTop + r.offsetHeight + margin - panel.clientHeight;
  }

  function open() {
    if (host || !document.body) return;
    host = document.createElement('div');
    host.style.cssText = 'position:fixed;top:0;left:0;z-index:2147483647';
    var shadow = host.attachShadow({ mode: 'open' }), style = document.createElement('style');
    style.textContent = CSS;
    shadow.appendChild(style);
    shadow.appendChild(el('div', 'scrim'));
    document.body.appendChild(host);
    at = 0;
    draw();
  }

  function close(quiet) {
    if (host) host.remove();
    host = null;
    if (changed && !quiet) location.reload();
  }

  function stop(e) { e.preventDefault(); e.stopImmediatePropagation(); }
  window.addEventListener('keydown', function (e) {
    var key = e.keyCode;
    if (OPEN.indexOf(key) >= 0) { stop(e); down[key] = true; if (!e.repeat) { if (host) close(); else open(); } return; }
    if (!host) return;
    stop(e);
    down[key] = true;
    if (key === 38) select(at - 1);
    else if (key === 40) select(at + 1);
    else if (key === DOWN) select(at + 5);
    else if (key === OK && !e.repeat) rows[at].pick();
    else if (BACK.indexOf(key) >= 0) close();
  }, true);
  // A key pressed in the menu must not finish in YouTube, even when the press closed the menu.
  ['keyup', 'keypress'].forEach(function (type) {
    window.addEventListener(type, function (e) {
      var ours = down[e.keyCode];
      if (type === 'keyup') delete down[e.keyCode];
      if (host || ours) stop(e);
    }, true);
  });
})();

})();
