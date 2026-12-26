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
  // Set on <html> while the engine detects an ad. Ad hiding CSS applies only under this marker.
  var AD_ATTR = 'data-stillfeed-ad';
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
    scanRoots: new Set(),
    scanFull: false,
    observer: null,
    adTimer: null,
    historyTimer: null,
    adCheckTimer: null,
    adMedia: null,
    adDiagnostics: false,
    lastAdLog: '',
    lastSkipTarget: null,
    lastSkipAt: 0,
    awaitingRecovery: false,
    // The media element the page last played, even when it is not in the document (Spotify).
    playedMedia: null,
    playHooked: false,
    // When the current ad was first detected (0 when none); only used for elapsed seconds in diagnostics.
    adStartedAt: 0,
    adMetricFlags: {},
    // Strict Ad-Free Mode (QF-ZERO-ADS-001): pause the page when an ad has no Skip control to press.
    strictAdFree: false,
    // Prime Video ad mode (QF-PRIME-ADS-003): 'standard' presses Skip only; 'conceal' mutes the playing media and
    // asks the app to cover the player until the ad ends; 'strict' pauses once and asks the app to offer Leave.
    // Experimental acceleration requests a public media rate once. No stream rewriting or seeking.
    primeAdMode: 'standard',
    primeBreak: { phase: 'idle', ad: null },
    // Document-local. Never suppress official controls or persist failures across loads.
    primeAccelerationQuarantined: false,
    // V6.13: provider faults disable one capability for this document only.
    primeQuarantine: { mute: false, pause: false },
    primeFrameID: null,
    primeSettingsRevision: -1,
    primePendingSettings: null,
    primeEnabledOverride: null,
    primePlayer: null,
    primeMedia: null,
    primeFrameLastReport: 0,
    primePageSuspended: false,
    primeSkipUnconfirmed: false,
    primeSkipAttempts: 0,
    strictReported: false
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
        key: r.key, action: r.action, platformId: r.platform_id || '',
        selectors: (r.selectors || []).filter(validSelector),
        adSelectors: (r.ad_selectors || []).filter(validSelector),
        adHideSelectors: (r.ad_hide_selectors || []).filter(validSelector),
        adResponseKeys: (r.ad_response_keys || []).filter(function (k) { return typeof k === 'string' && k; }),
        // Press-only: the provider's Skip control is pressed, but its media is never seeked, muted, or sped up.
        mediaUntouched: r.media_untouched === true,
        url: compile(r.url_patterns),
        text: compile(r.text_matches, 'i'),
        label: compile(r.label_matches, 'i'),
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
  // Banner rules must not hide the player, its controls, or an ancestor containing media.
  // Use reversible DOM markers rather than unconditional CSS for these existing selectors.
  function isBannerRule(r) {
    return r.key === 'block_ad_banners' && r.platformId !== 'youtube' && r.platformId !== 'youtube_music';
  }
  var protectedContent = 'video,audio,iframe,dialog,form,input,textarea,select,[contenteditable],nav,main[role="application"],' +
    '[role="navigation"],[role="search"],[role="dialog"],[role="alertdialog"],[aria-modal="true"],[role="toolbar"],' +
    '[role="menu"],[role="slider"],[role="progressbar"],.player,[data-testid="player"],[data-testid="video-player"]';
  function safeBanner(node) {
    var protectedSelector = protectedContent + ',[role="button"],button,[role="region"],header,footer,a[href],[role="link"]';
    return !node.matches('html,body,main,[role="main"]') && !node.contains(document.activeElement) &&
      !node.closest(protectedSelector) && !node.querySelector(protectedSelector);
  }
  function isShelfRule(rule) {
    return rule.key === 'hide_recommendation_rows' && rule.action === 'hide';
  }
  // Match the shelf's own label, never text from its items or a nested shelf.
  function recommendationShelf(node, rule) {
    if (node.contains(document.activeElement) || node.closest(protectedContent) ||
        node.matches('[role="main"],[role="application"]')) return false;
    var label = node.getAttribute('aria-label');
    var headings = node.querySelectorAll(':scope > h2,:scope > h3,:scope > [role="heading"],:scope > header > h2,:scope > header > h3');
    if (headings.length > 1) return false;
    var heading = headings[0];
    var labelledBy = node.getAttribute('aria-labelledby');
    if (labelledBy) {
      var title = document.getElementById(labelledBy);
      if (!title || (heading && heading !== title) || !node.contains(title) || !title.matches('h2,h3,[role="heading"]') ||
          title.closest(rule.selectors.join(',')) !== node) return false;
      heading = title;
    }
    function matches(value) {
      return value && value.length <= 100 && firstMatch(rule.text, value.trim().replace(/\s+/g, ' '));
    }
    if ((!label && !heading) || (label && !matches(label)) || (heading && !matches(heading.textContent))) return false;
    // A sign-in or account link can be the only way out of a gated page.
    if (node.querySelector('a[href*="/login" i],a[href*="/signin" i],a[href*="/sign-in" i],a[href*="/account" i],a[href*="/checkout" i],a[href*="/subscribe" i]')) return false;
    return !node.querySelector(protectedContent + ',main,h1,[role="main"],[aria-current="page"],[aria-pressed],button,[role="button"]') &&
      !node.querySelector(rule.selectors.join(','));
  }
  function safeFilterTarget(node, rule) {
    if (isBannerRule(rule)) return safeBanner(node);
    // Never apply recommendation filters to personal collections or search results.
    if (/(^|\/)(search|results|watchlist|my-list|library|collection|saved|favorites|history|queue|account|login|signin|sign-in|checkout|subscribe)(\/|$)/i.test(location.pathname)) return false;
    return recommendationShelf(node, rule);
  }
  function writeStyle() {
    var css = '[' + HIDDEN + ']{display:none!important}' +
      'html.' + SINGLE + ',html.' + SINGLE + ' body{overscroll-behavior:none!important}';
    state.rules.forEach(function (r) {
      if ((r.action === 'hide' || r.action === 'remove') && r.selectors.length && !r.text.length && !r.label.length && !isBannerRule(r) && !isShelfRule(r)) {
        css += r.selectors.join(',') + '{display:none!important}';
      }
      // Ad hiding keeps the element in layout and only makes it invisible, so playback is untouched.
      if (r.adHideSelectors && r.adHideSelectors.length) {
        css += r.adHideSelectors.map(function (sel) { return 'html[' + AD_ATTR + '] ' + sel; }).join(',') +
          '{visibility:hidden!important}';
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
  // Sponsored-post labels: a short element whose whole text is the label ("Sponsored", "Ad",
  // "Promoted"), or an aria-label that is. The post's own words never match, and the walk is bounded.
  var LABEL_MAX_LENGTH = 24;
  var LABEL_MAX_ELEMENTS = 400;
  // A label belongs to its innermost matched container: on Facebook, comments are role="article" inside the
  // post, so a comment that reads "Sponsored" must never hide the post around it (QF-SOCIAL-008).
  function hasExactLabel(node, labels, selector) {
    var els = node.querySelectorAll('span, a, [aria-label]');
    for (var i = 0; i < els.length && i < LABEL_MAX_ELEMENTS; i++) {
      if (selector && els[i].parentElement && els[i].parentElement.closest(selector) !== node) continue;
      var aria = els[i].getAttribute('aria-label');
      if (aria && aria.length <= LABEL_MAX_LENGTH && firstMatch(labels, aria.trim())) return true;
      var text = els[i].textContent || '';
      if (text.length <= LABEL_MAX_LENGTH && firstMatch(labels, text.trim())) return true;
    }
    return false;
  }
  function withContainers(nodes, roots, selector) {
    var all = Array.prototype.slice.call(nodes);
    (roots || []).forEach(function (root) {
      var start = root && root.nodeType === 1 ? root.parentElement : null;
      var container = start && start.closest(selector);
      if (container && all.indexOf(container) === -1) all.push(container);
    });
    return all;
  }
  // Controls often expose an app hand-off only through an accessibility label or title while
  // rendering an icon (or unrelated nested text). Text rules should treat those labels as the
  // control's own text without searching an ancestor banner or ordinary page copy.
  function controlText(node) {
    return [
      node.textContent || '',
      node.getAttribute('aria-label') || '',
      node.getAttribute('title') || '',
      node.getAttribute('value') || ''
    ];
  }
  var APP_PROMPT_TEXT = /^\s*(open|use|get|download|install|switch to|view|continue|watch|listen|play|try)( in| on| with)?( the)?( full| [\w.+&'-]+)? app( experience| instead| now| for more)?\s*$/i;
  function isAppPromptRule(rule) {
    return rule.key === 'stay_in_quietfeed' || rule.key === 'hide_open_app_prompt';
  }
  function hasMatchingControlText(node, rule) {
    var values = controlText(node);
    for (var i = 0; i < values.length; i++) {
      var value = values[i].trim();
      if (value && (firstMatch(rule.text, value) || (isAppPromptRule(rule) && APP_PROMPT_TEXT.test(value)))) return true;
    }
    return false;
  }
  // "Not now" can also decline sign-in, change an account, or dismiss a message.
  // Require the nearest prompt itself to advertise the app or a Spotify upsell.
  function isExpectedDecline(button, rule) {
    if (button.disabled || button.closest('[aria-disabled="true"],[inert],[hidden],[aria-hidden="true"]')) return false;
    var spotify = rule.platformId === 'spotify' && rule.key === 'hide_upsells';
    if (!spotify && (rule.key !== 'stay_in_quietfeed' || rule.platformId === 'amazon_prime')) return true;
    var prompt = button.closest('dialog,[role="dialog"],[aria-modal="true"],[role="alertdialog"],[role="banner"],aside');
    if (!prompt || prompt.querySelector('input,textarea,[contenteditable="true"]')) return false;
    var text = (prompt.getAttribute('aria-label') || '') + ' ' + (prompt.textContent || '');
    if (/\b(?:open|use|get|install|download|switch to|continue in|view in|try)\s+(?:in\s+)?(?:the\s+)?(?:full\s+|[\w.+-]+\s+)?app\b/i.test(text)) return true;
    if (spotify && /\b(?:get|try|upgrade to|explore)\s+premium\b|\blisten without limits\b/i.test(text)) return true;
    // Adjacent controls can run together in textContent, and an icon may only have an accessible label.
    return Array.prototype.some.call(prompt.querySelectorAll('button,a,[role="button"]'), function (other) {
      return other !== button && controlText(other).some(function (label) { return APP_PROMPT_TEXT.test(label); });
    });
  }
  // Resolve ancestry at flush time. Sites may move a card to a new parent between
  // observer deliveries. A queued ancestor already covers its descendants.
  function connectedRoots(pending) {
    var roots = [];
    pending.forEach(function (node) {
      if (!node || node.nodeType !== 1 || !node.isConnected || node.ownerDocument !== document) return;
      if (pending.size > 1) {
        for (var parent = node.parentElement; parent; parent = parent.parentElement) {
          if (pending.has(parent)) return;
        }
      }
      roots.push(node);
    });
    return roots;
  }
  function scan() {
    state.timer = null;
    var roots = connectedRoots(state.scanRoots);
    var full = state.scanFull || (roots.length > 256 && !dedicatedYouTube());
    state.scanRoots.clear();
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
          if (!isExpectedDecline(button, r)) continue;
          button.setAttribute(CLICKED, String(now));
          // D01 (2026-12-25): every engine press on Prime must be visible in diagnostics (rule key only).
          var host = state.primeMedia;
          primeLog({ event: 'rule-click', rule: String(r.key || 'unknown').replace(/[^a-z_]/g, ''),
            t: host && isFinite(host.currentTime) ? Math.round(host.currentTime) + 's' : 'none' });
          button.click();
        }
        return;
      }
      if (r.action !== 'hide' && r.action !== 'remove') return;
      // A batch that added no elements has nothing for a subtree rule to inspect.
      var documentScope = full || needsDocumentScope(r);
      if (!documentScope && !roots.length) return;
      var guarded = isBannerRule(r) || isShelfRule(r);
      var selector = r.selectors.join(',');
      // A recycled container may no longer match its selector. Include the old marker
      // and the changed node's nearest container without rescanning the whole feed.
      var lookup = guarded ? selector + ',[' + HIDDEN + '="' + r.key + '"]' : selector;
      var nodes = candidates(lookup, documentScope ? null : roots);
      // A feed post's label can render after the post; walk up from what was added to the post itself.
      if ((guarded || r.label.length) && !documentScope) nodes = withContainers(nodes, roots, lookup);
      if (guarded) {
        for (var k = 0; k < nodes.length; k++) {
          var target = nodes[k];
          if (!target.isConnected) continue;
          if (!target.matches(selector) || !safeFilterTarget(target, r)) {
            if (target.getAttribute(HIDDEN) === r.key) target.removeAttribute(HIDDEN);
            continue;
          }
          if (target.hasAttribute(HIDDEN)) continue;
          var counted = target.hasAttribute(COUNTED) || (target.parentElement && target.parentElement.closest('[' + COUNTED + ']'));
          target.setAttribute(HIDDEN, r.key);
          target.setAttribute(COUNTED, '');
          if (!counted) hidden++;
        }
        return;
      }
      if (!r.text.length && !r.label.length) {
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
        if (r.label.length ? !hasExactLabel(n, r.label, r.selectors.join(',')) : !hasMatchingControlText(n, r)) continue;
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
  function dedicatedYouTube() {
    return /(^|\.)youtube\.com$/.test(typeof location === 'undefined' ? '' : location.hostname) || platformId() === 'youtube' || platformId() === 'youtube_music';
  }
  function scheduleScan(roots) {
    if (!hasScanRules()) return;
    if (roots && !roots.length && !state.rules.some(needsDocumentScope)) return;
    if (!roots) {
      state.scanFull = true;
      state.scanRoots.clear();
    } else if (!state.scanFull) {
      roots.forEach(function (node) { state.scanRoots.add(node); });
      // Bound retained references during large bursts, even before the debounce fires.
      if (state.scanRoots.size > 4096 && !dedicatedYouTube()) {
        state.scanFull = true;
        state.scanRoots.clear();
      }
    }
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

  // Open shadow roots directly under a root, cached briefly per root. The ad check runs every half second
  // on video pages, and walking every element of every shadow level each time was the main cost of the
  // deep searches below. Players attach their shadow roots once, so a two-second cache misses nothing.
  var SHADOW_CACHE_MS = 2000;
  var shadowCache = typeof WeakMap === 'function' ? new WeakMap() : null;
  function childShadowRoots(root) {
    var now = Date.now();
    var cached = shadowCache && shadowCache.get(root);
    if (cached && now - cached.at < SHADOW_CACHE_MS) return cached.roots;
    var roots = [];
    var elements = root.querySelectorAll('*');
    for (var i = 0; i < elements.length; i++) if (elements[i].shadowRoot) roots.push(elements[i].shadowRoot);
    if (shadowCache) shadowCache.set(root, { at: now, roots: roots });
    return roots;
  }

  function queryDeep(selector, root) {
    root = root || document;
    var match = root.querySelector(selector);
    if (match) return match;
    var shadows = childShadowRoots(root);
    for (var i = 0; i < shadows.length; i++) {
      match = queryDeep(selector, shadows[i]);
      if (match) return match;
    }
    return null;
  }

  // Ad detection uses layout only. The ad hiding CSS sets visibility:hidden on ad elements, and an
  // element with visibility hidden still has layout, so detection stays stable while the ad is hidden.
  function isLaidOut(node) {
    return !!(node && node.getClientRects().length);
  }

  function queryDeepVisible(selector, root, test) {
    root = root || document;
    test = test || isVisible;
    var matches = root.querySelectorAll(selector);
    for (var i = 0; i < matches.length; i++) {
      if (test(matches[i])) return matches[i];
    }
    var shadows = childShadowRoots(root);
    for (var j = 0; j < shadows.length; j++) {
      var match = queryDeepVisible(selector, shadows[j], test);
      if (match) return match;
    }
    return null;
  }

  function controlLabel(node) {
    return (node.getAttribute('aria-label') || node.textContent || '').trim();
  }
  // Skip controls for programme content, not ads. Pressing one would jump the episode itself.
  var NON_AD_SKIP = /\b(intro|recap|credits|opening|preview|next episode)\b/i;
  // V6.10: Prime only. Localized programme skips are excluded too; YouTube and other providers keep NON_AD_SKIP.
  var PRIME_NON_AD_SKIP = /\b(intro|recap|credits|opening|preview|next episode)\b|introducci|introdu[cç][aã]o|r[ée]capitulatif|resumen|riassunto|r[üu]ckblick|zusammenfassung|abertura|vorspann|abspann|cr[ée]ditos|g[ée]n[ée]rique|crediti|avance|vorschau|n[äa]chste folge|siguiente episodio|[ée]pisode suivant|prossimo episodio|pr[óo]ximo epis[óo]dio|イントロ|あらすじ|オープニング|次のエピソード/iu;
  // V6.10: Prime's player in supported locales. Anchored whole labels only: a word inside a title
  // ("Publicidad engañosa") or a menu item ("Anzeige", German for Display) never counts.
  var PRIME_AD_WORD = '(?:ad|advertisement|anuncio|publicidad|werbung|publicit[ée]|annonce|pubblicit[àa]|annuncio|an[úu]ncio|publicidade|advertentie|reclame|reklama|annons|reklame|mainos|広告|विज्ञापन|ప్రకటన|விளம்பரம்)';
  var PRIME_SEGMENT = '(\\d+)\\s*(?:of|de|von|sur|di|van|z|av|af|/)\\s*(\\d+)';
  var PRIME_AD_LABEL = new RegExp('^' + PRIME_AD_WORD + '(?:\\s*' + PRIME_SEGMENT + ')?' +
    '(?:\\s*(?:[·•|\\-]\\s*)?\\d{1,2}:\\d{2})?(?:\\s+(?:remaining|left|restante|verbleibend|restant|rimanente))?$', 'iu');
  var PRIME_LOCAL_AD_SKIP = /^(omitir anuncios?|saltar anuncios?|werbung überspringen|passer (la|les) publicités?|ignorer (l'annonce|les annonces)|salta (annuncio|annunci|pubblicità)|pular anúncios?|ignorar anúncios?|advertentie overslaan|reclame overslaan|pomiń reklam[ęy]|hoppa över annons(en)?|広告をスキップ|विज्ञापन छोड़ें)$/iu;
  // "Ad 2 of 3" within a break; null when the label names no segment.
  function primeSegment(node) {
    if (!node) return null;
    var match = PRIME_AD_LABEL.exec((node.getAttribute('aria-label') || node.textContent || '').trim());
    return match && match[1] ? { index: Number(match[1]), total: Number(match[2]) } : null;
  }

  function findVisibleControlByText(pattern, root) {
    root = root || document;
    var controls = root.querySelectorAll('button, [role="button"]');
    for (var i = 0; i < controls.length; i++) {
      var control = controls[i];
      if (pattern.test(controlLabel(control)) && isVisible(control)) return control;
    }
    var shadows = childShadowRoots(root);
    for (var j = 0; j < shadows.length; j++) {
      var match = findVisibleControlByText(pattern, shadows[j]);
      if (match) return match;
    }
    return null;
  }

  function findPrimeAdLabel(root, owner) {
    root = root || document;
    var candidates = root.querySelectorAll('[aria-label], [data-testid], span, p');
    // Localized labels only inside a recognised Prime player; other providers keep the English rule.
    var labelPattern = owner ? PRIME_AD_LABEL :
      /^(ad|advertisement)(\s+\d+\s+of\s+\d+)?(?:\s*(?:[·•|\-]\s*)?\d{1,2}:\d{2})?(?:\s+(?:remaining|left))?$/i;
    for (var i = 0; i < candidates.length; i++) {
      var candidate = candidates[i];
      var testID = candidate.getAttribute('data-testid') || '';
      var label = candidate.getAttribute('aria-label') || (candidate.textContent || '').trim();
      if ((/ad[-_](timer|indicator|break)/i.test(testID) || labelPattern.test(label)) && isVisible(candidate) &&
          (!owner || primeVisibleWithin(candidate, owner))) {
        return candidate;
      }
    }
    var shadows = childShadowRoots(root);
    for (var j = 0; j < shadows.length; j++) {
      var match = findPrimeAdLabel(shadows[j], owner);
      if (match) return match;
    }
    return null;
  }

  // DEBUG-only Prime evidence probe (diagnostics on, Prime hosts, every frame). Records how live ad
  // labels, timers and the player boundary are marked up so detection can be fixed from evidence.
  // Text is reduced to tokens: allowlisted words stay, digits become #, every other word becomes w.
  // Class names are masked and truncated. Never logs titles, URLs, raw text or account data.
  var PRIME_PROBE_MS = 3000;
  var PRIME_PROBE_TEXT = /(^|\s)(ad|ads|advert\w*|sponsored|skip)(\s|$)|\d{1,2}:\d{2}/i;
  var PRIME_PROBE_WORDS = /^(ad|ads|advertisement|advertisements|sponsored|skip|of|remaining|left|now|in)$/i;
  var primeProbeAt = 0;
  var primeProbeSeen = typeof Set === 'function' ? new Set() : null;
  function primeProbeText(text) {
    return String(text).trim().split(/\s+/).slice(0, 6).map(function (word) {
      if (PRIME_PROBE_WORDS.test(word)) return word.toLowerCase();
      if (/^[\d:·•|\-\/()]+$/.test(word)) return word.replace(/\d/g, '#');
      return 'w';
    }).join('_');
  }
  function primeProbeClass(node) {
    if (!node || node.nodeType !== 1) return '-';
    var cls = typeof node.className === 'string' ? node.className.trim().split(/\s+/).slice(0, 2).join('.') : '';
    cls = cls.replace(/\d+/g, '#').slice(0, 48);
    if (!/^[A-Za-z_#.\-]*$/.test(cls)) cls = ':c';
    var id = node.getAttribute('data-testid');
    return node.tagName.toLowerCase() + (cls ? '.' + cls : '') + (id ? '[t=' + probeAttr(id) + ']' : '');
  }
  function primeProbeChain(node, depth) {
    var chain = [];
    for (var n = node, k = 0; n && n !== document && k < depth; k++) {
      chain.push(primeProbeClass(n));
      n = n.parentElement || (n.getRootNode && n.getRootNode() !== document && n.getRootNode().host) || null;
    }
    return chain.join('<');
  }
  function primeProbeUp(n) {
    return n.parentElement || (n.getRootNode && n.getRootNode() !== document && n.getRootNode().host) || null;
  }
  // Where a label meets the player: how many levels above the player the shared ancestor sits,
  // its masked class, and whether it matches a known player selector.
  function primeProbeMeet(el, player) {
    var ups = [];
    for (var p = player; p && p !== document && ups.length < 12; p = primeProbeUp(p)) ups.push(p);
    for (var n = el; n && n !== document; n = primeProbeUp(n)) {
      var k = ups.indexOf(n);
      if (k >= 0) return { up: k, meet: primeProbeClass(n), known: n.matches(PRIME_PLAYER_SELECTOR) ? 'yes' : 'no' };
    }
    return { up: 'none', meet: '-', known: 'no' };
  }
  function primeProbeReport(fields) {
    if (!primeProbeSeen) return;
    var line = Object.keys(fields).map(function (key) { return key + '=' + fields[key]; }).join(' ');
    if (primeProbeSeen.has(line) || primeProbeSeen.size >= 64) return;
    primeProbeSeen.add(line);
    if (window === window.top) post({ type: 'debug', message: '[QF-PRIME-ADS] ' + line });
    else post({ type: 'primeFrameDiagnostic', event: fields.event, detail: line });
  }
  function primeLabelProbe() {
    if (!state.adDiagnostics || typeof location === 'undefined' || !PRIME_HOST.test(location.hostname)) return;
    var now = Date.now();
    if (now - primeProbeAt < PRIME_PROBE_MS) return;
    primeProbeAt = now;
    var media = [];
    (function collect(root, depth) {
      var found = root.querySelectorAll('video, audio');
      for (var i = 0; i < found.length; i++) media.push(found[i]);
      if (depth < 4) childShadowRoots(root).forEach(function (shadow) { collect(shadow, depth + 1); });
    })(document, 0);
    var playing = media.filter(function (m) { return !m.paused && !m.ended; });
    primeProbeReport({ event: 'probe-summary', frame: window === window.top ? 'top' : 'child',
      media: media.length, playing: playing.length, player: state.primePlayer ? 'found' : 'none' });
    // Player boundary evidence: the ancestors of playing media that no known selector matched.
    playing.slice(0, 2).forEach(function (m) {
      if (!primePlayerFor(m)) primeProbeReport({ event: 'probe-media', boundary: 'unmatched', chain: primeProbeChain(m, 6) });
    });
    if (state.primePlayer) primeProbeReport({ event: 'probe-player', chain: primeProbeChain(state.primePlayer, 8) });
    if (!playing.length) return;
    var reported = 0;
    (function walk(root, depth) {
      var nodes = root.querySelectorAll('span, div, p, button, [aria-label]');
      for (var i = 0; i < nodes.length && i < 4000 && reported < 12; i++) {
        var el = nodes[i];
        var aria = (el.getAttribute('aria-label') || '').trim();
        var own = el.children.length ? '' : (el.textContent || '').trim();
        var via = aria.length <= 24 && PRIME_PROBE_TEXT.test(aria) ? 'aria' :
          own.length && own.length <= 24 && PRIME_PROBE_TEXT.test(own) ? 'text' : null;
        if (!via) continue;
        reported++;
        var inside = !!state.primePlayer && primeOwnedBy(el, state.primePlayer);
        var fields = { event: 'label-probe', label: primeProbeText(via === 'aria' ? aria : own), via: via,
          player: !state.primePlayer ? 'none' : inside ? 'inside' : 'outside',
          visible: isVisible(el) ? 'yes' : 'no', chain: primeProbeChain(el, 4) };
        if (state.primePlayer && !inside) {
          var meet = primeProbeMeet(el, state.primePlayer);
          fields.up = meet.up; fields.meet = meet.meet; fields.known = meet.known;
        }
        primeProbeReport(fields);
      }
      if (depth < 4) childShadowRoots(root).forEach(function (shadow) { walk(shadow, depth + 1); });
    })(document, 0);
  }

  // Spotify plays from a media element it never adds to the page, and Prime Video's player keeps its
  // video inside shadow roots; document lookups miss both. Recording the element on play() lets the ad
  // check run at all (QF-PRIME-AD-002). The page's own play() is always called, unchanged.
  // Every platform with the generic ad rule: players can keep media in shadow roots or off the page.
  function hookPlayedMedia() {
    if (state.playHooked) return;
    var proto = window.HTMLMediaElement && window.HTMLMediaElement.prototype;
    if (!proto || typeof proto.play !== 'function') return;
    state.playHooked = true;
    var nativePlay = proto.play;
    proto.play = function () {
      if (hasSkipAdsRule()) {
        state.playedMedia = this;
        tracePrimeMedia(this);
      }
      return nativePlay.apply(this, arguments);
    };
  }

  // [QF-PRIME-ADS] (QF-PRIME-ADS-DEBUG-001): Prime Video only, DEBUG diagnostics only. Records each played
  // element's state transitions around ads, so a stall or deadlock shows up as a line, not a guess. Only event
  // names, whole seconds, and ad state are logged: never URLs, titles, page text, or account data.
  var PRIME_HOST = /(^|\.)(primevideo\.com|amazon\.[a-z.]+)$/;
  var traced = typeof WeakSet === 'function' ? new WeakSet() : null;
  var lastPrimeLine = '';
  var primeProgress = new WeakMap();
  function primeLog(fields) {
    // Main page only: the engine also runs in Prime's child frames, which logged every ad end twice.
    if (!state.adDiagnostics || typeof location === 'undefined' || !PRIME_HOST.test(location.hostname)) return;
    var parts = [];
    Object.keys(fields).forEach(function (key) { parts.push(key + '=' + fields[key]); });
    var line = parts.join(' ');
    if (line === lastPrimeLine) return;
    lastPrimeLine = line;
    if (window === window.top) post({ type: 'debug', message: '[QF-PRIME-ADS] ' + line });
    else post({ type: 'primeFrameDiagnostic', event: fields.event || 'unknown' });
  }
  // Read-only, bounded media diagnostics. No source URLs, ranges or playback writes.
  function primeBufferSnapshot(media, fields) {
    if (!media || !state.adDiagnostics) return fields;
    fields.ready = media.readyState;
    fields.network = media.networkState;
    fields.paused = media.paused ? 'yes' : 'no';
    fields.seeking = media.seeking ? 'yes' : 'no';
    var ahead = 0;
    try {
      var ranges = media.buffered, t = media.currentTime;
      for (var i = 0; i < Math.min(ranges.length, 32); i++) {
        if (ranges.start(i) <= t && ranges.end(i) >= t) {
          ahead = Math.max(0, ranges.end(i) - t);
          break;
        }
      }
      fields.buffered = Math.min(3600, Math.round(ahead)) + 's';
    } catch (e) { fields.buffered = 'unknown'; }
    return fields;
  }
  // Only net forward progress renews a watchdog. Repeated frames, rewinds and
  // timestamp noise must not extend an intervention indefinitely.
  function primeAdvance(progress, position, now) {
    if (!Number.isFinite(position)) return;
    if (!Number.isFinite(progress.position) || position >= progress.position + 0.1) {
      progress.position = position;
      progress.progressAt = now;
    }
  }
  function tracePrimeMedia(media) {
    if (!traced || !PRIME_HOST.test(location.hostname)) return;
    if (traced.has(media)) {
      if (media === state.primeMedia && primeProgress.has(media)) state.primeWaiting = primeProgress.get(media);
      return;
    }
    traced.add(media);
    var waitingSince = 0;
    // Progress, not events, decides a deadlock: on the device Prime fires 'stalled' (a fetch hiccup) and then
    // keeps playing without another 'playing' event, so event pairs alone reported false stalls.
    var progress = { progressAt: performance.now(), position: media.currentTime };
    media.addEventListener('timeupdate', function () {
      primeAdvance(progress, media.currentTime, performance.now());
    });
    ['playing', 'pause', 'waiting', 'stalled', 'ended', 'error'].forEach(function (name) {
      media.addEventListener(name, function () {
        if (media !== state.primeMedia) return;
        var ad = state.adStartedAt ? 'yes' : 'no';
        if (name === 'waiting') waitingSince = waitingSince || Date.now();
        var waited = name === 'playing' && waitingSince ? Math.round((Date.now() - waitingSince) / 1000) : null;
        if (name === 'playing' || name === 'pause') {
          waitingSince = 0;
          progress.progressAt = performance.now();
          progress.position = media.currentTime;
        }
        var fields = { event: name, ad: ad, t: Math.round(media.currentTime || 0) + 's' };
        if (waited !== null) fields.waited = waited + 's';
        if (name === 'error' && media.error) fields.code = media.error.code;
        primeLog(name === 'waiting' || name === 'stalled' || name === 'error' ? primeBufferSnapshot(media, fields) : fields);
      });
    });
    // A deadlock is media that should be playing but has not moved for this long; checked on the engine's own
    // 1 s timer (no new timer). Reported once per stall, not every second.
    var waiting = function () {
      if (!media.isConnected || media.paused || media.ended) return 0;
      var now = performance.now();
      primeAdvance(progress, media.currentTime, now);
      return Math.floor((now - progress.progressAt) / 1000);
    };
    primeProgress.set(media, waiting);
    if (media === state.primeMedia) state.primeWaiting = waiting;
  }
  // Seconds left on Prime's own ad countdown. Prime draws it as a pill ("Ad" and "0:29" in separate pieces),
  // so the time is read from the label and its short surrounding text, or from Prime's ad-timer element.
  var COUNTDOWN = /(?:^|\s|ad)(\d{1,2}):(\d{2})\s*$/i;
  function countdownSeconds(text) {
    var match = COUNTDOWN.exec((text || '').trim());
    return match && Number(match[2]) < 60 ? Number(match[1]) * 60 + Number(match[2]) : null;
  }
  function primeCountdown(label, scope) {
    for (var el = label, depth = 0; el && depth < 3; el = el.parentElement, depth++) {
      // Accessible labels can omit the visible countdown (or vice versa).
      // Evaluate both independently and keep the short-pill boundary.
      var accessible = (el.getAttribute && el.getAttribute('aria-label')) || '';
      var visible = el.textContent || '';
      if (accessible.trim().length <= 24) {
        var seconds = countdownSeconds(accessible);
        if (seconds !== null) return seconds;
      }
      if (visible.trim().length <= 24) {
        var visibleSeconds = countdownSeconds(visible);
        if (visibleSeconds !== null) return visibleSeconds;
      }
      if (visible.trim().length > 24) break; // a whole control bar, not the pill
    }
    var timer = scope && queryDeepVisible('[class*="adtimeindicator" i], [class*="ad-time-indicator" i], [class*="ad-timer" i], [data-testid*="ad-timer" i]', scope, function (node) {
      return isVisible(node) && readTimer(node) !== null;
    });
    function readTimer(node) {
      var seconds = countdownSeconds(node.getAttribute('aria-label'));
      return seconds === null ? countdownSeconds(node.textContent) : seconds;
    }
    return timer ? readTimer(timer) : null;
  }
  // DEBUG capture for when no countdown is read: the class names (never text) of short time-like leaves in the
  // player, so the next device run shows where Prime keeps its countdown.
  function primeCountdownClasses(scope) {
    var found = [];
    (function walk(root) {
      if (found.length >= 4) return;
      var leaves = root.querySelectorAll('span, div, p');
      for (var i = 0; i < leaves.length && found.length < 4; i++) {
        var el = leaves[i];
        if (el.children.length || !/^\d{1,2}:\d{2}$/.test((el.textContent || '').trim())) continue;
        var chain = [];
        for (var n = el; n && chain.length < 3; n = n.parentElement) {
          chain.push((n.tagName || '').toLowerCase() + (typeof n.className === 'string' && n.className ? '.' + n.className.trim().split(/\s+/).slice(0, 2).join('.') : ''));
        }
        found.push(chain.join('<'));
      }
      if (found.length >= 4) return;
      var shadows = childShadowRoots(root);
      for (var j = 0; j < shadows.length && found.length < 4; j++) walk(shadows[j]);
    })(scope || document);
    return found.length ? found.join('|') : 'none';
  }

  // Layout-independent Spotify ad signals: the tab title and the Media Session (lock screen) entry.
  // Exact matches only, so a song called "Advertisement" by a real artist is not taken for an ad.
  function spotifyAdSignal() {
    if (/^\s*(advertisement|spotify\s*[–—-]\s*advertisement)\s*$/i.test(document.title || '')) return 'title';
    var meta = navigator.mediaSession && navigator.mediaSession.metadata;
    if (meta && /^\s*advertisement\s*$/i.test(meta.title || '') &&
        /^\s*(|spotify|advertisement)\s*$/i.test(meta.artist || '')) return 'session';
    return '';
  }

  // Prime ad handling beyond Skip, only in 'conceal' or 'strict' mode, only while an ad with no Skip control is
  // confirmed. Every change is undone by primeEndAd: when the ad ends, when it outlasts STALE_AD_MS (a stuck
  // indicator must never hide the programme), or when the page leaves.
  var STALE_AD_MS = 5 * 60 * 1000;
  var MUTE_STALL_MS = 6000;
  var COVER_STALL_MS = 10000;
  var PRIME_COVER_HEARTBEAT_MS = 2000;
  // An ephemeral document identifier is used only for native overlay aggregation.
  // Do not send media URLs, identifiers, page content or account details.
  function primeFrameReady() {
    if (window === window.top || !PRIME_HOST.test(location.hostname)) return;
    if (!state.primeFrameID && window.crypto && typeof window.crypto.randomUUID === 'function') {
      state.primeFrameID = window.crypto.randomUUID();
    }
    if (state.primeFrameID) post({ type: 'primeFrameReady', frameID: state.primeFrameID });
  }

  function reportPrimeFrame(force) {
    if (window === window.top || !PRIME_HOST.test(location.hostname)) return;
    var now = Date.now();
    if (!force && now - state.primeFrameLastReport < 2000) return;
    if (!state.primeFrameID) {
      if (!window.crypto || typeof window.crypto.randomUUID !== 'function') return;
      state.primeFrameID = window.crypto.randomUUID();
    }
    var ad = state.primeBreak.ad;
    state.primeFrameLastReport = now;
    var seconds = ad && ad.mode === 'conceal' && typeof ad.seconds === 'number' ? ad.seconds : 0;
    post({ type: 'primeFrameAdState', frameID: state.primeFrameID,
      covered: !!(ad && ad.mode === 'conceal'),
      coverID: ad && ad.mode === 'conceal' ? ad.coverID : null,
      stopped: !!(ad && ad.stopped && !ad.resumeRequested),
      stopID: ad && ad.stopped && !ad.resumeRequested ? ad.stopID : null,
      seconds: seconds });
  }

  // Prefer the actual Prime player boundary associated with the media. A preview
  // or advertisement badge elsewhere on the page must not select programme media.
  var PRIME_PLAYER_SELECTOR = '#dv-web-player, .webPlayerSDKContainer, [class*="atvwebplayersdk-player"]';
  function primePlayerFor(media) {
    var node = media;
    while (node && node !== document) {
      if (node.nodeType === 1 && node.matches(PRIME_PLAYER_SELECTOR)) return node;
      node = node.parentElement || (node.getRootNode && node.getRootNode().host) || null;
    }
    return null;
  }
  // Prime nests its player as #dv-web-player > .webPlayerSDKContainer > atvwebplayersdk-player*.
  function primePlayerRank(el) {
    return el.matches('#dv-web-player') ? 0 : el.matches('.webPlayerSDKContainer') ? 1 : 2;
  }
  // A control belongs to the player when the player is its ancestor (across open shadow roots). A nested
  // selector match between them counts only as Prime's own overlay: strictly deeper in Prime's nesting order
  // and holding no media. Live Prime (D01, 2026-12-25) put the "Ad" label and ad timer in such a container
  // under #dv-web-player. A nested match holding media, or nested in the inverted order, is a separate player.
  function primeOwnedBy(node, player) {
    var rank = primePlayerRank(player);
    for (var el = node; el && el !== document; el = el.parentElement || (el.getRootNode && el.getRootNode() !== document && el.getRootNode().host) || null) {
      if (el === player) return true;
      if (el.nodeType === 1 && el.matches(PRIME_PLAYER_SELECTOR) &&
          (primePlayerRank(el) <= rank || queryDeep('video, audio', el))) return false;
    }
    return false;
  }
  // Cross open shadow boundaries when validating the control and its ancestors.
  function primeVisibleWithin(node, player) {
    if (!node || !node.isConnected || !isVisible(node) || !primeOwnedBy(node, player)) return false;
    for (var el = node; el; el = el.parentElement || el.getRootNode().host) {
      if (el.matches('[hidden], [inert], [aria-hidden="true"]')) return false;
      var style = getComputedStyle(el);
      if (style.display === 'none' || style.visibility === 'hidden' || style.opacity === '0') return false;
    }
    return true;
  }

  // A single playing element outranks dormant previews. With no playing media,
  // require a unique paused candidate. Never choose between competing players by DOM order.
  function primeUniqueMedia() {
    var active = null, paused = null, multiplePaused = false;
    var conflict = queryDeepVisible('video, audio', document, function (media) {
      if (!media.isConnected || media.ended || !primePlayerFor(media)) return false;
      if (!media.paused) {
        if (active && active !== media) return true;
        active = media;
      } else {
        multiplePaused = multiplePaused || !!(paused && paused !== media);
        paused = media;
      }
      return false;
    });
    return conflict ? null : active || (multiplePaused ? null : paused);
  }

  function primeDiscoverPlayer() {
    var candidate = primeUniqueMedia();
    state.primeMedia = candidate;
    state.primePlayer = candidate ? primePlayerFor(candidate) : null;
    if (candidate) tracePrimeMedia(candidate);
    else state.primeWaiting = null;
    return state.primePlayer;
  }

  function primeOwnsAction(media, player) {
    return !state.primePageSuspended && hasSkipAdsRule() && !!media && !!player &&
      state.primeMedia === media && state.primePlayer === player && media.isConnected && !media.ended &&
      primePlayerFor(media) === player && primeUniqueMedia() === media &&
      primeVisibleWithin(player, player) && primeStillAdvertising(player);
  }

  // Search selector and text-only candidates together so a duplicate cannot win
  // by matching the faster path. Disabled controls do not compete with enabled ones.
  function primeSkipChoice(player, selector, matches) {
    var choice = null, disabled = null;
    var ambiguous = queryDeepVisible(selector + ', button, [role="button"]', player, function (node) {
      if (!matches(node) || PRIME_NON_AD_SKIP.test(node.textContent || '') || !primeVisibleWithin(node, player)) return false;
      // A styled container around a real button is not a second action.
      if (!node.matches('button, [role="button"]') && node.querySelector('button, [role="button"]')) return false;
      for (var el = node; el; el = el.parentElement || el.getRootNode().host) {
        if (el.matches(':disabled, [disabled], [aria-disabled="true"]')) {
          disabled = disabled || node;
          return false;
        }
      }
      if (choice && choice !== node) return true;
      choice = node;
      return false;
    });
    return { node: choice || disabled, enabled: !!choice, ambiguous: !!ambiguous };
  }

  // Only this reducer changes break ownership. Publish recovery before calling
  // provider code so a synchronous callback cannot reclaim an outgoing transaction.
  function primeTransition(event, transaction) {
    var current = state.primeBreak;
    switch (event) {
      case 'confirm':
        if (current.phase !== 'idle' && current.phase !== 'suspected') return current;
        // V6.11: a capability rejected before a player gap stays rejected for the same break.
        // V6.14: likewise a Strict break that already paused once never pauses again after a gap.
        return { phase: 'confirmed', ad: null, rejected: current.phase === 'suspected' && !!current.rejected,
          stopped: current.phase === 'suspected' && !!current.stopped };
      case 'claim':
        if (current.phase !== 'confirmed') return current;
        if (current.rejected && transaction) transaction.accelerationRejected = true;
        if (current.stopped && transaction) transaction.stopSpent = true;
        return { phase: 'intervening', ad: transaction, rejected: !!current.rejected, stopped: !!current.stopped };
      case 'recover': return { phase: 'recovering', ad: null };
      case 'release': return { phase: 'released', ad: null };
      case 'gap':
        // A missing element neither proves content resumed nor cancels Show Player.
        return current.phase === 'released' || current.phase === 'idle' ? current :
          { phase: 'suspected', ad: null,
            rejected: !!current.rejected || !!(current.ad && current.ad.accelerationRejected),
            stopped: !!current.stopped || !!(current.ad && (current.ad.stopped || current.ad.stopSpent)) };
      case 'reset': return { phase: 'idle', ad: null };
      default: return current;
    }
  }
  function primeQuarantine(capability, reason) {
    if (state.primeQuarantine[capability]) return;
    state.primeQuarantine[capability] = true;
    primeLog({ event: 'capability-quarantined', capability: capability, reason: reason });
  }
  function primeRelease(reason) {
    primeEndAd(reason, 'release');
  }
  // V6.07: a media event showing a value other than the one this break wrote means a newer user or
  // provider choice. Ownership of that property ends, so cleanup never overwrites it. Events report
  // the current value, so this break's own write (mute on, rate 16) never releases itself.
  function primeWatch(media, type, changed, release) {
    var listener = function () { if (changed()) release(); };
    try { media.addEventListener(type, listener); } catch (e) { return function () {}; }
    return function () { try { media.removeEventListener(type, listener); } catch (e) {} };
  }
  function primeForgetSaved(x, restore) {
    if (x.unwatch) x.unwatch();
    x.unwatch = null;
    // Restore only the mute state still owned by this handler.
    if (restore && !x.userOwned) { try { if (x.media.muted) x.media.muted = x.muted; } catch (e) {} }
  }
  // V6.08 monitoring. Twelve read-only signals, each a short enum. A missing API or a throwing getter is
  // 'unknown', and unknown is never evidence for an action: only 'hidden' blocks a new intervention and
  // only a measured frozen picture releases one. One bounded sample per document; no timers of its own.
  var PRIME_GAP_MS = 5000;
  var PRIME_FRAMES_STUCK_MS = 6000;
  function primeRead(read) {
    try { var value = read(); return value === undefined || value === null ? null : value; } catch (e) { return null; }
  }
  function primeMonitor(media, countdown, now) {
    var last = state.primeMonitorSample;
    var visibility = primeRead(function () { return document.visibilityState; });
    var position = media ? primeRead(function () { return Number.isFinite(media.currentTime) ? media.currentTime : null; }) : null;
    var frames = media ? primeRead(function () {
      if (typeof media.getVideoPlaybackQuality !== 'function') return null;
      var total = media.getVideoPlaybackQuality().totalVideoFrames;
      return Number.isFinite(total) ? total : null;
    }) : null;
    var ready = media ? primeRead(function () { return media.readyState; }) : null;
    var muted = media ? primeRead(function () { return media.muted; }) : null;
    var paused = media ? primeRead(function () { return media.paused; }) : null;
    var gap = !!last && now - last.at > PRIME_GAP_MS;
    var sample = { at: now, media: media, position: position, frames: frames,
      framesAt: now, framesPosition: position };
    // Carry the frame baseline only across a continuous, visible, same-media interval.
    if (last && !gap && last.media === media && visibility !== 'hidden' && frames !== null && last.frames === frames &&
        last.framesPosition !== null && position !== null && position >= last.framesPosition) {
      sample.framesAt = last.framesAt;
      sample.framesPosition = last.framesPosition;
    }
    state.primeMonitorSample = sample;
    var ad = state.primeBreak.ad;
    var age = ad ? now - ad.startedAt : null;
    var framesStuck = frames !== null && position !== null && visibility === 'visible' &&
      now - sample.framesAt >= PRIME_FRAMES_STUCK_MS && position - sample.framesPosition >= 2;
    state.primeSignals = {
      elapsed: !last ? 'unknown' : gap ? 'gap' : 'normal',
      position: position === null || !last || last.media !== media || last.position === null ? 'unknown' :
        position > last.position ? 'advancing' : position < last.position ? 'rewound' : 'still',
      countdown: countdown === null || countdown === undefined ? 'unknown' : 'known',
      frames: frames === null ? 'unknown' : framesStuck ? 'stuck' :
        last && last.media === media && last.frames !== null && frames > last.frames ? 'advancing' : 'still',
      audio: muted === null ? 'unknown' : muted ? 'muted' : 'audible',
      buffer: ready === null ? 'unknown' : ready >= 3 ? 'ready' : ready > 0 ? 'low' : 'empty',
      player: !media ? 'missing' : state.primePlayer ? 'unique' : 'unknown',
      navigation: state.primeTitlePath === undefined ? 'unknown' : 'same',
      intent: paused === null ? 'unknown' : paused ? 'paused' : 'playing',
      lifecycle: visibility === 'hidden' || visibility === 'visible' ? visibility : 'unknown',
      // WebKit exposes no resource-pressure or Low Power Mode signal to pages.
      pressure: 'unknown',
      age: age === null ? 'none' : age < 30000 ? '<30s' : age < 120000 ? '<120s' : '>=120s'
    };
    return state.primeSignals;
  }

  function primeHandleAd(skipVisible, countdown) {
    if (state.primeBreak.phase !== 'confirmed' && state.primeBreak.phase !== 'intervening') return;
    var now = performance.now();
    var ad = state.primeBreak.ad;
    if (ad && now - ad.startedAt >= STALE_AD_MS) { primeRelease('stale'); return; }
    if (state.primeAdMode === 'standard') return;
    var signals = primeMonitor(state.primeMedia && state.primeMedia.isConnected ? state.primeMedia : null, countdown, now);
    if (ad && signals.frames === 'stuck' && (ad.mode === 'conceal' || ad.acceleratedMedia)) {
      // Position moves but no picture is presented: never keep a cover or experiment over a black screen.
      if (ad.mode === 'conceal') { primeRelease('frames-stuck'); return; }
      primeRestoreAcceleration(ad, 'frames-stuck');
      ad.accelerationRejected = true;
      primeLog({ event: 'acceleration-reverted', reason: 'frames-stuck' });
    }
    if (signals.elapsed === 'gap' && ad && ad.acceleratedMedia) {
      // Unknown time: restart the countdown sample instead of judging across the gap.
      ad.acceleratedMedia.lastSeconds = null;
    }
    // Hidden pages are not observable: start nothing new, keep watching what already exists.
    var hidden = signals.lifecycle === 'hidden';
    if (hidden && !ad) return;
    // Give an official Skip a short opportunity to succeed before starting a new cover.
    // Once covered, keep the cover until the ad signal clears (not merely a visible Skip).
    if (skipVisible && !state.primeBreak.ad && state.lastSkipAt &&
        Date.now() - state.lastSkipAt < AD_SKIP_SUPPRESS_MS && !state.primeSkipUnconfirmed) return;
    if (skipVisible && state.primeAdMode === 'strict') {
      // Do not fight the provider's control or automatically resume a paused player.
      reportPrimeFrame(false);
      return;
    }
    var media = state.primeMedia && state.primeMedia.isConnected && !state.primeMedia.ended ? state.primeMedia : null;
    if (!ad) {
      // Show player must name the cover it reveals (V6.06), so a concealed break needs a token.
      if (state.primeAdMode === 'conceal' && (!window.crypto || typeof window.crypto.randomUUID !== 'function')) return;
      ad = { startedAt: now, mode: state.primeAdMode, saved: [], stopped: false, muteReverted: false,
        seconds: countdown === null ? 0 : countdown };
      if (ad.mode === 'conceal') ad.coverID = window.crypto.randomUUID();
      state.primeBreak = primeTransition('claim', ad);
      if (state.primeBreak.ad !== ad) return;
      if (ad.mode === 'conceal') {
        adMetric('concealRequested', true);
        post({ type: 'primeAdCover', active: true, seconds: ad.seconds, coverID: ad.coverID });
        primeLog({ event: 'conceal-start', countdown: countdown === null ? 'none' : countdown + 's' });
      }
    } else if (ad.mode === 'conceal' && countdown !== null) {
      ad.seconds = countdown;
    }
    if (ad.mode === 'accelerate') {
      if (state.primeAccelerationQuarantined) return;
      // Experimental desktop-extension parity: a single public media-rate request,
      // never a seek, stream modification or retry against a provider reset.
      if (ad.acceleratedMedia && ad.acceleratedMedia.media !== media) {
        primeRestoreAcceleration(ad, 'replacement');
        // A player replacement is ambiguous: release ownership, never apply
        // the old ad's media settings to a newly selected video.
        ad.accelerationRejected = true;
      }
      if (ad.acceleratedMedia) {
        var rollback = media.paused ? 'paused' : media.readyState === 0 ? 'not-ready' :
          media.playbackRate !== 16 ? 'rate-reset' : !media.muted ? 'audio-reset' :
          primeAccelerationStalled(ad.acceleratedMedia, now) ? 'no-progress' :
          primeCountdownIneffective(ad.acceleratedMedia, countdown, now) ? 'countdown-normal' : null;
        if (rollback) {
          primeRestoreAcceleration(ad, rollback);
          ad.accelerationRejected = true;
          primeLog({ event: 'acceleration-reverted', reason: rollback });
        }
      }
      if (!ad.accelerationRejected && !hidden && media && !media.paused && media.readyState > 0) {
        if (!ad.acceleratedMedia && (!skipVisible || state.primeSkipUnconfirmed)) {
          ad.acceleratedMedia = { media: media, rate: media.playbackRate, muted: media.muted, rateOwned: false, muteOwned: false,
            progressAt: now, position: media.currentTime, sampleAt: now,
            initialSeconds: countdown, lastSeconds: countdown, decreases: 0 };
          try {
            if (media.playbackRate !== 16) {
              media.playbackRate = 16;
              ad.acceleratedMedia.rateOwned = media.playbackRate === 16;
            }
            if (media.playbackRate !== 16) throw new Error('unsupported rate');
            if (!media.muted) {
              media.muted = true;
              ad.acceleratedMedia.muteOwned = media.muted;
              if (!ad.acceleratedMedia.muteOwned) throw new Error('mute unavailable');
            }
            var owned = ad.acceleratedMedia;
            var unwatchRate = primeWatch(media, 'ratechange', function () { return media.playbackRate !== 16; },
              function () { owned.rateOwned = false; owned.userRate = true; });
            var unwatchAudio = primeWatch(media, 'volumechange', function () { return !media.muted; },
              function () { owned.muteOwned = false; owned.userAudio = true; });
            owned.unwatch = function () { unwatchRate(); unwatchAudio(); };
            primeLog({ event: 'acceleration-requested' });
          } catch (e) {
            state.primeAccelerationQuarantined = true;
            primeRestoreAcceleration(ad, 'request-failed');
            ad.accelerationRejected = true;
            primeLog({ event: 'acceleration-rejected', reason: 'request-failed' });
          }
        }
      }
      return;
    }
    // An ad may be detected before the player starts. Wait for actual playback,
    // and remember the exact element paused by this mode.
    if (ad.mode === 'strict' && !ad.stopped && !ad.stopSpent && !state.primeQuarantine.pause && media && !media.paused && !hidden) {
      if (!window.crypto || typeof window.crypto.randomUUID !== 'function') return;
      ad.stopID = window.crypto.randomUUID();
      ad.stoppedMedia = media;
      ad.stoppedPlayer = state.primePlayer;
      ad.stoppedSource = media.currentSrc;
      try { media.pause(); } catch (e) {
        primeQuarantine('pause', 'request-failed');
        if (state.primeBreak.ad === ad) primeRelease('pause-failed');
        return;
      }
      if (state.primeBreak.ad !== ad) return;
      // Ignored by the same, still-connected player: a provider fault, not a replacement.
      if (!media.paused && media.isConnected && media.currentSrc === ad.stoppedSource) primeQuarantine('pause', 'ignored');
      if (!media.paused || !media.isConnected || media.ended || media.currentSrc !== ad.stoppedSource ||
          !primeOwnsAction(media, ad.stoppedPlayer)) {
        primeRelease('pause-invalidated');
        return;
      }
      ad.stopped = true;
      // The person playing the provider's own player takes over this stop: Watch ad is spent, so a
      // late Watch ad can never undo a pause they make afterwards (V6.06 user intent).
      var userPlay = function () {
        media.removeEventListener('play', userPlay);
        if (state.primeBreak.ad !== ad || ad.resumeRequested) return;
        ad.resumeRequested = true;
        reportPrimeFrame(true);
        post({ type: 'primeAdStop', active: false, stopID: ad.stopID });
        primeLog({ event: 'strict-resume', result: 'user' });
      };
      ad.releaseListeners = function () { media.removeEventListener('play', userPlay); };
      media.addEventListener('play', userPlay);
      post({ type: 'primeAdStop', active: true, stopID: ad.stopID });
      primeLog({ event: 'strict-stop', held: media.paused ? 'yes' : 'no' });
    }
    if (ad.mode === 'conceal') {
      // Release inactive elements even if no replacement is currently eligible.
      // Do not overwrite an external unmute that occurred before replacement.
      ad.saved = ad.saved.filter(function (x) {
        if (x.media === media) return true;
        primeForgetSaved(x, true);
        return false;
      });
    }
    if (ad.mode === 'conceal' && media && !ad.muteReverted && !state.primeQuarantine.mute) {
      if (!ad.saved.some(function (x) { return x.media === media; })) {
        var entry = { media: media, muted: media.muted, userOwned: false };
        ad.saved.push(entry);
        try { media.muted = true; } catch (e) {
          primeQuarantine('mute', 'request-failed');
          primeRestoreAudio(ad);
          ad.muteReverted = true;
        }
        if (!ad.muteReverted && !media.muted) {
          // Read back at once: a silently ignored write is a provider fault (a user change arrives later).
          primeQuarantine('mute', 'ignored');
          ad.saved.forEach(function (x) { primeForgetSaved(x, false); });
          ad.saved = [];
          ad.muteReverted = true;
        }
        if (!ad.muteReverted) {
          entry.unwatch = primeWatch(media, 'volumechange', function () { return !media.muted; }, function () {
            entry.userOwned = true;
            primeForgetSaved(entry, false);
          });
        }
      } else if (!media.muted || ad.saved.some(function (x) { return x.media === media && x.userOwned; })) {
        // Respect a player or user audio reset rather than repeatedly fighting it.
        ad.saved.forEach(function (x) { primeForgetSaved(x, false); });
        ad.saved = [];
        ad.muteReverted = true;
        primeLog({ event: 'mute-reverted', reason: 'audio-reset' });
      }
      // If muting freezes Prime's ad (recorded in WKWebView before), undo it and keep only the cover.
      var stuck = state.primeWaiting ? state.primeWaiting() * 1000 : 0;
      if (stuck >= MUTE_STALL_MS) {
        primeRestoreAudio(ad);
        ad.muteReverted = true;
        primeLog({ event: 'mute-reverted', reason: 'no-progress' });
        primeQuarantine('mute', 'no-progress');
      }
    }
    // A frozen ad must not stay hidden behind the cover until STALE_AD_MS: reveal the player for this break,
    // exactly like the explicit Show player action, so provider controls and recovery stay reachable.
    if (ad.mode === 'conceal' && media && state.primeWaiting && state.primeWaiting() * 1000 >= COVER_STALL_MS) {
      primeRelease('no-progress');
      return;
    }
    if (window === window.top && ad.mode === 'conceal' &&
        now - (ad.lastCoverHeartbeat || ad.startedAt) >= PRIME_COVER_HEARTBEAT_MS) {
      ad.lastCoverHeartbeat = now;
      post({ type: 'primeCoverHeartbeat', seconds: typeof ad.seconds === 'number' ? ad.seconds : 0 });
    }
    reportPrimeFrame(false);
  }
  // Measure the experiment from its own start, not from the player's earlier idle time.
  // A rate readback is not proof of reduced waiting. Only compare successive
  // decreases within one countdown. Missing timers and resets start a new sample.
  function primeCountdownIneffective(saved, seconds, now) {
    if (seconds === null || saved.lastSeconds === null || seconds > saved.lastSeconds) {
      saved.initialSeconds = saved.lastSeconds = seconds;
      saved.sampleAt = now;
      saved.decreases = 0;
      return false;
    }
    if (seconds === saved.lastSeconds) return false;
    saved.lastSeconds = seconds;
    saved.decreases++;
    var elapsed = (now - saved.sampleAt) / 1000;
    return saved.decreases >= 2 && elapsed >= 4 && saved.initialSeconds - seconds <= elapsed * 1.25;
  }
  function primeAccelerationStalled(saved, now) {
    primeAdvance(saved, saved.media.currentTime, now);
    return now - saved.progressAt >= MUTE_STALL_MS;
  }
  function primeRestoreAcceleration(ad, reason) {
    var saved = ad.acceleratedMedia;
    if (!saved) return;
    ad.acceleratedMedia = null;
    if (saved.unwatch) saved.unwatch();
    var rateOK = true, audioOK = true;
    try {
      if (saved.rateOwned && saved.media.playbackRate === 16) {
        saved.media.playbackRate = saved.rate;
        rateOK = saved.media.playbackRate === saved.rate;
      }
    } catch (e) { rateOK = false; }
    try {
      if (saved.muteOwned && saved.media.muted) {
        saved.media.muted = saved.muted;
        audioOK = saved.media.muted === saved.muted;
      }
    } catch (e) { audioOK = false; }
    if (!rateOK || !audioOK) state.primeAccelerationQuarantined = true;
    primeLog({ event: rateOK && audioOK ? 'acceleration-restored' : 'acceleration-restore-failed',
      reason: reason, rate: rateOK ? 'ok' : 'failed', audio: audioOK ? 'ok' : 'failed' });
  }
  function primeRestoreAudio(ad) {
    (ad.saved || []).forEach(function (x) { primeForgetSaved(x, true); });
    ad.saved = [];
  }
  function primeEndAd(reason, event) {
    var ad = state.primeBreak.ad;
    var next = primeTransition(event || 'reset');
    if (!ad) { state.primeBreak = next; return; }
    var recovery = state.primeBreak = primeTransition('recover');
    try {
      if (ad.releaseListeners) ad.releaseListeners();
      reportPrimeFrame(true);
      primeRestoreAcceleration(ad, reason);
      primeRestoreAudio(ad);
      if (ad.mode === 'conceal') post({ type: 'primeAdCover', active: false });
      if (ad.stopped && !ad.resumeRequested) post({ type: 'primeAdStop', active: false, stopID: ad.stopID });
      primeLog({ event: 'handling-end', mode: ad.mode, reason: reason, outcome: 'not-removed' });
    } finally {
      if (state.primeBreak === recovery) state.primeBreak = next;
    }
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

  // Marks the page while an ad is detected, so the ad hiding CSS applies only then.
  function setAdMarker(on) {
    var root = document.documentElement;
    if (on) { if (!root.hasAttribute(AD_ATTR)) root.setAttribute(AD_ATTR, ''); }
    else if (root.hasAttribute(AD_ATTR)) root.removeAttribute(AD_ATTR);
  }
  function restoreMedia() {
    if (!state.adMedia) return;
    var saved = state.adMedia;
    state.adMedia = null;
    if (saved.media) {
      try { if (!saved.spotify) saved.media.defaultPlaybackRate = saved.defaultRate; } catch (e) {}
      try { if (!saved.spotify) saved.media.playbackRate = saved.rate; } catch (e) {}
      if (saved.unwatch) saved.unwatch();
      // V6.18 Spotify: a mute choice the person made during the ad is theirs to keep.
      if (!saved.userAudio) { try { saved.media.muted = saved.muted; } catch (e) {} }
    }
  }

  // Sanitised [QF-AD] diagnostics. Only short codes are logged: never URLs, page text, or account data.
  // Enabled by the app in DEBUG builds only, through setAdDiagnostics.
  function skipButtonRule() {
    for (var i = 0; i < state.rules.length; i++) {
      if (state.rules[i].action === 'skip_ad_button') return state.rules[i];
    }
    return null;
  }
  function hasSkipAdsRule() {
    if (state.primeEnabledOverride !== null && typeof location !== 'undefined' && PRIME_HOST.test(location.hostname)) return state.primeEnabledOverride;
    return state.rules.some(function (r) { return r.action === 'skip_ads'; });
  }
  function isPressOnly() {
    return state.rules.some(function (r) { return r.action === 'skip_ads' && r.mediaUntouched; });
  }
  // Media the page is playing right now, wherever it lives (document, shadow root, or off the page).
  function playingMedia() {
    // Ignore feed previews without a local player boundary. Discover open shadow
    // media even when the provider never invokes the JavaScript play hook.
    var tracked = state.playedMedia;
    if (tracked && tracked.isConnected && !tracked.paused && !tracked.ended && genericPlayerScope(tracked)) return tracked;
    return queryDeepVisible('video, audio', document, function (media) {
      return media.isConnected && !media.paused && !media.ended && !!genericPlayerScope(media);
    });
  }
  function platformId() {
    return state.rules.length && state.rules[0].platformId ? state.rules[0].platformId : 'unknown';
  }
  // Local weekly metrics are independent of DEBUG logging and never contain page data.
  function adMetric(event, once) {
    var id = platformId();
    if (window !== window.top || id === 'youtube' || id === 'youtube_music' || id === 'unknown') return;
    if (once && state.adMetricFlags[event]) return;
    state.adMetricFlags[event] = true;
    post({ type: 'adMetric', event: event });
  }

  function adLog(fields) {
    if (!state.adDiagnostics) return;
    var parts = [];
    Object.keys(fields).forEach(function (key) { parts.push(key + '=' + fields[key]); });
    var line = 'platform=' + platformId() + ' ' + parts.join(' ');
    if (line === state.lastAdLog) return;
    state.lastAdLog = line;
    post({ type: 'debug', message: '[QF-AD] ' + line });
  }

  // Provider skip-button mode (QF-AD). Used only where a rule enables skip_ad_button. It clicks the
  // visible, enabled skip control that the rule names, once per control, and only while the rule's
  // ad indicator is visible. It never seeks, changes playback speed, or mutes media.
  var AD_SKIP_SUPPRESS_MS = 3000;
  function checkSkipButtonAd() {
    var rule = skipButtonRule();
    if (!rule) return;
    var now = Date.now();
    var adShowing = (rule.adSelectors || []).some(function (sel) { return !!queryDeepVisible(sel, null, isLaidOut); });
    setAdMarker(adShowing);
    var fields = { mode: 'button', ad: adShowing ? 'yes' : 'no', skip: 'none', enabled: 'no',
      attempted: 'no', outcome: 'none', recovery: 'none', reason: 'no-ad' };
    if (!adShowing) {
      if (state.awaitingRecovery) { fields.recovery = 'ad-ended'; state.awaitingRecovery = false; }
      restoreMedia();
      adLog(fields);
      return;
    }
    if (state.awaitingRecovery && now - state.lastSkipAt > AD_SKIP_SUPPRESS_MS) {
      fields.recovery = 'ad-continues';
      state.awaitingRecovery = false;
    }
    var control = null;
    for (var i = 0; i < (rule.selectors || []).length && !control; i++) {
      control = queryDeepVisible(rule.selectors[i]) || queryDeep(rule.selectors[i]);
    }
    var visible = !!control && isVisible(control);
    if (!visible) {
      // Unskippable ad (no Skip Ad control yet): fast-forward it. Skip Ad is pressed as soon as it shows.
      fields.skip = control ? 'hidden' : 'none';
      var adMedia = (document.querySelector('#movie_player video, #movie_player audio') ||
        document.querySelector('video, audio'));
      fields.reason = adMedia ? 'fallback-fast-forward' : 'no-skip-control';
      fields.outcome = adMedia ? 'fast-forwarded' : 'none';
      adLog(fields);
      if (adMedia) fastForwardAdMedia(adMedia);
      return;
    }
    var enabled = !control.disabled && control.getAttribute('aria-disabled') !== 'true';
    fields.skip = 'visible';
    fields.enabled = enabled ? 'yes' : 'no';
    if (!enabled) { fields.reason = 'skip-disabled'; adLog(fields); return; }
    if (state.lastSkipTarget === control && now - state.lastSkipAt < AD_SKIP_SUPPRESS_MS) {
      fields.reason = 'duplicate-suppressed';
      adLog(fields);
      return;
    }
    fields.attempted = 'yes';
    control.click();
    state.lastSkipTarget = control;
    state.lastSkipAt = now;
    state.awaitingRecovery = true;
    fields.outcome = 'clicked';
    fields.reason = 'clicked';
    adLog(fields);
  }

  // Social feeds: an "Ad"/"Sponsored" tag marks a feed post, not an ad break in a player. Those posts are
  // handled by hide_sponsored; counting them as breaks would inflate ad metrics and raise Strict notices.
  var SOCIAL_FEED_PLATFORMS = ['instagram', 'facebook', 'x', 'reddit', 'threads', 'tiktok', 'linkedin'];
  function isSocialFeed() { return SOCIAL_FEED_PLATFORMS.indexOf(platformId()) !== -1; }

  // Generic providers have no captured player selectors yet. Use only a local,
  // structural media boundary; never interpret a sponsored feed card as a playing ad.
  function genericPlayerScope(media) {
    if (!media || !media.isConnected) return null;
    var node = media.parentElement;
    while (node && node !== document.body && node !== document.documentElement) {
      if (node.matches('.player, [role="region"], [role="group"]') &&
          node.querySelectorAll('video, audio').length === 1) return node;
      node = node.parentElement;
    }
    // Open shadow roots may themselves be the only player boundary.
    var root = media.getRootNode();
    if (root && root.host && root.querySelectorAll('video, audio').length === 1) return root;
    return null;
  }

  // V6.09: native shows "Playback stuck" only while the page renews it. Clear it whenever the
  // measured media is gone or the page leaves, so closed players never leave a stale banner.
  var PRIME_STALL_RENEW_MS = 5000;
  function primeClearStall() {
    if (!state.primeStuckReported) return;
    state.primeStuckReported = false;
    state.primeStuckReportedAt = 0;
    if (window === window.top) post({ type: 'primeStall', active: false });
  }
  function primeTimerControl(scope) {
    return scope && queryDeepVisible('[class*="adtimeindicator" i], [class*="ad-time-indicator" i], [class*="ad-timer" i], [class*="AdTimer"], [data-testid*="ad-timer" i]', scope, function (node) {
      return primeVisibleWithin(node, scope) && !!(node.textContent || node.getAttribute('aria-label') || '').trim();
    });
  }
  function primeStillAdvertising(player) {
    return player && player.isConnected && (player.classList.contains('ad-showing') ||
      player.classList.contains('ad-interrupting') || primeTimerControl(player) || findPrimeAdLabel(player, player));
  }

  function skipPlaybackAd(genericScope) {
    // The media gate already discovers Prime's scoped player on this synchronous check.
    // Reuse that result instead of walking document and shadow roots again.
    var isPrimeVideo = PRIME_HOST.test(location.hostname);
    var find = isPrimeVideo ? queryDeep : function (selector, root) { return (root || document).querySelector(selector); };
    var genericProvider = !isPrimeVideo && !dedicatedYouTube() && isPressOnly();
    var player = genericProvider ? genericScope : isPrimeVideo ? state.primePlayer : find(
      '#movie_player, .html5-video-player, #dv-web-player, ' +
      '[class*="atvwebplayersdk-player"], [class~="ad-showing"], [class~="ad-interrupting"]'
    );
    var scope = player || document;
    var adControl = isPrimeVideo ? primeTimerControl(player) : genericProvider && !player ? null : (genericProvider ? function (selector, root) {
      return queryDeepVisible(selector, root, isVisible);
    } : find)(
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
    var signal = isAd ? 'player' : 'none';
    var pressOnly = isPrimeVideo || isPressOnly();
    // Only inside Prime's player: an "Ad" text elsewhere on the page (a badge, a card) is not an ad break.
    var primeLabel = isPrimeVideo && player ? findPrimeAdLabel(scope, player) : null;
    if (!isAd && primeLabel) { isAd = true; signal = 'label'; }
    if (isPrimeVideo) {
      var stuck = state.primeWaiting ? state.primeWaiting() : 0;
      if (stuck >= 10 && state.primeStuckReported && window === window.top &&
          Date.now() - state.primeStuckReportedAt >= PRIME_STALL_RENEW_MS) {
        // V6.09: the native banner is a lease; renew it while the stall is still measured.
        state.primeStuckReportedAt = Date.now();
        post({ type: 'primeStall', active: true });
      }
      if (stuck >= 10 && !state.primeStuckReported) {
        state.primeStuckReported = true;
        state.primeStuckReportedAt = Date.now();
        primeLog(primeBufferSnapshot(state.primeMedia, { event: 'deadlock-suspect', ad: isAd ? 'yes' : 'no', still: stuck + 's' }));
        // A stall without a 'waiting' event never reaches the native buffering state; report it so the
        // app can offer its user-controlled recovery. Nothing here reloads, seeks or resumes playback.
        if (window === window.top) post({ type: 'primeStall', active: true });
      } else if (stuck < 10 && state.primeStuckReported) {
        state.primeStuckReported = false;
        primeLog({ event: 'deadlock-cleared', ad: isAd ? 'yes' : 'no' });
        if (window === window.top) post({ type: 'primeStall', active: false });
      }
    }
    // Platforms on the global rule: an exact ad label ("Ad", "Ad 1 of 2 0:15") counts only while media plays.
    if (!isAd && genericProvider && player && !isSocialFeed() && findPrimeAdLabel(player)) { isAd = true; signal = 'label'; }
    var isSpotify = /(^|\.)spotify\.com$/.test(location.hostname);
    if (!isAd && isSpotify) {
      // The bar's labels are missing on some layouts (QF-019), so the title and Media Session also count.
      if (findSpotifyAdLabel(scope)) { isAd = true; signal = 'label'; }
      else { signal = spotifyAdSignal() || 'none'; isAd = signal !== 'none'; }
    }

    if (!isAd) {
      var ended = state.awaitingRecovery;
      state.awaitingRecovery = false;
      var noAd = { mode: 'generic', ad: 'no', recovery: ended ? 'ad-ended' : 'none', reason: 'no-ad' };
      // How long the ad was on screen, in whole seconds; no clock time or media position.
      if (state.adStartedAt) noAd.lasted = Math.round((Date.now() - state.adStartedAt) / 1000) + 's';
      if (isPrimeVideo) {
        primeEndAd('ad-ended');
        state.primeSegment = null;
        state.primeSkipUnconfirmed = false;
        state.primeSkipAttempts = 0;
        state.lastSkipTarget = null;
        state.lastSkipAt = 0;
      }
      if (isPrimeVideo && state.adStartedAt) {
        var resumed = state.primeMedia && !state.primeMedia.paused && !state.primeMedia.ended;
        primeLog({ event: 'ad-end', lasted: noAd.lasted, content: resumed ? 'playing' : 'not-playing' });
      }
      if (genericProvider) {
        state.lastSkipTarget = null;
        state.lastSkipAt = 0;
      }
      if (state.adStartedAt) adMetric('ended', true);
      state.adStartedAt = 0;
      state.adMetricFlags = {};
      // The notice closes with the ad, including between consecutive breaks, so each break is reported fresh.
      if (state.strictReported) post({ type: 'adNotice', active: false });
      state.strictReported = false;
      // Whether the play() hook has seen Spotify's player, and where it lives (no names or sources).
      if (isSpotify) noAd.played = !state.playedMedia ? 'none' : state.playedMedia.isConnected ? 'page' : 'detached';
      adLog(noAd);
      restoreMedia();
      return;
    }

    if (isPrimeVideo) {
      state.primeBreak = primeTransition('confirm');
      if (state.primeBreak.phase === 'recovering') return;
      var owner = state.primeBreak;
      var originalMedia = state.primeMedia;
      var originalSource = originalMedia && originalMedia.currentSrc;
    }
    var skipSelector =
      '.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button, ' +
      '.ytp-ad-skip-button-slot button, button[class*="skip" i], ' +
      '[class*="ad-skip-button"], [class*="skipelement-button"], ' +
      '[data-testid*="skip-ad" i], button[aria-label*="skip ad" i], ' +
      '[role="button"][aria-label*="skip ad" i], button[aria-label*="skip advertisement" i], ' +
      '[data-testid*="skip-button" i], [data-testid*="skipButton"], ' +
      '[class*="skipElement" i] button, [class*="skipElement" i][role="button"]';
    // Prime's Skip Intro and Skip Recap share the skip-element classes; they are never ad controls.
    var explicitAdSkip = /^(skip ad|skip ads|skip advertisement|skip advertisements)(\s+now)?$/i;
    var isAdSkip = function (node) {
      var label = controlLabel(node);
      return isVisible(node) && !(isPrimeVideo ? PRIME_NON_AD_SKIP : NON_AD_SKIP).test(label) &&
        (isPrimeVideo ? (explicitAdSkip.test(label) || /^skip$/i.test(label) || PRIME_LOCAL_AD_SKIP.test(label)) :
          (!pressOnly || explicitAdSkip.test(label)));
    };
    function enabledSkip(node) {
      return !!node && !node.disabled && node.getAttribute('aria-disabled') !== 'true' &&
        (!(isPrimeVideo || genericProvider) || !node.closest('[disabled], [aria-disabled="true"], [inert]'));
    }
    var skip = null, primeChoice = null;
    if (isPrimeVideo) {
      primeChoice = primeSkipChoice(player, skipSelector, isAdSkip);
      if (primeChoice.ambiguous) {
        primeEndAd('ambiguous-controls', 'gap');
        return;
      }
      skip = primeChoice.node;
    } else if (genericProvider && player) {
      // A disabled duplicate must not mask a usable provider control.
      var disabledCandidate = null;
      skip = queryDeepVisible(skipSelector, scope, function (node) {
        if (!isAdSkip(node)) return false;
        if (!disabledCandidate) disabledCandidate = node;
        return enabledSkip(node);
      }) || disabledCandidate;
    } else {
      skip = queryDeepVisible(skipSelector, scope, isAdSkip);
    }
    if (!isPrimeVideo) skip = skip || findVisibleControlByText(pressOnly ? explicitAdSkip : /^(skip|skip ad|skip ads|skip advertisement|skip advertisements)(\s+now)?$/i, scope);
    var enabled = isPrimeVideo ? primeChoice.enabled : enabledSkip(skip);
    var now = Date.now();
    var duplicate = enabled && state.lastSkipTarget === skip && now - state.lastSkipAt < AD_SKIP_SUPPRESS_MS;
    var press = enabled && !duplicate && (!isPrimeVideo || state.primeSkipAttempts < 2) &&
      (!genericProvider || !state.adMetricFlags.genericSkipAttempted);
    var media = pressOnly ? null : (isSpotify && state.playedMedia && !state.playedMedia.ended ? state.playedMedia :
      (find('video, audio', scope) || find('video, audio')));
    var startingPrimeAd = isPrimeVideo && !state.adStartedAt;
    var needsPrimeCountdown = startingPrimeAd && state.adDiagnostics ||
      isPrimeVideo && state.primeAdMode === 'accelerate' && state.primeBreak.phase !== 'released' &&
        !state.primeAccelerationQuarantined && !(state.primeBreak.ad && state.primeBreak.ad.accelerationRejected) ||
      isPrimeVideo && state.primeAdMode === 'conceal' &&
      state.primeBreak.phase !== 'released' && (!state.primeBreak.ad ||
        performance.now() - (state.primeBreak.ad.lastCoverHeartbeat || state.primeBreak.ad.startedAt) >= PRIME_COVER_HEARTBEAT_MS);
    var primeSeconds = needsPrimeCountdown ? primeCountdown(primeLabel, scope) : null;
    if (!state.adStartedAt) {
      state.adStartedAt = now;
      state.adMetricFlags = {};
      adMetric('detected', true);
      if (isPrimeVideo && state.adDiagnostics) {
        var media0 = state.primeMedia;
        var left = primeSeconds;
        var startFields = { event: 'ad-start', signal: signal, skip: skip ? (enabled ? 'enabled' : 'disabled') : 'none',
          countdown: left === null ? 'none' : left + 's', t: media0 ? Math.round(media0.currentTime || 0) + 's' : 'none',
          position: media0 && media0.currentTime > 5 ? 'mid-roll' : 'pre-roll' };
        if (left === null) startFields.timeLeaves = primeCountdownClasses(scope);
        primeLog(startFields);
      }
    }
    if (isPrimeVideo) {
      // One break can hold several ads; a segment change is not a new break (V6.10).
      var segment = primeSegment(primeLabel);
      if (segment && (!state.primeSegment || state.primeSegment.index !== segment.index)) {
        if (state.primeSegment) primeLog({ event: 'ad-segment', segment: segment.index, total: segment.total });
        state.primeSegment = segment;
      }
    }
    // A pressed Skip that left the ad on screen past the suppression window did not work.
    var continues = state.awaitingRecovery && state.lastSkipAt && now - state.lastSkipAt > AD_SKIP_SUPPRESS_MS;
    var fields = { mode: 'generic', ad: 'yes', signal: signal,
      // Provider-enforced: no Skip offered, so the ad plays normally (never seeked or hidden on Prime).
      kind: skip ? 'skippable' : 'provider-enforced',
      media: pressOnly ? 'untouched' : !media ? 'none' : media.isConnected ? 'page' : 'detached',
      skip: skip ? 'visible' : 'none', enabled: enabled ? 'yes' : 'no',
      attempted: press ? 'yes' : 'no', outcome: press ? 'clicked' : 'none',
      recovery: continues ? 'ad-continues' : 'none',
      reason: !skip ? 'no-skip-control' : !enabled ? 'skip-disabled' : duplicate ? 'duplicate-suppressed' : !press ? 'retry-limit' : 'clicked' };
    // Detection-to-press latency, and how long a pressed Skip failed to end the ad, in whole seconds.
    if (press || continues) fields.since = Math.round((now - state.adStartedAt) / 1000) + 's';
    if (continues) {
      if (isPrimeVideo) {
        state.primeSkipUnconfirmed = true;
        primeLog({ event: 'skip-unconfirmed', attempts: state.primeSkipAttempts });
      }
      if (pressOnly) adMetric('skipUnconfirmed', false);
      state.awaitingRecovery = false;
    }
    adLog(fields);
    if (pressOnly && !enabled) adMetric('noSkipAvailable', true);
    if (isPrimeVideo && (press || state.primeAdMode !== 'standard')) {
      if (state.primeBreak !== owner) return;
      var fresh = primeSkipChoice(player, skipSelector, isAdSkip);
      if (fresh.ambiguous || fresh.node !== skip || fresh.enabled !== enabled ||
          !primeOwnsAction(originalMedia, player) || originalMedia.currentSrc !== originalSource) {
        primeEndAd('action-invalidated', 'gap');
        return;
      }
    }
    if (press) {
      if (!isPrimeVideo) adMetric('skipAttempt', false);
      // Each control is pressed once; the ad check runs every half second while the ad is up.
      if (isPrimeVideo) state.primeSkipAttempts++;
      if (genericProvider) state.adMetricFlags.genericSkipAttempted = true;
      if (isPrimeVideo) {
        state.lastSkipTarget = skip;
        state.lastSkipAt = now;
        state.awaitingRecovery = true;
        skip.click();
        adMetric('skipAttempt', false);
        // A provider can replace its player or end the break inside click().
        if (state.primeBreak !== owner || state.primePageSuspended) return;
        if (!originalMedia || !originalMedia.isConnected || originalMedia.ended ||
            originalMedia.currentSrc !== originalSource || state.primeMedia !== originalMedia || primePlayerFor(originalMedia) !== player) {
          primeEndAd('skip-replacement', 'gap');
          return;
        }
        if (!primeOwnsAction(originalMedia, player)) {
          primeEndAd('skip-cleared');
          return;
        }
      } else {
        skip.click();
        state.lastSkipTarget = skip;
        state.lastSkipAt = now;
        state.awaitingRecovery = true;
      }
    }

    // Strict Ad-Free Mode: an ad with nothing to press is reported to the app, which offers a way out for as
    // long as the ad lasts. Playback is never paused, muted, or hidden here: a paused player can stay frozen,
    // and a loop fighting the provider's player is worse. The ad is not counted as removed.
    if (!isPrimeVideo && state.strictAdFree && !enabled && !state.strictReported) {
      state.strictReported = true;
      post({ type: 'adNotice', active: true });
      adLog({ mode: 'generic', ad: 'yes', strict: 'notice', outcome: 'not-removed' });
    }

    if (enabled && state.strictReported) {
      post({ type: 'adNotice', active: false });
      state.strictReported = false;
    }
    if (isPrimeVideo) {
      // V6.15: a throwing provider getter or setter must never leave a break half-handled. Release it,
      // restoring every owned property, and keep checking (Skip still works on later checks).
      try { primeHandleAd(enabled, primeSeconds); } catch (e) {
        primeLog({ event: 'handling-fault' });
        try { primeRelease('engine-fault'); } catch (ignored) {}
      }
    }

    if (pressOnly) {
      // Prime owns the ad-to-content handoff. Muting, play(), seeking, or changing the rate on
      // its media element can freeze the countdown in WKWebView, so only press its real skip UI.
      // The global rule for every other platform treats media the same way: press only.
      restoreMedia();
      return;
    }

    if (!media) { restoreMedia(); return; }
    fastForwardAdMedia(media);
    state.awaitingRecovery = true;
  }

  // Seeks an ad to its end, then plays it silently and fast. The original state is saved once
  // per media element and restored by restoreMedia when the ad ends.
  function fastForwardAdMedia(media) {
    var isSpotify = /(^|\.)spotify\.com$/.test(location.hostname);
    if (!state.adMedia || state.adMedia.media !== media) {
      restoreMedia();
      state.adMedia = {
        media: media,
        defaultRate: media.defaultPlaybackRate,
        rate: media.playbackRate,
        muted: media.muted,
        spotify: isSpotify
      };
      if (isSpotify) {
        // Spotify only (YouTube's path is unchanged): an unmute during the ad is the person's choice.
        var saved = state.adMedia;
        saved.unwatch = primeWatch(media, 'volumechange', function () { return !media.muted; }, function () {
          saved.userAudio = true;
          if (saved.unwatch) saved.unwatch();
        });
      }
    }
    // Seeking removes most ads immediately. Fast, silent playback is the fallback for
    // streams that reject seeking until their skip threshold has elapsed.
    if (isFinite(media.duration) && media.duration > 0) {
      try { media.currentTime = Math.max(0, media.duration - 0.05); } catch (e) {}
    }
    if (!(isSpotify && state.adMedia.userAudio)) media.muted = true;
    if (!isSpotify) {
      try { media.playbackRate = 16; } catch (e) { media.playbackRate = 2; }
    }
    if (!isSpotify && media.paused) media.play().catch(function () {});
  }

  // Ads only play through a media element, so with none on the page there is nothing to check.
  // Spotify is the exception: its player audio is not in the DOM, and its ads are found by
  // their labels. Both lookups are live collections, so this costs almost nothing.
  function mightBePlayingAd() {
    if (typeof location === 'undefined' || typeof document === 'undefined') return false;
    if (PRIME_HOST.test(location.hostname)) return !!primeDiscoverPlayer();
    if (!dedicatedYouTube() && state.playedMedia &&
        (state.playedMedia.ended || (!state.playedMedia.isConnected && !/(^|\.)spotify\.com$/.test(location.hostname)))) {
      state.playedMedia = null;
    }
    if (!dedicatedYouTube() && isPressOnly()) return !!playingMedia();
    if (/(^|\.)spotify\.com$/.test(location.hostname)) return !!state.playedMedia ||
      document.getElementsByTagName('audio').length > 0 || document.getElementsByTagName('video').length > 0;
    if (document.getElementsByTagName('video').length > 0 || document.getElementsByTagName('audio').length > 0) return true;
    // getElementsByTagName does not look inside shadow roots, where Prime Video's player keeps its video.
    return !!(state.playedMedia && state.playedMedia.isConnected);
  }
  var AD_CHECK_INTERVAL = 500;
  var lastAdCheck = 0;
  function checkForAd() {
    state.adCheckTimer = null;
    if (typeof document === 'undefined' || typeof location === 'undefined') return;
    lastAdCheck = Date.now();
    if (state.primePageSuspended) return;
    primeLabelProbe();
    if (!hasSkipAdsRule()) {
      // Button mode uses the same media gate: no video or audio on the page means no ad to check.
      if (skipButtonRule() && mightBePlayingAd()) checkSkipButtonAd();
      return;
    }
    // Resolve the generic player once per synchronous check; never retain its scope
    // across timer ticks or reuse it after a provider replaces the DOM.
    var generic = !PRIME_HOST.test(location.hostname) && !dedicatedYouTube() && isPressOnly();
    var genericScope = generic ? genericPlayerScope(playingMedia()) : null;
    if (!(generic ? genericScope : mightBePlayingAd())) {
      if (generic && state.playedMedia && (!state.playedMedia.isConnected || state.playedMedia.ended)) state.playedMedia = null;
      if (PRIME_HOST.test(location.hostname)) primeEndAd('media-missing', 'gap');
      if (PRIME_HOST.test(location.hostname)) {
        state.primePlayer = null;
        state.primeMedia = null;
        state.playedMedia = null;
        state.primeWaiting = null;
        primeClearStall();
        state.primeSkipAttempts = 0;
        state.primeSkipUnconfirmed = false;
        state.lastSkipAt = 0;
        state.adMetricFlags = {};
      }
      if (state.strictReported) post({ type: 'adNotice', active: false });
      state.strictReported = false;
      state.adStartedAt = 0;
      state.awaitingRecovery = false;
      state.lastSkipTarget = null;
      if (!dedicatedYouTube() && isPressOnly()) {
        state.lastSkipAt = 0;
        state.adMetricFlags = {};
      }
      restoreMedia();
      return;
    }
    skipPlaybackAd(genericScope);
  }
  // Page changes ask for a check, at most once per AD_CHECK_INTERVAL. YouTube changes its DOM
  // many times a second while scrolling or playing, and each check queries the whole player.
  function scheduleAdCheck() {
    if (state.primePageSuspended || state.adCheckTimer !== null) return;
    var wait = Math.max(100, AD_CHECK_INTERVAL - (Date.now() - lastAdCheck));
    state.adCheckTimer = setTimeout(checkForAd, wait);
  }

  function updateAdSkipping() {
    var enabled = hasSkipAdsRule() || !!skipButtonRule();
    if (enabled && state.adTimer === null) {
      adLog({ mode: hasSkipAdsRule() ? 'generic' : 'button', observer: 'started' });
      checkForAd();
      // One quick follow-up catches players initialized just after document start. Thereafter,
      // mutations drive checks and this low-frequency timer is only a safety net.
      state.adCheckTimer = setTimeout(checkForAd, 200);
      // Share the existing one-second timer with the two-second history fallback.
      // History hooks remain immediate, including when the player is idle.
      if (state.historyTimer !== null) clearInterval(state.historyTimer);
      state.historyTimer = null;
      var historyTick = false;
      state.adTimer = setInterval(function () {
        historyTick = !historyTick;
        if (!historyTick) checkHistoryFallback();
        if (state.adCheckTimer === null && Date.now() - lastAdCheck >= 900) checkForAd();
      }, 1000);
    } else if (!enabled && state.adTimer !== null) {
      adLog({ mode: hasSkipAdsRule() ? 'generic' : 'button', observer: 'stopped' });
      clearInterval(state.adTimer);
      state.adTimer = null;
      if (state.adCheckTimer !== null) clearTimeout(state.adCheckTimer);
      state.adCheckTimer = null;
      primeEndAd('filter-disabled');
      if (state.strictReported) post({ type: 'adNotice', active: false });
      state.strictReported = false;
      state.adStartedAt = 0;
      state.awaitingRecovery = false;
      state.lastSkipTarget = null;
      if (!dedicatedYouTube()) state.playedMedia = null;
      restoreMedia();
      setAdMarker(false);
    }
    if (!enabled && state.historyTimer === null) {
      state.historyTimer = setInterval(checkHistoryFallback, 2000);
    }
  }

  // MARK: autohide_top / autohide_bottom
  // While the person scrolls down, slide the site's own top and/or bottom bar out of view so
  // the page fills the screen; scrolling up, reaching the top, or a new page brings them back.
  // The bars are found by what's pinned to the screen edge rather than by site-specific
  // selectors, so it works on any platform. Anything taller than a fifth of the screen is left
  // alone (YouTube's pinned video player, dialogs). Moving them with `translate` doesn't change
  // the page's layout, so hiding can't shift the scroll position.
  var chrome = { hidden: false, lastY: 0, run: 0, bars: [], lastMissAt: 0, immersive: false,
    idleTimer: null, idleUntil: 0, restoreTimer: null, restoreUntil: 0 };
  // A scan that found no bar is retried at most this often: each scan forces layout reads, and a
  // downward scroll fires many events (QF-012: one full scan per event before this limit).
  var CHROME_RETRY_MS = 500;

  function chromeEdges() {
    var edges = { top: false, bottom: false };
    state.rules.forEach(function (r) {
      if (r.action === 'autohide_top') edges.top = true;
      if (r.action === 'autohide_bottom') edges.bottom = true;
    });
    return edges;
  }
  var PROTECTED_BAR = 'dialog,[role="dialog"],[aria-modal="true"],[role="alertdialog"],[role="menu"],' +
    'video,audio,iframe,textarea,[contenteditable="true"],[role="textbox"],[role="slider"],' +
    'input[type="range"],.player,.player-controls,ytmusic-player-bar';
  function pinnedBarsAt(y) {
    var found = [];
    var nearTop = y < window.innerHeight / 2;
    function add(el) {
      if (!el || found.indexOf(el) !== -1) return;
      var box = el.getBoundingClientRect();
      var touchesEdge = nearTop ? box.top <= 8 : box.bottom >= window.innerHeight - 8;
      if (!touchesEdge || box.height <= 0 || box.height >= window.innerHeight * 0.2) return;
      if (el.contains(document.activeElement) || el.closest(PROTECTED_BAR) || el.querySelector(PROTECTED_BAR)) return;
      if (el.matches('button,a,input,[role="button"]')) return;
      found.push(el);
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
      // Keep provider animations intact. Never assign the transition shorthand:
      // assigning it also resets independently authored transition longhands.
      var style = bar.el.style;
      bar.previous = style.getPropertyValue('translate');
      bar.priority = style.getPropertyPriority('translate');
      style.setProperty('translate', bar.offset, 'important');
      bar.applied = style.getPropertyValue('translate');
    });
    // Pages often create their navigation after the script boots. Keep retrying until
    // at least one matching bar exists instead of recording a false hidden state.
    chrome.hidden = chrome.bars.length > 0;
    chrome.lastMissAt = chrome.hidden ? 0 : Date.now();
  }
  function showChrome() {
    chrome.bars.forEach(function (bar) {
      var style = bar.el.style;
      if (style.getPropertyValue('translate') !== bar.applied || style.getPropertyPriority('translate') !== 'important') return;
      if (bar.previous) style.setProperty('translate', bar.previous, bar.priority);
      else style.removeProperty('translate');
    });
    chrome.bars = [];
    chrome.hidden = false;
  }
  // Feeds that scroll inside their own element (TikTok, Facebook) never move the web view's scroll view,
  // so the app is told here: controls fade while scrolling down and return after a short pause, because
  // a paging feed (TikTok) only ever scrolls down. Only a boolean is sent.
  var INNER_SCROLL_IDLE_MS = 1200;
  function setInnerImmersive(on) {
    if (chrome.immersive === on) return;
    chrome.immersive = on;
    if (window === window.top) post({ type: 'pageScroll', immersive: on });
  }
  function reportInnerScroll(y) {
    if (y < 40 || chrome.run < -40) setInnerImmersive(false);
    else if (chrome.run > 30) setInnerImmersive(true);
    chrome.idleUntil = Date.now() + INNER_SCROLL_IDLE_MS;
    // Nested scrollers can fire every frame. One timer follows the moving deadline instead of
    // cancelling and allocating another timeout for every event.
    if (chrome.idleTimer !== null) return;
    function settle() {
      var remaining = chrome.idleUntil - Date.now();
      if (remaining > 0) {
        chrome.idleTimer = setTimeout(settle, remaining);
        return;
      }
      chrome.idleTimer = null;
      setInnerImmersive(false);
    }
    chrome.idleTimer = setTimeout(settle, INNER_SCROLL_IDLE_MS);
  }
  function scheduleInstagramChromeRestore() {
    if (platformId() !== 'instagram') return;
    chrome.restoreUntil = Date.now() + INNER_SCROLL_IDLE_MS;
    if (chrome.restoreTimer !== null) return;
    function settle() {
      var remaining = chrome.restoreUntil - Date.now();
      if (remaining > 0) {
        chrome.restoreTimer = setTimeout(settle, remaining);
        return;
      }
      chrome.restoreTimer = null;
      if (chrome.hidden) showChrome();
    }
    chrome.restoreTimer = setTimeout(settle, INNER_SCROLL_IDLE_MS);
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
    scheduleInstagramChromeRestore();
    if (!isDocumentScroll) reportInnerScroll(y);
    if (y < 40 || chrome.run < -40) {
      if (chrome.hidden) showChrome();
    } else if (chrome.run > 30) {
      if (!chrome.hidden && Date.now() - chrome.lastMissAt >= CHROME_RETRY_MS) hideChrome();
    }
  }

  // A new Prime title (pathname) is a new session: end the break so its stop, cover and Show player
  // never apply to the next title. Query-only updates (autoplay, timestamps) keep the break (V6.06).
  function primeTitleChanged() {
    if (typeof location === 'undefined' || !PRIME_HOST.test(location.hostname)) return;
    var title = location.pathname;
    var previous = state.primeTitlePath;
    state.primeTitlePath = title;
    if (previous === undefined || previous === title) return;
    primeEndAd('navigation');
    state.primeMonitorSample = null;
    primeClearStall();
    state.primeSkipAttempts = 0;
    state.primeSkipUnconfirmed = false;
    state.lastSkipTarget = null;
    state.lastSkipAt = 0;
  }

  function checkLocation() {
    var path = currentPath();
    if (state.lastPath !== path && state.rules.some(isShelfRule)) scheduleScan();
    state.lastPath = path;
    primeTitleChanged();
    if (chrome.hidden) showChrome();
    chrome.lastMissAt = 0; // a new page may have its bars already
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
  }

  function checkHistoryFallback() {
    if (currentPath() !== state.lastPath) checkLocation();
  }

  // Ad schedule removal (YouTube). A rule may name `ad_response_keys`. While that rule is on, the
  // engine deletes those keys from YouTube's player response before the player reads it, so no ad is
  // scheduled. Only the player response is touched: the initial ytInitialPlayerResponse global and
  // fetch responses from the player endpoint. JSON.parse is not replaced.
  // The player response arrives from "player", or bundled with the watch page from "get_watch" (mobile).
  var PLAYER_ENDPOINT = /\/youtubei\/v1\/(player|get_watch)(\?|$|\/)/;
  function isPlayerEndpoint(url) { return PLAYER_ENDPOINT.test(String(url || '')); }
  var playerHooksInstalled = false;
  function adResponseKeys() {
    for (var i = 0; i < state.rules.length; i++) {
      var keys = state.rules[i].adResponseKeys;
      if (keys && keys.length) return keys;
    }
    return null;
  }
  // DEBUG diagnostics only: the YouTube API endpoint name (for example "player"), never a query or ID.
  function endpointName(url) {
    var match = /\/youtubei\/v1\/([a-z_\/]{1,40})/i.exec(String(url || ''));
    return match ? match[1] : '';
  }
  function noteEndpoint(source, url) {
    if (!state.adDiagnostics) return;
    var name = endpointName(url);
    if (name) adLog({ mode: 'schedule', source: source, endpoint: name });
  }
  function pruneAdKeys(data, source) {
    var keys = adResponseKeys();
    if (!keys || !data || typeof data !== 'object') return data;
    var removed = 0;
    // get_watch can return a list of parts; each part, and its playerResponse, may carry ads.
    var parts = Array.isArray(data) ? data : [data];
    var targets = [];
    parts.forEach(function (part) {
      if (!part || typeof part !== 'object') return;
      targets.push(part);
      if (part.playerResponse && typeof part.playerResponse === 'object') targets.push(part.playerResponse);
    });
    // Key names only (for example adPlacements), never values.
    var present = '';
    if (state.adDiagnostics) {
      var names = [];
      targets.forEach(function (t) {
        Object.keys(t).forEach(function (k) { if (/ad/i.test(k) && k.length < 40 && names.indexOf(k) === -1) names.push(k); });
      });
      present = names.join('+') || 'none';
    }
    targets.forEach(function (target) {
      if (!target || typeof target !== 'object') return;
      keys.forEach(function (key) {
        if (Object.prototype.hasOwnProperty.call(target, key)) { delete target[key]; removed++; }
      });
    });
    adLog({ mode: 'schedule', source: source || 'unknown', adKeys: present, removed: removed });
    return data;
  }
  // Player responses loaded with XMLHttpRequest: only requests to the player endpoint are read
  // through the prune step. The result is cached per response, so repeated reads parse once.
  function hookPlayerXHR() {
    var XHR = window.XMLHttpRequest;
    if (!XHR || !XHR.prototype) return;
    var proto = XHR.prototype;
    var nativeOpen = proto.open;
    proto.open = function (method, url) {
      noteEndpoint('xhr', url);
      this.__stillfeedPlayer = isPlayerEndpoint(url);
      return nativeOpen.apply(this, arguments);
    };
    function prunedText(xhr, raw) {
      if (!xhr.__stillfeedPlayer || xhr.readyState !== 4 || typeof raw !== 'string' || !adResponseKeys()) return raw;
      if (xhr.__stillfeedRaw === raw) return xhr.__stillfeedText;
      var out = raw;
      try { out = JSON.stringify(pruneAdKeys(JSON.parse(raw), 'xhr')); } catch (e) { /* not JSON: leave it */ }
      xhr.__stillfeedRaw = raw;
      xhr.__stillfeedText = out;
      return out;
    }
    var textDesc = Object.getOwnPropertyDescriptor(proto, 'responseText');
    if (textDesc && textDesc.get && textDesc.configurable) {
      Object.defineProperty(proto, 'responseText', {
        configurable: true, enumerable: textDesc.enumerable,
        get: function () { return prunedText(this, textDesc.get.call(this)); }
      });
    }
    var responseDesc = Object.getOwnPropertyDescriptor(proto, 'response');
    if (responseDesc && responseDesc.get && responseDesc.configurable) {
      Object.defineProperty(proto, 'response', {
        configurable: true, enumerable: responseDesc.enumerable,
        get: function () {
          var raw = responseDesc.get.call(this);
          if (typeof raw === 'string') return prunedText(this, raw);
          if (raw && typeof raw === 'object' && this.__stillfeedPlayer && this.readyState === 4) return pruneAdKeys(raw, 'xhr');
          return raw;
        }
      });
    }
  }
  function hookPlayerResponses() {
    if (playerHooksInstalled) return;
    playerHooksInstalled = true;
    // First page load: YouTube assigns the player response to a global before the player starts.
    try {
      var desc = Object.getOwnPropertyDescriptor(window, 'ytInitialPlayerResponse');
      if (!desc || desc.configurable) {
        var initial = desc && 'value' in desc ? pruneAdKeys(desc.value, 'initial') : undefined;
        Object.defineProperty(window, 'ytInitialPlayerResponse', {
          configurable: true,
          get: function () { return initial; },
          set: function (value) { initial = pruneAdKeys(value, 'initial'); }
        });
      }
    } catch (e) { /* leave the page's own value alone */ }
    hookPlayerXHR();
    // In-app navigation: YouTube fetches each new player response from the player endpoint.
    var nativeFetch = window.fetch;
    if (typeof nativeFetch !== 'function' || typeof window.Response !== 'function') return;
    window.fetch = function (input) {
      var request = nativeFetch.apply(this, arguments);
      var url = typeof input === 'string' ? input : (input && input.url) || '';
      noteEndpoint('fetch', url);
      if (!isPlayerEndpoint(url) || !adResponseKeys()) return request;
      return request.then(function (response) {
        return response.clone().json().then(function (data) {
          var headers = new window.Headers(response.headers);
          headers.delete('content-length');
          headers.delete('content-encoding');
          return new window.Response(JSON.stringify(pruneAdKeys(data, 'fetch')),
            { status: response.status, statusText: response.statusText, headers: headers });
        }).catch(function () { return response; });
      });
    };
  }

  // DEBUG-only ad probe (Spotify, Instagram). Finds where a provider's ads arrive, so a removal rule
  // can be written from evidence. Logs only host labels, path names with IDs replaced, API operation
  // names, and ad-related key names. Never URLs, query values, IDs, response values, or account data.
  // Prime playback stall isolation: never clone or inspect its fetch/XHR responses.
  var PROBE_PLATFORMS = ['spotify', 'instagram'];
  var probeInstalled = false;
  var probeSeen = new Set();
  var MAX_PROBE_LINES = 256;
  function probeHost(hostname) {
    var host = String(hostname || '').toLowerCase();
    var own = host.replace(/(^|\.)(spotify\.com|instagram\.com)$/, '');
    if (own !== host) return own || '@';
    return host.slice(0, 60);
  }
  // Service names (gabo-receiver-service, v1) are kept. IDs are replaced: anything with a digit
  // and 6+ characters, numbers, and long mixed-case base62 tokens.
  function probeSegment(segment) {
    if (!/^[a-z][a-z0-9_-]{0,39}$/i.test(segment)) return ':id';
    if (/\d/.test(segment) && segment.length >= 6) return ':id';
    if (segment.length >= 16 && /^[A-Za-z0-9]+$/.test(segment) && /[A-Z]/.test(segment) && /[a-z]/.test(segment)) return ':id';
    return segment;
  }
  function probeEndpoint(url) {
    try {
      var u = new URL(String(url || ''), location.href);
      var path = u.pathname.split('/').filter(Boolean).slice(0, 5).map(probeSegment).join('/') || '-';
      var op = u.searchParams.get('operationName') || '';
      return { host: probeHost(u.hostname), path: path, op: /^[A-Za-z0-9_]{1,60}$/.test(op) ? op : '' };
    } catch (e) { return null; }
  }
  function probeFriendlyName(body) {
    var text = typeof body === 'string' ? body
      : (typeof URLSearchParams === 'function' && body instanceof URLSearchParams) ? body.toString() : '';
    // Instagram form bodies carry fb_api_req_friendly_name; Spotify JSON bodies carry operationName.
    var match = /(?:^|&)fb_api_req_friendly_name=([A-Za-z0-9_]{1,60})(?:&|$)/.exec(text) ||
      /"operationName"\s*:\s*"([A-Za-z0-9_]{1,60})"/.exec(text);
    return match ? match[1] : '';
  }
  // camelCase (adSlots, isAd), snake_case (ad_id, is_ad), and sponsor/promoted/advert words.
  function isAdKey(key) {
    return /^ads?([A-Z_]|$)/.test(key) || /[a-z0-9](Ad|Ads)([A-Z_]|$)/.test(key) ||
      /(^|_)ads?(_|$)/.test(key) || /sponsor|promot|advert|commercial/i.test(key);
  }
  function probeAdKeys(data) {
    var names = [];
    var stack = [[data, 0]];
    var visited = 0;
    while (stack.length && visited < 3000 && names.length < 12) {
      var item = stack.pop();
      var node = item[0];
      visited++;
      if (!node || typeof node !== 'object' || item[1] > 8) continue;
      if (Array.isArray(node)) {
        for (var i = 0; i < node.length && i < 50; i++) stack.push([node[i], item[1] + 1]);
        continue;
      }
      Object.keys(node).forEach(function (key) {
        if (key.length < 40 && isAdKey(key) && names.indexOf(key) === -1 && names.length < 12) names.push(key);
        stack.push([node[key], item[1] + 1]);
      });
    }
    return names;
  }
  function probeLog(source, ep, op, body, adKeys) {
    var line = [source, ep.host, ep.path, op, body, adKeys.join('+')].join('|');
    if (!state.adDiagnostics || probeSeen.has(line)) return;
    if (probeSeen.size >= MAX_PROBE_LINES) probeSeen.delete(probeSeen.values().next().value);
    probeSeen.add(line);
    adLog({ mode: 'probe', source: source, host: ep.host, endpoint: ep.path, op: op || '-',
      body: body, adKeys: adKeys.join('+') || 'none' });
  }
  function probeText(source, ep, op, text) {
    if (typeof text !== 'string' || text.length > 2000000) return;
    var body = text.replace(/^for \(;;\);/, '');
    var first = body.charAt(0);
    if (first !== '{' && first !== '[') { probeLog(source, ep, op, 'text', []); return; }
    try { probeLog(source, ep, op, 'json', probeAdKeys(JSON.parse(body))); } catch (e) { probeLog(source, ep, op, 'text', []); }
  }
  function hookProbe() {
    if (probeInstalled || !state.adDiagnostics || PROBE_PLATFORMS.indexOf(platformId()) === -1) return;
    probeInstalled = true;
    var nativeFetch = window.fetch;
    if (typeof nativeFetch === 'function') {
      window.fetch = function (input, init) {
        var request = nativeFetch.apply(this, arguments);
        var ep = probeEndpoint(typeof input === 'string' ? input : (input && input.url) || '');
        if (!ep) return request;
        var op = ep.op || probeFriendlyName(init && init.body);
        request.then(function (response) {
          if (!state.adDiagnostics) return;
          var length = Number(response.headers && response.headers.get('content-length'));
          if (length > 2000000) return;
          var type = (response.headers && response.headers.get('content-type')) || '';
          if (!/json|javascript|text/i.test(type)) { probeLog('fetch', ep, op, 'media', []); return; }
          response.clone().text().then(function (text) { probeText('fetch', ep, op, text); }).catch(function () {});
        }).catch(function () {});
        return request;
      };
    }
    var XHR = window.XMLHttpRequest;
    if (!XHR || !XHR.prototype) return;
    var proto = XHR.prototype;
    var nativeOpen = proto.open;
    var nativeSend = proto.send;
    proto.open = function (method, url) {
      this.__stillfeedProbe = probeEndpoint(url);
      return nativeOpen.apply(this, arguments);
    };
    proto.send = function (body) {
      var xhr = this;
      var ep = xhr.__stillfeedProbe;
      if (ep) {
        var op = ep.op || probeFriendlyName(body);
        xhr.addEventListener('load', function () {
          if (!state.adDiagnostics) return;
          var type = xhr.responseType;
          if (type === 'json') { probeLog('xhr', ep, op, 'json', probeAdKeys(xhr.response)); return; }
          if (type && type !== 'text') { probeLog('xhr', ep, op, 'media', []); return; }
          if (!/json|javascript|text/i.test(xhr.getResponseHeader('content-type') || '')) { probeLog('xhr', ep, op, 'media', []); return; }
          probeText('xhr', ep, op, xhr.responseText);
        }, { once: true });
      }
      return nativeSend.apply(this, arguments);
    };
  }

  // DEBUG-only sponsored-label probe (QF-SOCIAL-001). For each element whose whole text or aria-label is
  // exactly an ad label, logs the label word and the structure of its ancestors (tag, role, and the
  // data-testid / data-e2e / data-pagelet values with digits masked), plus whether hide_sponsored's
  // selectors reach it. Never logs post text, URLs, names, IDs or account data.
  var LABEL_PROBE_PLATFORMS = SOCIAL_FEED_PLATFORMS;
  var LABEL_PROBE_WORD = /^(sponsored|ad|promoted)$/i;
  var LABEL_PROBE_MS = 3000;
  var labelProbeTimer = null;
  var labelProbeSeen = new Set();
  function probeAttr(value) {
    var masked = String(value).replace(/\d+/g, '#');
    return /^[A-Za-z_#:.-]{1,40}$/.test(masked) ? masked : ':id';
  }
  function probeNode(node) {
    var out = node.tagName.toLowerCase();
    var role = node.getAttribute('role');
    if (role && /^[a-z]{1,20}$/.test(role)) out += '[role=' + role + ']';
    ['data-testid', 'data-e2e', 'data-pagelet'].forEach(function (name) {
      var value = node.getAttribute(name);
      if (value) out += '[' + name + '=' + probeAttr(value) + ']';
    });
    return out;
  }
  function probeLabels() {
    if (!state.adDiagnostics || LABEL_PROBE_PLATFORMS.indexOf(platformId()) === -1) return;
    var rule = null;
    state.rules.forEach(function (r) { if (r.key === 'hide_sponsored' && r.selectors.length) rule = r; });
    var els = document.querySelectorAll('span, a, [aria-label]');
    for (var i = 0; i < els.length && i < 3000 && labelProbeSeen.size < 64; i++) {
      var el = els[i];
      var aria = (el.getAttribute('aria-label') || '').trim();
      var text = (el.textContent || '').length <= 24 ? (el.textContent || '').trim() : '';
      var via = LABEL_PROBE_WORD.test(aria) ? 'aria' : LABEL_PROBE_WORD.test(text) ? 'text' : null;
      if (!via) continue;
      var word = (via === 'aria' ? aria : text).toLowerCase();
      var chain = [], covered = 'no';
      var node = el.parentElement;
      for (var depth = 1; node && node !== document.body && depth <= 10; depth++) {
        chain.push(probeNode(node));
        if (covered === 'no' && rule && node.matches(rule.selectors.join(','))) covered = 'depth' + depth;
        node = node.parentElement;
      }
      var line = word + '|' + via + '|' + covered + '|' + chain.join('>');
      if (labelProbeSeen.has(line)) continue;
      labelProbeSeen.add(line);
      adLog({ mode: 'label-probe', label: word, via: via, rule: rule ? 'on' : 'off', covered: covered,
        chain: chain.join('>') || '-' });
    }
  }
  function startLabelProbe() {
    if (labelProbeTimer || !state.adDiagnostics || LABEL_PROBE_PLATFORMS.indexOf(platformId()) === -1) return;
    labelProbeTimer = setInterval(probeLabels, LABEL_PROBE_MS);
  }

  function apply(raw) {
    state.rules = normalise(raw);
    if (state.observer && !dedicatedYouTube()) observePageChanges();
    if (adResponseKeys()) hookPlayerResponses();
    if (hasSkipAdsRule()) hookPlayedMedia();
    hookProbe();
    startLabelProbe();
    writeStyle();
    checkLocation();
    updateAdSkipping();
    scheduleScan();
    // Separate header/footer scrolling modes start visible and react to the next scroll.
    if (chrome.hidden) showChrome();
  }

  function observePageChanges() {
    if (!state.observer) return;
    var options = { childList: true, subtree: true };
    if (state.rules.some(isBannerRule) || state.rules.some(isShelfRule)) {
      options.attributes = true;
      options.attributeFilter = ['aria-label', 'data-testid', 'class', 'role', 'contenteditable', 'aria-modal', 'href'];
      if (state.rules.some(isShelfRule)) {
        options.characterData = true;
        options.attributeFilter.push('aria-labelledby', 'aria-current', 'aria-pressed', 'id');
      }
    }
    state.observer.observe(document.documentElement, options);
  }

  window.__stillfeed = {
    setAdDiagnostics: function (on) {
      state.adDiagnostics = !!on;
      state.lastAdLog = '';
      startLabelProbe();
    },
    setPrimeAdMode: function (mode) {
      if (mode !== 'conceal' && mode !== 'strict' && mode !== 'accelerate') mode = 'standard';
      // V6.16: device runs must show which mode the app requested (enum only).
      primeLog({ event: 'ad-mode', mode: mode });
      if (mode === state.primeAdMode) return;
      primeEndAd('mode-changed');
      state.primeAdMode = mode;
      if (typeof location !== 'undefined' && PRIME_HOST.test(location.hostname) && hasSkipAdsRule()) scheduleAdCheck();
    },
    // Explicit recovery: reveal the provider player for this break without altering playback.
    // V6.08: the latest monitor snapshot, enums only (no URLs, titles, positions or page text).
    primeSignals: function () {
      var copy = {};
      Object.keys(state.primeSignals || {}).forEach(function (key) { copy[key] = state.primeSignals[key]; });
      return copy;
    },
    // The caller returns the coverID it was shown; an untagged or older reveal is ignored (V6.06).
    primeRevealPlayer: function (coverID) {
      var ad = state.primeBreak.ad;
      if (!PRIME_HOST.test(location.hostname) || !ad || ad.mode !== 'conceal' ||
          typeof coverID !== 'string' || ad.coverID !== coverID) return;
      primeRelease('user-reveal');
    },
    // Reserve one document-local command. Native and page clocks have independent
    // deadlines. Neither a duplicate request nor a heartbeat extends this one.
    beginPrimeSettings: function (revision, frameID) {
      if (state.primePageSuspended || !PRIME_HOST.test(location.hostname) ||
          !Number.isSafeInteger(revision) || revision <= state.primeSettingsRevision ||
          !frameID || frameID !== (window === window.top ? 'main' : state.primeFrameID) ||
          !window.crypto || typeof window.crypto.randomUUID !== 'function') return null;
      var ticket = window.crypto.randomUUID();
      state.primeSettingsRevision = revision;
      state.primePendingSettings = { ticket: ticket, expires: performance.now() + 2000 };
      return ticket;
    },
    syncPrimeSettings: function (mode, enabled, revision, ticket, rulesJSON) {
      var pending = state.primePendingSettings;
      if (!pending || state.primePageSuspended || revision !== state.primeSettingsRevision ||
          ticket !== pending.ticket) return false;
      // Consume before parsing or dispatching. Invalid payloads cannot be replayed.
      state.primePendingSettings = null;
      if (performance.now() >= pending.expires || typeof enabled !== 'boolean' ||
          ['standard', 'conceal', 'strict', 'accelerate'].indexOf(mode) < 0) return false;
      var raw;
      if (rulesJSON !== undefined && rulesJSON !== null) {
        if (window !== window.top || typeof rulesJSON !== 'string') return false;
        try { raw = JSON.parse(rulesJSON); } catch (e) { return false; }
        if (!Array.isArray(raw)) return false;
      }
      state.primeEnabledOverride = enabled;
      window.__stillfeed.setPrimeAdMode(mode);
      if (!enabled) {
        primeEndAd('rule-disabled');
        state.primeSkipAttempts = 0;
        state.primeSkipUnconfirmed = false;
        state.lastSkipAt = 0;
      } else hookPlayedMedia();
      if (raw) { unhideAll(); apply(raw); }
      else updateAdSkipping();
      return true;
    },
    // The person chose "Watch ad" after a Strict stop: play again; this ad is not paused a second time.
    primeResume: function (stopID) {
      var ad = state.primeBreak.ad;
      if (!ad || ad.stopID !== stopID || ad.mode !== 'strict' || !ad.stopped || ad.resumeRequested || state.primePageSuspended) return;
      var media = ad.stoppedMedia;
      if (performance.now() - ad.startedAt >= STALE_AD_MS || !media || !media.isConnected ||
          media.ended || media !== state.primeMedia || primePlayerFor(media) !== ad.stoppedPlayer ||
          media.currentSrc !== ad.stoppedSource || !primeOwnsAction(media, ad.stoppedPlayer)) {
        primeRelease('resume-expired');
        return;
      }
      // Consume before play(), which can synchronously reenter the bridge.
      ad.resumeRequested = true;
      reportPrimeFrame(true);
      post({ type: 'primeAdStop', active: false, stopID: stopID });
      if (state.primeBreak.ad !== ad || !media.paused) return;
      try {
        Promise.resolve(media.play()).then(function () {
          if (state.primeBreak.ad === ad) primeLog({ event: 'strict-resume', result: 'played' });
        }, function () {
          if (state.primeBreak.ad === ad) primeLog({ event: 'strict-resume', result: 'failed' });
        });
      } catch (e) {
        if (state.primeBreak.ad === ad) primeLog({ event: 'strict-resume', result: 'failed' });
      }
    },
    setStrictAdFree: function (on) {
      if (state.strictAdFree === !!on) return;
      state.strictAdFree = !!on;
      if (!on && state.strictReported) post({ type: 'adNotice', active: false });
      state.strictReported = false;
      if (state.strictAdFree && hasSkipAdsRule()) scheduleAdCheck();
    },
    boot: function (raw) {
      apply(raw);
      primeFrameReady();
      window.addEventListener('pageshow', function () {
        var restored = state.primePageSuspended;
        state.primePageSuspended = false;
        if (restored && window === window.top && PRIME_HOST.test(location.hostname)) {
          post({ type: 'primeSettingsRefresh' });
        }
        state.primeFrameLastReport = 0;
        primeFrameReady();
        if (PRIME_HOST.test(location.hostname) && hasSkipAdsRule()) scheduleAdCheck();
      });
      hookHistory();
      window.addEventListener('wheel', blockScroll, { capture: true, passive: false });
      window.addEventListener('touchmove', blockScroll, { capture: true, passive: false });
      window.addEventListener('keydown', blockKeys, true);
      document.addEventListener('click', interceptClick, true);
      // Leaving the page mid-ad restores audio and tells the app to drop any cover (QF-PRIME-ADS-003).
      window.addEventListener('pagehide', function () {
        if (PRIME_HOST.test(location.hostname)) {
          state.primePageSuspended = true;
          state.primePendingSettings = null;
          primeClearStall();
          if (state.adCheckTimer !== null) clearTimeout(state.adCheckTimer);
          state.adCheckTimer = null;
          state.adStartedAt = 0;
          state.adMetricFlags = {};
          state.awaitingRecovery = false;
          state.lastSkipTarget = null;
          state.lastSkipAt = 0;
          state.primeSkipAttempts = 0;
          state.primeSkipUnconfirmed = false;
          if (state.strictReported) post({ type: 'adNotice', active: false });
          state.strictReported = false;
        }
        primeEndAd('leave');
        if (window !== window.top && state.primeFrameID && PRIME_HOST.test(location.hostname)) post({ type: 'primeFrameGone', frameID: state.primeFrameID });
        state.primeFrameID = null;
        if (/(^|\.)spotify\.com$/.test(location.hostname)) restoreMedia();
      });
      // Scroll does not bubble, so capture on document to see the nested scrollers used by
      // YouTube, YouTube Music, Instagram, and Prime Video.
      document.addEventListener('scroll', chromeScrolled, { capture: true, passive: true });
      document.addEventListener('focusin', function (event) {
        if (state.rules.some(isShelfRule) || state.rules.some(isBannerRule)) scheduleScan([event.target]);
        if (chrome.hidden && chrome.bars.some(function (bar) { return bar.el.contains(event.target); })) showChrome();
      }, true);
      document.addEventListener('focusout', function (event) {
        if (state.rules.some(isShelfRule) || state.rules.some(isBannerRule)) scheduleScan([event.target]);
      }, true);
      state.observer = new MutationObserver(function (records) {
        // Ignore unrelated text churn such as a player's elapsed-time clock.
        if (records.every(function (record) {
          return record.type === 'characterData' && !record.target.parentElement?.closest('h2,h3,[role="heading"]');
        })) return;
        // Deduplicate this delivery before merging with the pending scan.
        var seen = new Set();
        var roots = [];
        function add(el) { if (!seen.has(el)) { seen.add(el); roots.push(el); } }
        var guarded = state.rules.some(isShelfRule) || state.rules.some(isBannerRule);
        records.forEach(function (record) {
          if (guarded) {
            if (record.type === 'attributes') add(record.target);
            if (record.type === 'characterData' && record.target.parentElement) add(record.target.parentElement);
            if (record.removedNodes.length && record.target.nodeType === 1) {
              var container = record.target.closest('section,[role="region"],[data-testid],aside,[aria-label],.ad-banner,[' + HIDDEN + ']');
              if (container) add(container);
            }
          }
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
      observePageChanges();
      document.addEventListener('DOMContentLoaded', function () { writeStyle(); scheduleScan(); });
    },
    update: function (raw) { unhideAll(); apply(raw); }
  };
})();
