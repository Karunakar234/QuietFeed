// Facebook Reels playback coordinator (QF-FB-REELS-001, full-screen pager QF-FB-REELS-002). Runs only on facebook.com /reel and /reels pages and
// leaves Facebook's own player, controls, recommendations and account settings in charge. It only:
//   - keeps one reel playing: the one that fills the screen; off-screen and stray videos are paused;
//   - resumes the visible reel after a swipe, a comment sheet or a return from the background, unless the person
//     paused it; a reel the person paused stays paused;
//   - carries the person's sound choice to the next reel, and replays a reel that ended without advancing;
//   - restores the playback position if a comment sheet resets it;
//   - turns a double tap into a press of Facebook's own Like button, reported only once Facebook shows it liked;
//   - reports playback state to QuietFeed (state words and booleans only, never content, links or account data);
//   - makes Facebook's own snap list a one-reel-per-screen pager at the measured viewport height (scoped CSS on
//     the list Facebook already scrolls; no rebuilt feed, no forced scroll positions while the person swipes);
//   - switches playback only once a swipe settles (with hysteresis), and holds the reel behind an open sheet.
// Event driven (no polling); idempotent per document; every listener, observer and timer is removed on leaving Reels.
(function () {
  if (location.protocol !== 'https:' || !/(^|\.)facebook\.com$/i.test(location.hostname)) return;
  if (window.__quietfeedFacebookReels) { window.__quietfeedFacebookReels.sync(); return; }

  const REEL_PATH = /^\/reels?(\/|$)/i;
  const STALL_MS = 8000;
  const LOOP_GRACE_MS = 700;
  const DOUBLE_TAP_MS = 320;
  const DOUBLE_TAP_SLOP = 32;
  const LIKE_CONFIRM_MS = 2500;
  const COVER = 'data-quietfeed-reel-cover';
  const FIT_FRAME = 'data-quietfeed-reel-fit';
  const FIT_ITEM = 'data-quietfeed-reel-fit-item';
  const FIT_REEL = 'data-quietfeed-reel-fit-reel';
  const FIT_TOP = 'data-quietfeed-reel-fit-top';
  const PAGER = 'data-quietfeed-reel-pager';
  const SHEET_LOCK = 'data-quietfeed-reel-sheet-open';
  // A swipe has settled this long after its last scroll event (or at once on scrollend).
  const SETTLE_MS = 140;
  // Hysteresis: while scrolling, the playing reel keeps playing until it is mostly gone; a new reel takes over only
  // when it clearly fills the screen.
  const KEEP_RATIO = 0.2;
  const SWITCH_RATIO = 0.6;
  const controls = 'button,[role="button"],a[href],input,textarea,select,[contenteditable]:not([contenteditable="false"]),[role="textbox"],[role="slider"]';

  function post(message) {
    try { window.webkit.messageHandlers.stillfeed.postMessage(message); } catch (_) { /* no bridge */ }
  }

  let session = null;

  function onReelPage() { return REEL_PATH.test(location.pathname); }

  // The visible page height: the visual viewport where WebKit offers it (it follows rotation and window
  // resizing), else the layout viewport. Never a fixed device height.
  function viewportHeight() {
    const vv = window.visualViewport;
    const height = vv && vv.height > 0 ? vv.height : window.innerHeight;
    return Math.round(height);
  }
  function viewportWidth() {
    const vv = window.visualViewport;
    return vv && vv.width > 0 ? vv.width : window.innerWidth;
  }

  function videos() {
    return [...document.querySelectorAll('video')];
  }

  // How much of the video is on screen (0…1), from its layout box; nothing is read from the media itself.
  function visibleRatio(video) {
    if (video.closest('[hidden],[inert],[aria-hidden="true"]')) return 0;
    const rect = video.getBoundingClientRect();
    if (!rect || rect.height <= 0 || rect.width <= 0) return 0;
    const leftEdge = window.visualViewport?.offsetLeft || 0;
    const topEdge = window.visualViewport?.offsetTop || 0;
    const width = Math.min(rect.right, leftEdge + viewportWidth()) - Math.max(rect.left, leftEdge);
    if (width <= 0) return 0;
    const top = Math.max(rect.top, topEdge);
    const bottom = Math.min(rect.bottom, topEdge + viewportHeight());
    return (width / rect.width) * (Math.max(0, bottom - top) / rect.height);
  }

  // The reel's own item: the child of Facebook's vertical snap list that holds the video.
  function reelItem(video) {
    let node = video;
    for (let depth = 0; node && node.parentElement && node !== document.body && depth < 12; depth += 1) {
      const parent = node.parentElement;
      const snap = getComputedStyle(parent).scrollSnapType || '';
      if (/y/.test(snap)) return node;
      node = parent;
    }
    return null;
  }

  // Facebook can reuse a video node for another reel without reloading the page.
  function reelSnapshot(video) {
    return { video, source: video.currentSrc, path: location.pathname };
  }

  function sameReel(saved, video) {
    return !!saved && !!video && saved.video === video && video.isConnected &&
      saved.source === video.currentSrc && saved.path === location.pathname;
  }

  function start() {
    const s = {
      active: null,
      // Pauses QuietFeed made, so they are not mistaken for the person's own.
      ours: new WeakSet(),
      userPaused: new WeakSet(),
      wantsSound: null,
      settingSound: false,
      dialogOpen: false,
      saved: null,
      stalled: false,
      pausedAt: 0,
      fit: null,
      fitStyle: null,
      resumeOnShow: false,
      stallTimer: 0,
      loopTimer: 0,
      likeTimer: 0,
      pendingLike: null,
      cancelRetry: null,
      frame: 0,
      lastState: '',
      lastMuted: null,
      lastTap: null,
      touch: null,
      listeners: [],
      observer: null,
      lastScroll: 0,
      settleTimer: 0,
      pager: null,
      io: null,
      observed: new WeakSet()
    };
    session = s;

    function listen(target, type, handler, options) {
      target.addEventListener(type, handler, options);
      s.listeners.push(() => target.removeEventListener(type, handler, options));
    }

    function report(force) {
      if (session !== s || !onReelPage()) return;
      const v = s.active;
      let state = 'idle';
      if (!navigator.onLine) state = 'offline';
      else if (v && v.error) state = 'error';
      else if (v && s.stalled) state = 'stalled';
      else if (v && !v.paused && v.readyState < 3) state = 'buffering';
      else if (v && !v.paused) state = 'playing';
      else if (v) state = 'paused';
      const muted = v ? !!v.muted : null;
      if (!force && state === s.lastState && muted === s.lastMuted) return;
      s.lastState = state;
      s.lastMuted = muted;
      post({ type: 'facebookReels', active: true, state, muted: muted === true });
    }

    function pauseOurs(video) {
      if (video.paused) return;
      s.ours.add(video);
      try { video.pause(); } catch (_) { /* detached */ }
    }

    function play(video) {
      if (session !== s || !onReelPage() || inFullscreen()) return;
      if (!video || !video.paused || s.userPaused.has(video) || s.dialogOpen || document.hidden) return;
      const saved = reelSnapshot(video);
      let result;
      try { result = video.play(); } catch (_) { return; }
      // Playing with sound needs a gesture on some systems; fall back to muted rather than stopping.
      if (result && typeof result.catch === 'function') {
        result.catch(() => {
          // A rejected play promise can settle after a route change, recycling,
          // a swipe or a sheet opening. Never mute or restart that old reel.
          if (session !== s || !sameReel(saved, s.active) || !s.controlsAvailable() ||
              !video.paused || s.userPaused.has(video)) return;
          if (!video.muted) {
            s.settingSound = true;
            video.muted = true;
            s.settingSound = false;
            try { const retry = video.play(); if (retry && retry.catch) retry.catch(() => {}); } catch (_) { /* ignore */ }
          }
          report();
        });
      }
    }

    // A hint Facebook's player already understands; it never fetches anything Facebook didn't link.
    function preloadNext(video) {
      const list = videos();
      const next = list[list.indexOf(video) + 1];
      if (next && next.preload !== 'auto') next.preload = 'auto';
    }

    function setActive(video) {
      if (video === s.active) return;
      const previous = s.active;
      s.cancelRetry?.();
      resetTaps();
      s.active = video;
      s.stalled = false;
      clearTimeout(s.stallTimer);
      clearTimeout(s.loopTimer);
      if (previous) s.userPaused.delete(previous);
      for (const other of videos()) if (other !== video) pauseOurs(other);
      if (video) {
        if (s.wantsSound !== null && video.muted !== !s.wantsSound) {
          s.settingSound = true;
          video.muted = !s.wantsSound;
          s.settingSound = false;
        }
        play(video);
        preloadNext(video);
      }
      report(true);
    }

    // Facebook's reel viewer keeps room for Facebook's own top bar and bottom tab bar, which QuietFeed replaces,
    // so on its own it stops short of the screen (measured on the simulator: a 694 px viewer and 644 px reels on
    // an 874 px screen; no resize, viewport or orientation event and no reload changes that). One stylesheet
    // gives the viewer and every reel item, including ones Facebook adds later, the full screen height, matched by
    // the height Facebook gave them. Facebook's own values and elements are left as they are, nothing is written
    // per frame, and scroll snapping stays native.
    function viewerParts(video) {
      for (let node = video; node && node !== document.body; node = node.parentElement) {
        if (/y/.test(getComputedStyle(node).scrollSnapType || '')) {
          return node.parentElement && node.parentElement !== document.body ? { list: node, frame: node.parentElement } : null;
        }
      }
      return null;
    }

    function fitViewer() {
      const v = s.active;
      const parts = v && viewerParts(v);
      if (!parts) return;
      const activeItem = reelItem(v);
      if (!activeItem || activeItem.parentElement !== parts.list) return;
      const reelItems = [...new Set(videos().map(reelItem))]
        .filter(item => item && item.parentElement === parts.list);
      // Facebook's own sizes, from its inline styles (the computed ones may already be ours).
      const itemHeight = parseFloat(parts.list.style.height);
      const screenHeight = viewportHeight();
      if (!(itemHeight > 0) || !(screenHeight > 0) || itemHeight >= screenHeight - 1) {
        // Facebook's viewer already fills the screen: no resizing, but its title bar still goes.
        if (s.fit) clearFit();
        hideTitleBar(parts, screenHeight);
        ensureFitStyle();
        return;
      }
      if (s.fit && s.fit.frame !== parts.frame) clearFit();
      // Facebook re-renders these nodes, dropping marks, and adds reels as the list grows: re-mark when needed.
      const count = parts.list.getElementsByTagName('div').length;
      const kids = parts.frame.childElementCount;
      if (s.fit && s.fit.item === itemHeight && s.fit.screen === screenHeight && s.fit.count === count &&
          s.fit.kids === kids && s.fit.reels === reelItems.length && parts.frame.hasAttribute(FIT_FRAME) &&
          parts.list.hasAttribute(FIT_ITEM) && reelItems.every(item => item.hasAttribute(FIT_REEL))) return;
      parts.frame.setAttribute(FIT_FRAME, '');
      // The list's inline height is the old viewer height, but each direct snap item can be shorter. Mark the
      // actual items structurally instead of trying to discover them by matching that different height.
      for (const item of parts.list.querySelectorAll(`[${FIT_REEL}]`)) {
        if (!reelItems.includes(item)) item.removeAttribute(FIT_REEL);
      }
      for (const item of reelItems) item.setAttribute(FIT_REEL, '');
      for (const node of [parts.list, ...parts.list.getElementsByTagName('div')]) {
        const height = parseFloat(node.style.height);
        if (height === itemHeight) { if (!node.hasAttribute(FIT_ITEM)) node.setAttribute(FIT_ITEM, ''); }
        else if (node.hasAttribute(FIT_ITEM)) node.removeAttribute(FIT_ITEM);
        // Each reel's shade under Facebook's title bar: a short dark-to-clear gradient, top to bottom. With the bar
        // gone and the reel taller, it would cut a hard edge across the picture.
        if (height > 0 && height < 300 && !node.hasAttribute(FIT_TOP) && topShade(getComputedStyle(node).backgroundImage)) {
          node.setAttribute(FIT_TOP, '');
        }
      }
      hideTitleBar(parts, screenHeight);
      ensureFitStyle();
      const css = `[${FIT_FRAME}] { height: ${screenHeight}px !important; top: 0 !important; overflow: hidden !important; }\n` +
        `[${FIT_ITEM}] { height: ${screenHeight}px !important; }\n` +
        `[${FIT_REEL}] { height: ${screenHeight}px !important; min-height: ${screenHeight}px !important; ` +
          `flex: 0 0 ${screenHeight}px !important; scroll-snap-align: start !important; scroll-snap-stop: always !important; }\n` +
        `[${FIT_TOP}] { visibility: hidden !important; }`;
      if (s.fitStyle.textContent !== css) s.fitStyle.textContent = css;
      s.fit = { frame: parts.frame, item: itemHeight, screen: screenHeight, count, kids, reels: reelItems.length };
      // Resizing changes every snap offset. Keep the current reel aligned once after the layout change; the early
      // return above ensures ordinary scroll events never fight the person's swipe.
      const top = activeItem.offsetTop;
      if (Number.isFinite(top) && Math.abs(parts.list.scrollTop - top) > 1) parts.list.scrollTop = top;
    }

    // Facebook's Reels title bar (title, search, create, close) and its shade are overlays pinned to the top of the
    // viewer. QuietFeed's floating Back replaces them, so they are hidden whether or not the viewer was resized.
    function hideTitleBar(parts, screenHeight) {
      // Measured once per viewer shape, not on every scroll frame.
      const key = parts.frame.childElementCount + ':' + screenHeight;
      if (s.titleFrame === parts.frame && s.titleKey === key) return;
      s.titleFrame = parts.frame;
      s.titleKey = key;
      for (const child of parts.frame.children) {
        if (child === parts.list || child.contains(parts.list) || child.hasAttribute(FIT_TOP)) continue;
        const rect = child.getBoundingClientRect();
        if (rect.height > 0 && rect.top < 120 && rect.bottom < screenHeight * 0.4) child.setAttribute(FIT_TOP, '');
      }
    }

    function ensureFitStyle() {
      if (!s.fitStyle) {
        s.fitStyle = document.createElement('style');
        s.fitStyle.setAttribute('data-quietfeed-reel-fit-style', '');
        (document.head || document.documentElement).appendChild(s.fitStyle);
      }
      // Only the title-bar rule until a height fit adds its own rules.
      if (!s.fit && s.fitStyle.textContent !== `[${FIT_TOP}] { visibility: hidden !important; }`) {
        s.fitStyle.textContent = `[${FIT_TOP}] { visibility: hidden !important; }`;
      }
    }

    function topShade(image) {
      const match = /^linear-gradient\((rgba?\([^)]*\)),.*(rgba?\([^)]*\))\)$/.exec(image || '');
      if (!match) return false;
      const alpha = (color) => { const parts = color.slice(color.indexOf('(') + 1, -1).split(','); return parts.length > 3 ? parseFloat(parts[3]) : 1; };
      return alpha(match[1]) > alpha(match[2]) + 0.1;
    }

    function clearFit() {
      for (const node of document.querySelectorAll(`[${FIT_FRAME}],[${FIT_ITEM}],[${FIT_REEL}],[${FIT_TOP}]`)) {
        node.removeAttribute(FIT_FRAME);
        node.removeAttribute(FIT_ITEM);
        node.removeAttribute(FIT_REEL);
        node.removeAttribute(FIT_TOP);
      }
      s.fit = null;
      s.titleFrame = null;
      if (s.fitStyle) s.fitStyle.textContent = '';
    }

    // The snap item can be full height while the video still uses its old height.
    // Only expand an out-of-flow player so captions and actions keep their positions.
    let covered = null;
    const coverStyle = document.createElement('style');
    coverStyle.setAttribute('data-quietfeed-reel-pager-style', '');
    coverStyle.textContent = `
      video[${COVER}] { object-fit: cover !important; object-position: center !important; }
      video[${COVER}="expand"] { height: 100dvh !important; max-height: 100dvh !important; top: 0 !important; }
      [${PAGER}] { scroll-snap-type: y mandatory !important; overscroll-behavior-y: contain !important;
        scroll-behavior: auto !important; overflow-x: hidden !important; touch-action: pan-y !important; }
      [${PAGER}] > * { scroll-snap-align: start !important; scroll-snap-stop: always !important; box-sizing: border-box !important; }
      [${PAGER}] { scroll-padding-block: 0 !important; }
      [${PAGER}] > * { scroll-margin-block: 0 !important; }
      [${PAGER}] video[${COVER}] { border-radius: 0 !important; }
      [${PAGER}][${SHEET_LOCK}] { overflow-y: hidden !important; }
      [${PAGER}] :is(button, [role="button"]):is([aria-label^="like" i], [aria-label^="unlike" i], [aria-label^="remove like" i],
        [aria-label^="comment" i], [aria-label^="share" i], [aria-label^="send" i], [aria-label^="save" i],
        [aria-label^="more" i]) { filter: drop-shadow(0 1px 2px rgba(0, 0, 0, 0.55)); min-width: 44px; min-height: 44px; }
    `;
    (document.head || document.documentElement).appendChild(coverStyle);

    function coverPortrait(video) {
      const width = viewportWidth(), height = viewportHeight();
      const eligible = video && !s.dialogOpen && width > 0 && height > width &&
        video.videoWidth > 0 && video.videoHeight > video.videoWidth &&
        video.videoWidth / video.videoHeight <= 1.35 * width / height &&
        !video.closest(SHEETS) && reelItem(video);
      const rect = eligible && video.getBoundingClientRect();
      const next = rect && rect.width >= width * 0.9 && rect.height >= height * 0.7 ? video : null;
      if (covered && covered !== next) covered.removeAttribute(COVER);
      covered = next;
      if (!next) return;
      const mode = getComputedStyle(next).position === 'absolute' ? 'expand' : 'fit';
      if (next.getAttribute(COVER) !== mode) next.setAttribute(COVER, mode);
    }

    let nativePlayer;
    function inFullscreen() {
      return !!(document.fullscreenElement || document.webkitFullscreenElement || nativePlayer?.isConnected);
    }

    // Facebook's own vertical snap list, the nearest ancestor that snaps on y.
    function snapList(video) {
      for (let node = video && video.parentElement; node && node !== document.body; node = node.parentElement) {
        if (node.hasAttribute(PAGER) || /y/.test(getComputedStyle(node).scrollSnapType || '')) return node;
      }
      return null;
    }

    // Marks the list as a pager: mandatory, always-stopping snaps, no overscroll chaining or horizontal drift.
    // While a provider sheet is open the list stops scrolling, so the reel behind it can't change.
    function markPager(video) {
      const list = snapList(video);
      if (s.pager && s.pager !== list) { s.pager.removeAttribute(PAGER); s.pager.removeAttribute(SHEET_LOCK); }
      s.pager = list;
      if (!list) return;
      if (!list.hasAttribute(PAGER)) list.setAttribute(PAGER, '');
      if (s.dialogOpen !== list.hasAttribute(SHEET_LOCK)) {
        if (s.dialogOpen) list.setAttribute(SHEET_LOCK, ''); else list.removeAttribute(SHEET_LOCK);
      }
    }

    // Visibility changes arrive from IntersectionObserver where WebKit has it; scroll events remain the fallback.
    function observeVideos(list) {
      if (!s.io) return;
      for (const video of list) if (!s.observed.has(video)) { s.observed.add(video); s.io.observe(video); }
    }

    function choose() {
      s.frame = 0;
      if (!onReelPage() || inFullscreen()) return;
      syncDialog();
      const list = videos();
      observeVideos(list);
      const active = s.active && s.active.isConnected ? s.active : null;
      const settling = Date.now() - s.lastScroll < SETTLE_MS;
      // Hold the current reel behind an open sheet, and during a swipe until it has mostly left the screen.
      const holding = active && (s.dialogOpen || (settling && visibleRatio(active) >= KEEP_RATIO));
      let best = null;
      if (!holding) {
        let bestRatio = settling ? SWITCH_RATIO : 0.5;
        for (const video of list) {
          const ratio = visibleRatio(video);
          if (ratio > bestRatio) { best = video; bestRatio = ratio; }
        }
        if (best) setActive(best);
      }
      markPager(s.active);
      fitViewer();
      coverPortrait(holding ? active : best);
    }

    function schedule() {
      if (s.frame || document.hidden) return;
      s.frame = requestAnimationFrame(choose);
    }

    function scrolled() {
      s.lastScroll = Date.now();
      schedule();
      // Decide once more after the swipe settles, for engines without scrollend.
      clearTimeout(s.settleTimer);
      s.settleTimer = setTimeout(schedule, SETTLE_MS + 20);
    }

    const SHEETS = '[role="dialog"],[aria-modal="true"]';
    // Comment, share and More sheets are dialogs. While one is open the reel is left as Facebook sets it; when it
    // closes, a position Facebook reset is restored and a reel that was playing resumes.
    // Facebook may close a sheet without removing it: hidden, faded out and untappable, moved offscreen or made
    // invisible. Mini mode hides the page with visibility too, so visibility only counts outside it.
    function dialogVisible() {
      const mini = document.documentElement.classList.contains('quietfeed-mini-player');
      return [...document.querySelectorAll(SHEETS)].some(node => {
        if (!node.getClientRects().length ||
            node.closest('[data-quietfeed-app-prompt],[hidden],[inert],[aria-hidden="true"]')) return false;
        if (!mini && getComputedStyle(node).visibility === 'hidden') return false;
        for (let n = node; n; n = n.parentElement) {
          const style = getComputedStyle(n);
          if (style.display === 'none' || (style.opacity === '0' && style.pointerEvents === 'none')) return false;
        }
        const r = node.getBoundingClientRect();
        return !((r.width > 0 && (r.right <= 0 || r.left >= innerWidth)) ||
                 (r.height > 0 && (r.bottom <= 0 || r.top >= innerHeight)));
      });
    }

    function syncDialog() {
      const open = dialogVisible();
      if (open === s.dialogOpen) return;
      resetTaps();
      s.dialogOpen = open;
      const v = s.active;
      if (open) {
        // Facebook may pause the reel a moment before its sheet appears; that still counts as playing.
        const justPaused = v && v.paused && Date.now() - s.pausedAt < 1000 && !s.userPaused.has(v);
        s.saved = v ? { ...reelSnapshot(v), time: v.currentTime || 0, playing: !v.paused || justPaused } : null;
        return;
      }
      const saved = s.saved;
      s.saved = null;
      if (!sameReel(saved, v) || visibleRatio(v) <= 0.5) return;
      if (saved.time > 1 && (v.currentTime || 0) + 1.5 < saved.time) {
        try { v.currentTime = saved.time; } catch (_) { /* not seekable yet */ }
      }
      if (saved.playing) play(v);
    }

    function isVideo(target) { return target && target.tagName === 'VIDEO'; }

    listen(document, 'play', event => {
      const video = event.target;
      if (!onReelPage() || !isVideo(video) || inFullscreen()) return;
      s.userPaused.delete(video);
      // One reel at a time: a video that starts while another reel fills the screen is the stray one.
      if (s.active && video !== s.active && visibleRatio(video) < 0.5) { pauseOurs(video); return; }
      for (const other of videos()) if (other !== video) pauseOurs(other);
      if (video !== s.active && visibleRatio(video) >= 0.5) setActive(video);
      report();
    }, true);

    listen(document, 'pause', event => {
      const video = event.target;
      if (!isVideo(video)) return;
      if (s.ours.has(video)) { s.ours.delete(video); report(); return; }
      if (video === s.active) s.pausedAt = Date.now();
      // Facebook pauses on its own tap-to-pause and when it opens a sheet; only the first is the person's. The
      // sheet can appear a frame after the pause, so decide on the next frame.
      const saved = reelSnapshot(video);
      requestAnimationFrame(() => {
        if (session === s && onReelPage() && sameReel(saved, s.active) && video.paused && !video.ended && !document.hidden &&
            !s.dialogOpen && !dialogVisible()) s.userPaused.add(video);
      });
      report();
    }, true);

    listen(document, 'volumechange', event => {
      const video = event.target;
      if (!isVideo(video) || video !== s.active || s.settingSound) return;
      s.wantsSound = !video.muted;
      report();
    }, true);

    listen(document, 'ended', event => {
      const video = event.target;
      if (inFullscreen() || video !== s.active) return;
      clearTimeout(s.loopTimer);
      // Facebook usually loops or moves on itself; replay only a reel that is still on screen and still ended.
      s.loopTimer = setTimeout(() => {
        if (inFullscreen() || session !== s || video !== s.active || !video.ended || visibleRatio(video) < 0.5) return;
        try { video.currentTime = 0; } catch (_) { /* ignore */ }
        play(video);
      }, LOOP_GRACE_MS);
    }, true);

    for (const type of ['waiting', 'stalled']) {
      listen(document, type, event => {
        if (event.target !== s.active) return;
        clearTimeout(s.stallTimer);
        s.stallTimer = setTimeout(() => {
          if (session !== s || event.target !== s.active || s.active.readyState >= 3) return;
          s.stalled = true;
          report();
        }, STALL_MS);
        report();
      }, true);
    }
    for (const type of ['playing', 'canplay', 'timeupdate']) {
      listen(document, type, event => {
        if (event.target !== s.active || !s.stalled && type === 'timeupdate') return;
        clearTimeout(s.stallTimer);
        s.stalled = false;
        report();
      }, true);
    }
    listen(document, 'error', event => { if (event.target === s.active) report(); }, true);

    function fullscreenChanged() {
      resetTaps();
      if (inFullscreen()) {
        clearTimeout(s.loopTimer);
        coverPortrait(null);
      } else schedule();
    }
    listen(document, 'webkitbeginfullscreen', event => {
      if (!isVideo(event.target)) return;
      nativePlayer = event.target;
      fullscreenChanged();
    }, true);
    listen(document, 'webkitendfullscreen', event => {
      if (event.target !== nativePlayer) return;
      nativePlayer = undefined;
      fullscreenChanged();
    }, true);
    listen(document, 'fullscreenchange', fullscreenChanged);
    listen(document, 'webkitfullscreenchange', fullscreenChanged);
    listen(document, 'scroll', scrolled, { capture: true, passive: true });
    listen(document, 'scrollend', () => { s.lastScroll = 0; schedule(); }, { capture: true, passive: true });
    if (window.visualViewport) {
      listen(window.visualViewport, 'resize', schedule, { passive: true });
      listen(window.visualViewport, 'scroll', schedule, { passive: true });
    }
    if (typeof IntersectionObserver === 'function') {
      s.io = new IntersectionObserver(schedule, { threshold: [0, KEEP_RATIO, 0.5, SWITCH_RATIO, 1] });
    }
    listen(document, 'loadedmetadata', schedule, true);
    listen(document, 'emptied', schedule, true);
    listen(window, 'resize', schedule, { passive: true });
    listen(window, 'orientationchange', schedule, { passive: true });
    listen(window, 'online', () => report());
    listen(window, 'offline', () => report());

    listen(document, 'visibilitychange', () => {
      const v = s.active;
      if (document.hidden) {
        s.resumeOnShow = !!(v && !v.paused);
        if (s.frame) { cancelAnimationFrame(s.frame); s.frame = 0; }
        clearTimeout(s.settleTimer);
        return;
      }
      if (s.resumeOnShow && v && v.isConnected && onReelPage() &&
          visibleRatio(v) > 0.5 && !s.dialogOpen && !dialogVisible() && !inFullscreen()) play(v);
      s.resumeOnShow = false;
      schedule();
    });

    // Double tap: Facebook's own Like for the visible reel, only when it isn't liked yet, never a toggle.
    function resetTaps() { s.touch = s.lastTap = null; }
    function moved(touch) {
      return !s.touch || !touch || touch.identifier !== s.touch.id ||
        Math.abs(touch.clientX - s.touch.x) > DOUBLE_TAP_SLOP ||
        Math.abs(touch.clientY - s.touch.y) > DOUBLE_TAP_SLOP;
    }
    const passiveCapture = { capture: true, passive: true };
    listen(document, 'touchcancel', resetTaps, passiveCapture);
    listen(document, 'touchstart', event => {
      if (inFullscreen() || !s.active || event.touches.length !== 1 || s.dialogOpen || dialogVisible()) return resetTaps();
      const touch = event.touches[0];
      s.touch = { ...reelSnapshot(s.active), id: touch.identifier, x: touch.clientX, y: touch.clientY, at: Date.now() };
    }, passiveCapture);
    listen(document, 'touchmove', event => {
      if (s.touch && moved(event.touches[0])) resetTaps();
    }, passiveCapture);
    listen(document, 'touchend', event => {
      const touch = event.changedTouches && event.changedTouches[0];
      const v = s.active;
      if (moved(touch) || event.touches.length || !sameReel(s.touch, v) ||
          Date.now() - s.touch.at > DOUBLE_TAP_MS || visibleRatio(v) <= 0.5 ||
          s.dialogOpen || dialogVisible()) return resetTaps();
      s.touch = null;
      const target = event.target;
      if (target && target.closest && target.closest(controls)) { s.lastTap = null; return; }
      const item = reelItem(v);
      if (!item || !item.contains(target)) { s.lastTap = null; return; }
      // A tap on the reel itself shows QuietFeed's Reels header for a moment (it stays hidden otherwise).
      post({ type: 'facebookReels', active: true, event: 'tapped' });
      const now = Date.now();
      const last = s.lastTap;
      s.lastTap = { ...reelSnapshot(v), at: now, x: touch.clientX, y: touch.clientY };
      if (!sameReel(last, v) || now - last.at > DOUBLE_TAP_MS ||
          Math.abs(touch.clientX - last.x) > DOUBLE_TAP_SLOP || Math.abs(touch.clientY - last.y) > DOUBLE_TAP_SLOP) return;
      s.lastTap = null;
      likeVisibleReel(item);
    }, passiveCapture);

    function canPress(node) {
      if (!node.getClientRects().length || visibleRatio(node) <= 0 ||
          node.closest('[aria-disabled="true"],[disabled]')) return false;
      const style = getComputedStyle(node);
      return style.visibility === 'visible' && style.pointerEvents !== 'none' && style.opacity !== '0';
    }

    function likeButton(item) {
      const matches = [...item.querySelectorAll('button[aria-label],[role="button"][aria-label]')]
        .filter(node => /^(like|unlike|remove like)$/i.test(node.getAttribute('aria-label').trim()) &&
          canPress(node));
      return matches.length === 1 ? matches[0] : null;
    }

    function isLiked(button) {
      return button.getAttribute('aria-pressed') === 'true' ||
        /^(unlike|remove like)$/i.test(button.getAttribute('aria-label').trim());
    }

    function likeVisibleReel(item) {
      if (sameReel(s.pendingLike, s.active)) return;
      const button = likeButton(item);
      if (!button || isLiked(button)) return;
      const saved = reelSnapshot(s.active);
      const stillVisible = () => session === s && sameReel(saved, s.active) &&
        visibleRatio(s.active) > 0.5 && reelItem(s.active) === item && !s.dialogOpen && !dialogVisible();
      const init = { bubbles: true, cancelable: true, view: window };
      for (const type of ['pointerdown', 'mousedown', 'pointerup', 'mouseup']) {
        const Event = type.startsWith('pointer') && window.PointerEvent ? PointerEvent : MouseEvent;
        button.dispatchEvent(new Event(type, init));
        // A provider handler can change the control or the reel before the click.
        if (!stillVisible() || likeButton(item) !== button || isLiked(button)) return;
      }
      clearTimeout(s.likeTimer);
      s.pendingLike = saved;
      button.click();
      // Accept a replacement button, but only in the same visible reel.
      const started = Date.now();
      const check = () => {
        if (session !== s || s.pendingLike !== saved) return;
        if (stillVisible()) {
          const current = likeButton(item);
          if (current && isLiked(current)) {
            post({ type: 'facebookReels', active: true, event: 'liked' });
          } else if (Date.now() - started < LIKE_CONFIRM_MS) {
            s.likeTimer = setTimeout(check, 250);
            return;
          }
        }
        s.pendingLike = null;
      };
      s.likeTimer = setTimeout(check, 250);
    }

    // New reels arrive as Facebook loads more; sheets open and close. One batched pass per frame.
    // Class, style and hiding changes matter only on, around or inside a sheet; skip the rest of the page's churn.
    const sheetChange = record => ['role', 'aria-modal', 'hidden'].includes(record.attributeName) ||
      (record.target.nodeType === 1 && (record.target.closest(SHEETS) || record.target.querySelector(SHEETS)));
    s.observer = new MutationObserver(records => {
      if (document.hidden) return;
      if (records.some(record => record.type === 'childList' ? record.addedNodes.length || record.removedNodes.length :
        sheetChange(record))) schedule();
    });
    s.observer.observe(document.body || document.documentElement, {
      childList: true, subtree: true, attributes: true,
      attributeFilter: ['role', 'aria-modal', 'hidden', 'aria-hidden', 'inert', 'class', 'style']
    });

    s.retry = () => {
      const v = s.active;
      if (!v || !v.isConnected) { schedule(); return; }
      const time = v.currentTime || 0;
      const saved = reelSnapshot(v);
      s.cancelRetry?.();
      s.userPaused.delete(v);
      s.stalled = false;
      if (time > 0) {
        const restore = () => {
          s.cancelRetry?.();
          if (session !== s || !sameReel(saved, s.active) || !s.controlsAvailable()) return;
          try { v.currentTime = time; } catch (_) { /* not seekable */ }
        };
        s.cancelRetry = () => {
          v.removeEventListener('loadedmetadata', restore);
          s.cancelRetry = null;
        };
        v.addEventListener('loadedmetadata', restore, { once: true });
      }
      try { v.load(); } catch (_) { s.cancelRetry?.(); }
      play(v);
      report(true);
    };

    // QuietFeed's glass playback controls act on the visible reel only, through the standard media element.
    // The next animation frame may not yet have selected the new reel or seen a comments sheet.
    s.controlsAvailable = () => onReelPage() && !inFullscreen() && !document.hidden && !!s.active?.isConnected &&
      visibleRatio(s.active) > 0.5 && !s.dialogOpen && !dialogVisible();
    s.toggle = () => {
      const v = s.active;
      if (!v || !v.isConnected) return;
      if (v.paused) { s.userPaused.delete(v); play(v); }
      else { try { v.pause(); } catch (_) { /* detached */ } }
    };
    s.seek = (delta, absolute) => {
      const v = s.active;
      if (!v || !v.isConnected || !Number.isFinite(v.duration) || v.duration <= 0) return;
      const target = absolute === true ? delta : (v.currentTime || 0) + delta;
      try { v.currentTime = Math.min(Math.max(target, 0), Math.max(v.duration - 0.1, 0)); } catch (_) { /* ignore */ }
    };
    s.toggleMute = () => {
      const v = s.active;
      if (!v || !v.isConnected) return;
      v.muted = !v.muted;
    };
    // Position, length and state for the controls while they are on screen; nothing about the reel itself.
    s.snapshot = () => {
      const v = s.active;
      if (!v || !v.isConnected) return null;
      const duration = Number.isFinite(v.duration) && v.duration > 0 ? v.duration : 0;
      return { time: Math.max(v.currentTime || 0, 0), duration, paused: !!v.paused, muted: !!v.muted };
    };

    s.stop = () => {
      s.cancelRetry?.();
      for (const remove of s.listeners) remove();
      s.listeners = [];
      if (s.observer) s.observer.disconnect();
      if (s.io) s.io.disconnect();
      s.io = null;
      clearTimeout(s.stallTimer);
      clearTimeout(s.loopTimer);
      clearTimeout(s.likeTimer);
      clearTimeout(s.settleTimer);
      // Leaving Reels: the reel's audio must not follow the person to the next screen.
      if (s.active && s.active.isConnected && !s.active.paused) pauseOurs(s.active);
      if (s.pager) { s.pager.removeAttribute(PAGER); s.pager.removeAttribute(SHEET_LOCK); }
      s.pager = null;
      coverPortrait(null);
      coverStyle.remove();
      clearFit();
      if (s.fitStyle) s.fitStyle.remove();
      if (s.frame) cancelAnimationFrame(s.frame);
      post({ type: 'facebookReels', active: false });
    };

    report(true);
    schedule();
  }

  function sync() {
    if (onReelPage()) {
      if (!session) start();
    } else if (session) {
      const s = session;
      session = null;
      s.stop();
    }
  }

  // Facebook changes pages without reloading; follow its history changes.
  for (const name of ['pushState', 'replaceState']) {
    const original = history[name];
    if (typeof original !== 'function') continue;
    history[name] = function () {
      const result = original.apply(this, arguments);
      setTimeout(sync, 0);
      return result;
    };
  }
  window.addEventListener('popstate', () => setTimeout(sync, 0));
  window.addEventListener('pagehide', () => { if (session) { const s = session; session = null; s.stop(); } });
  // A page restored from the back-forward cache starts again.
  window.addEventListener('pageshow', () => setTimeout(sync, 0));

  window.__quietfeedFacebookReels = {
    sync,
    command(name, value) {
      if (!session?.controlsAvailable()) return false;
      if (name === 'retry') { session.retry(); return true; }
      if (name === 'toggle') { session.toggle(); return true; }
      if (name === 'mute') { session.toggleMute(); return true; }
      if (name === 'skip' && Number.isFinite(value) && Math.abs(value) <= 60) { session.seek(value); return true; }
      if (name === 'seekTo' && Number.isFinite(value) && value >= 0) { session.seek(value, true); return true; }
      return false;
    },
    snapshot() { return session?.controlsAvailable() ? session.snapshot() : null; }
  };
  sync();
})();
