(function () {
  var activeElement = null;
  // What the page asked for. On iPhone a video request presents its player, but the page must
  // read back its own element or its toggle never sees fullscreen and can't exit (seen on device).
  var requestedElement = null;
  var savedStyle = null;

  function ensureStyle() {
    if (document.getElementById('quietfeed-fullscreen-style')) return;
    var fullscreenStyle = document.createElement('style');
    fullscreenStyle.id = 'quietfeed-fullscreen-style';
    fullscreenStyle.textContent = `
      html.quietfeed-fullscreen, html.quietfeed-fullscreen body {
        background: #000 !important;
        overflow: hidden !important;
      }
      .quietfeed-in-window-fullscreen,
      .quietfeed-in-window-fullscreen video {
        background: #000 !important;
      }
      .quietfeed-in-window-fullscreen video {
        object-fit: contain !important;
      }
      .quietfeed-in-window-fill {
        width: 100% !important; height: 100% !important; padding: 0 !important;
        max-width: none !important; max-height: none !important;
      }
      .quietfeed-in-window-column {
        display: flex !important; flex-direction: column !important;
        /* Absolute controls anchor to the padding box. Transparent borders inset that
           box and the flex children together, leaving the fixed picture viewport-sized. */
        box-sizing: border-box !important;
        padding-block: 0 !important;
        border-top: 0 solid transparent !important;
        border-inline: clamp(24px, 5.2vw, 56px) solid transparent !important;
        border-bottom: 48px solid transparent !important;
        border-bottom-width: calc(36px + max(env(safe-area-inset-bottom, 0px), 12px)) !important;
      }
      @media (orientation: portrait) {
        .quietfeed-in-window-column {
          border-inline-width: 0 !important;
          border-top-width: max(env(safe-area-inset-top, 0px), 50px) !important;
          border-bottom-width: calc(40px + max(env(safe-area-inset-bottom, 0px), 24px)) !important;
        }
      }
      html.quietfeed-fullscreen .quietfeed-in-window-column :is(
        .ytp-play-progress, .ytp-scrubber-button, .ytp-swatch-background-color,
        .ytProgressBarLineProgressBarPlayed, .ytProgressBarPlayheadProgressBarPlayheadDot
      ) {
        background: #ff0033 !important;
      }
      /* iPhone YouTube: its fullscreen action row (like, dislike, share, save, More videos) sat over
         the video and the seek bar's drag area (seen on device: 380+48 over 396+44). Hidden in this
         fullscreen only, like Apple's player; it returns on exit. The seek bar stays on top. */
      .quietfeed-in-window-column .fullscreen-action-menu {
        display: none !important;
      }
      /* Mobile YouTube mounts the horizontal recommendation drawer separately
         from the action menu. Never discard a wrapper holding the actual player. */
      .quietfeed-in-window-column :is(.fullscreen-controls, .fullscreen-watch-next,
        ytm-fullscreen-watch-next-renderer, .ytp-videowall-still, .ytp-pause-overlay)
        :is(ytm-compact-video-renderer, ytm-video-with-context-renderer, ytm-media-item, a[href^="/watch?"]),
      .quietfeed-in-window-column :is(.fullscreen-controls, .fullscreen-watch-next,
        ytm-fullscreen-watch-next-renderer, .ytp-videowall-still, .ytp-pause-overlay):not(:has(
          video, .ytPlayerProgressBarHost, .ytm-progress-bar, [role="slider"], .player-controls-top,
          .player-control-play-pause-icon, .fullscreen-icon, .ytp-progress-bar, input[type="range"])) {
        display: none !important;
      }
      .quietfeed-in-window-column .qf-transport-row {
        translate: 0 var(--qf-transport-y, 0px) !important;
      }
      .quietfeed-in-window-column .ytPlayerProgressBarHost {
        z-index: 2147483646 !important;
      }
      .quietfeed-in-window-column > .quietfeed-in-window-fill {
        flex: 1 1 auto !important; min-height: 0 !important; height: auto !important;
      }
      /* The picture uses the whole screen; only the controls keep clear of the home indicator.
         The column's padding left a 24 pt black strip below a shrunken picture (seen in Simulator:
         672x378 on an 874x402 screen). The controls come later in the player, so they stay on top. */
      .quietfeed-in-window-column video {
        position: fixed !important;
        left: var(--qf-picture-x, 0px) !important; top: var(--qf-picture-y, 0px) !important;
        width: 100vw !important; height: 100vh !important;
        max-width: none !important; max-height: none !important; transform: none !important;
      }
      @supports (height: 100dvh) {
        .quietfeed-in-window-column, .quietfeed-in-window-column video {
          height: 100dvh !important; width: 100dvw !important;
        }
      }
      /* Both orientations show the whole picture in its own shape (16:9 for most videos), with
         black bars on a wider screen. Fill is the person's choice in the Playback panel. */
      .quietfeed-in-window-column video { object-fit: contain !important; }
      /* YouTube's player box (874x378 in that screen) clipped the picture's bottom 24 pt. */
      .quietfeed-in-window-column, .quietfeed-in-window-column .quietfeed-in-window-fill {
        overflow: visible !important; contain: none !important;
      }
      /* The app's pinch choice outranks the orientation default until the presentation ends. */
      html.quietfeed-fit .quietfeed-in-window-column video { object-fit: contain !important; }
      html.quietfeed-fill .quietfeed-in-window-column video { object-fit: cover !important; }
    `;
    (document.head || document.documentElement).appendChild(fullscreenStyle);
  }

  function notify() {
    document.dispatchEvent(new Event('fullscreenchange'));
    document.dispatchEvent(new Event('webkitfullscreenchange'));
    try {
      window.webkit.messageHandlers.stillfeed.postMessage({ type: 'videoFullscreen', active: !!activeElement });
    } catch (error) { /* The native bridge may not be ready during teardown. */ }
  }

  // The provider's player with its controls: the nearest ancestor holding a seek control.
  // On iPhone YouTube that is #player-container-id; #movie_player alone leaves the controls
  // outside (seen on device). Falls back to the known player wrappers, then the parent.
  var seekControl = '[role="slider"],.ytp-progress-bar,.ytPlayerProgressBarHost,.ytProgressBarLineProgressBar,.ytm-progress-bar,input[type="range"]';
  function playerFor(video) {
    for (var n = video.parentElement; n && n !== document.body && n !== document.documentElement; n = n.parentElement) {
      if (n.querySelector(seekControl)) return n;
    }
    return (video.closest && video.closest('#player-container-id,ytm-player,.html5-video-player')) ||
      video.parentElement || video;
  }
  var filled = [];
  let transportRow = null;
  function clearTransport() {
    transportRow?.classList.remove('qf-transport-row');
    transportRow = null;
  }
  // Some WebKit player wrappers establish a containing block even for fixed
  // descendants. Measure the rendered box, never the aspect-fitted content.
  function alignPlayer() {
    if (!activeElement || !filled.length) return;
    const width = window.innerWidth, height = window.innerHeight;
    const style = activeElement.style;
    function correct(name, delta) {
      if (!Number.isFinite(delta) || Math.abs(delta) < 0.75) return;
      const next = (parseFloat(style.getPropertyValue(name)) || 0) + delta;
      if (Math.abs(next) <= 120) style.setProperty(name, next + 'px');
    }
    const v = activeElement.querySelector('video');
    if (v && !zoomedVideo) {
      const r = v.getBoundingClientRect();
      if (Math.abs(r.width - width) < 2 && Math.abs(r.height - height) < 2) {
        correct('--qf-picture-x', -r.left);
        correct('--qf-picture-y', -r.top);
      }
    }
    const play = activeElement.querySelector('.player-control-play-pause-icon');
    const button = play?.closest('button,[role="button"]') || play;
    const row = play?.closest('.player-controls-middle,.player-controls-center') || button?.parentElement;
    if (row !== transportRow) {
      clearTransport();
      style.removeProperty('--qf-transport-y');
    }
    if (!row || row === activeElement || row.querySelector('video,' + seekControl + ',.player-controls-top,.fullscreen-icon')) return;
    const box = button.getBoundingClientRect();
    if (!box.height || Math.abs(box.left + box.width / 2 - width / 2) > 48 ||
        row.getBoundingClientRect().height > height * 0.45) return;
    if (!transportRow) {
      transportRow = row;
      row.classList.add('qf-transport-row');
    }
    correct('--qf-transport-y', height / 2 - box.top - box.height / 2);
  }

  function enter(element) {
    // iPhone: a request for the bare video would leave the provider sizing it in pixels
    // (seen on device: 638x359 on a 956x440 screen), so present its player instead.
    var requested = element;
    if (element && window.__qfInWindowVideo === true && element.tagName === 'VIDEO') element = playerFor(element);
    if (!element || activeElement === element) return Promise.resolve();
    if (activeElement) exit();
    requestedElement = requested;
    ensureStyle();
    activeElement = element;
    savedStyle = element.getAttribute('style');
    document.documentElement.classList.add('quietfeed-fullscreen');
    element.classList.add('quietfeed-in-window-fullscreen');
    Object.assign(element.style, {
      position: 'fixed', inset: '0', width: '100vw', height: '100vh',
      maxWidth: 'none', maxHeight: 'none', margin: '0', zIndex: '2147483647',
      background: '#000', boxShadow: '0 0 0 100vmax #000'
    });
    // The fullscreen class owns the page background and overflow. Leave inline styles intact.
    // Wrappers between the presented player and its video keep their inline size classes,
    // so stretch them for the presentation only, then let the provider re-measure.
    // iPhone only, so the Mac presentation is unchanged. YouTube's #player keeps its size with
    // aspect-ratio padding (seen on device: 978pt tall in a 440pt screen), so the stretched
    // wrappers drop padding, and a column lets the player take what the control bar leaves.
    var video = window.__qfInWindowVideo === true && element.tagName !== 'VIDEO' ? element.querySelector('video') : null;
    for (var n = video && video.parentElement; n && n !== element; n = n.parentElement) {
      n.classList.add('quietfeed-in-window-fill');
      filled.push(n);
    }
    if (filled.length) element.classList.add('quietfeed-in-window-column');
    notify();
    if (filled.length) { window.dispatchEvent(new Event('resize')); alignPlayer(); }
    return Promise.resolve();
  }

  // Continuous zoom: the app's pinch transforms only the presented video element. Its own inline
  // transform, if any, is restored when the zoom resets, the picture changes or full screen ends.
  // YouTube rewrites the video's style attribute during playback (seen in Simulator: the zoom
  // vanished mid-play), so a watcher puts the transform back whenever the page drops it.
  // The zoomed picture stays inside its own 1× box (the frame the app sends, 16:9 for most videos):
  // the whole picture is fitted, then a clip in the element's own coordinates keeps only the part
  // that lands inside the frame, so the visible shape never changes and the bars stay black.
  var zoomProperties = ['transform', 'transform-origin', 'clip-path', 'object-fit'];
  var zoomedVideo = null, zoomSaved = null, zoomValues = null, zoomScale = 1, zoomWatcher = null;
  function applyZoomStyle() {
    if (!zoomedVideo || !zoomValues) return;
    var style = zoomedVideo.style;
    zoomProperties.forEach(function (name) {
      if (style.getPropertyValue(name) === zoomValues[name] && style.getPropertyPriority(name) === 'important') return;
      style.setProperty(name, zoomValues[name], 'important');
    });
  }
  function zoomStyleValues(scale, x, y, frame, width, height) {
    // A screen point p shows element point (p - offset) / scale (origin 0 0).
    var left = (frame.x - x) / scale, top = (frame.y - y) / scale;
    var right = width - (left + frame.width / scale), bottom = height - (top + frame.height / scale);
    var px = function (n) { return Math.round(n * 100) / 100 + 'px'; };
    return {
      'transform': 'translate(' + x + 'px, ' + y + 'px) scale(' + scale + ')',
      'transform-origin': '0 0',
      'clip-path': 'inset(' + [top, right, bottom, left].map(px).join(' ') + ')',
      'object-fit': 'contain'
    };
  }
  function clearZoom() {
    if (!zoomedVideo) return;
    var v = zoomedVideo, saved = zoomSaved;
    if (zoomWatcher) zoomWatcher.disconnect();
    zoomWatcher = null;
    zoomedVideo = null;
    zoomSaved = null;
    zoomValues = null;
    zoomScale = 1;
    zoomProperties.forEach(function (name) { v.style.setProperty(name, saved[name].value, saved[name].priority); });
  }

  function exit() {
    if (!activeElement) return Promise.resolve();
    clearZoom();
    clearTransport();
    activeElement.classList.remove('quietfeed-in-window-fullscreen', 'quietfeed-in-window-column');
    if (savedStyle === null) activeElement.removeAttribute('style');
    else activeElement.setAttribute('style', savedStyle);
    activeElement = null;
    requestedElement = null;
    savedStyle = null;
    document.documentElement.classList.remove('quietfeed-fullscreen', 'quietfeed-fit', 'quietfeed-fill');
    var stretched = filled.length > 0;
    filled.forEach(function (n) { n.classList.remove('quietfeed-in-window-fill'); });
    filled = [];
    notify();
    if (stretched) window.dispatchEvent(new Event('resize'));
    return Promise.resolve();
  }

  try {
    Object.defineProperty(Document.prototype, 'fullscreenEnabled', { configurable: true, get: function () { return true; } });
    Object.defineProperty(Document.prototype, 'webkitFullscreenEnabled', { configurable: true, get: function () { return true; } });
    Object.defineProperty(Document.prototype, 'fullscreenElement', { configurable: true, get: function () { return requestedElement; } });
    Object.defineProperty(Document.prototype, 'webkitFullscreenElement', { configurable: true, get: function () { return requestedElement; } });
    Object.defineProperty(Element.prototype, 'requestFullscreen', { configurable: true, value: function () { return enter(this); } });
    Object.defineProperty(Element.prototype, 'webkitRequestFullscreen', { configurable: true, value: function () { return enter(this); } });
    Object.defineProperty(Document.prototype, 'exitFullscreen', { configurable: true, value: exit });
    Object.defineProperty(Document.prototype, 'webkitExitFullscreen', { configurable: true, value: exit });
    // Older WebKit names some players still call to leave fullscreen.
    Object.defineProperty(Document.prototype, 'webkitCancelFullScreen', { configurable: true, value: exit });
    Object.defineProperty(Document.prototype, 'webkitIsFullScreen', { configurable: true, get: function () { return !!activeElement; } });
    Object.defineProperty(Document.prototype, 'webkitCurrentFullScreenElement', { configurable: true, get: function () { return requestedElement; } });
  } catch (error) { /* Keep WebKit's implementation if a property cannot be replaced. */ }

  // iPhone only (the app sets the flag before this script): a page that skips the Fullscreen API
  // and asks the video element directly would otherwise open AVKit's player, whose swipe-to-dismiss
  // moves the whole player while the user scrubs. Keep that video in the page instead, sized by
  // its own player container so the provider's controls stay usable.
  if (window.__qfInWindowVideo === true) {
    var enterVideo = function () { return enter(this); };
    var exitVideo = function () {
      return activeElement && activeElement.contains(this) ? exit() : Promise.resolve();
    };
    try {
      ['webkitEnterFullscreen', 'webkitEnterFullScreen'].forEach(function (name) {
        Object.defineProperty(HTMLVideoElement.prototype, name, { configurable: true, value: enterVideo });
      });
      ['webkitExitFullscreen', 'webkitExitFullScreen'].forEach(function (name) {
        Object.defineProperty(HTMLVideoElement.prototype, name, { configurable: true, value: exitVideo });
      });
      Object.defineProperty(HTMLVideoElement.prototype, 'webkitDisplayingFullscreen', {
        configurable: true, get: function () { return !!activeElement && activeElement.contains(this); }
      });
    } catch (error) { /* Keep WebKit's video presentation if a property cannot be replaced. */ }

    // YouTube's fullscreen button receives the tap but never leaves this presentation, since it
    // expects AVKit's player to (seen on device). While presented, that button exits here instead,
    // and the tap stops before the page's own handler.
    document.addEventListener('click', function (event) {
      if (!activeElement) return;
      var button = event.target && event.target.closest && event.target.closest('button.fullscreen-icon');
      if (!button || !activeElement.contains(button)) return;
      event.preventDefault();
      event.stopImmediatePropagation();
      exit();
    }, true);

    let skipSeconds = 10, holdEnabled = false, centerEnabled = false, swipeEnabled = false, cancelGestures = () => {};
    // Let YouTube see both taps. Only seek if the provider left the playhead alone.
    if (['m.youtube.com', 'www.youtube.com'].includes(location.hostname)) {
      const excluded = seekControl + ',button,a,input,select,textarea,[role="button"],[role="dialog"],' +
        '[role="menu"],[contenteditable],.ytp-chrome-bottom,.player-controls-top,.fullscreen-action-menu';
      let down, first, pending, hint, hideHint, holdTimer, boosted;
      function releaseHold() {
        clearTimeout(holdTimer);
        const old = boosted;
        boosted = null;
        if (old && old.video.currentSrc === old.source && old.video.playbackRate === 2) {
          try { old.video.playbackRate = old.rate; } catch {}
        }
      }
      cancelGestures = resetTaps;
      function resetTaps() {
        releaseHold();
        down = first = null;
        clearTimeout(pending);
        clearTimeout(hideHint);
        hint?.remove();
        hint = null;
      }
      function currentVideo() {
        if (!activeElement?.isConnected || document.hidden || location.pathname !== '/watch' ||
            document.pictureInPictureElement || activeElement.querySelector('[aria-modal="true"],dialog[open]')) return;
        const videos = activeElement.querySelectorAll('video');
        if (videos.length !== 1) return;
        const v = videos[0];
        if (!v.currentSrc || !Number.isFinite(v.duration) || v.duration <= 0 || v.ended || v.error ||
            v.seeking || v.closest('.ad-showing,.ad-interrupting,.ytp-live,[hidden],[inert],[aria-hidden="true"]')) return;
        return v;
      }
      function seekIfUnclaimed(tap) {
        const v = currentVideo();
        if (!v || v !== tap.video || tap.page !== location.href || v.currentSrc !== tap.source ||
            Math.abs(v.currentTime - tap.time) > 0.4 + (performance.now() - tap.at) / 1000 * Math.abs(v.playbackRate)) return;
        if (tap.paused !== v.paused) return;
        if (!tap.side && !tap.drag) {
          if (!centerEnabled) return;
          try { if (v.paused) v.play()?.catch(() => {}); else v.pause(); } catch {}
          return;
        }
        for (let i = 0; i < v.seekable.length; i++) {
          const start = v.seekable.start(i), end = v.seekable.end(i);
          if (v.currentTime < start || v.currentTime > end) continue;
          const target = Math.max(start, Math.min(end, v.duration, tap.drag ? tap.goal : v.currentTime + tap.side * skipSeconds * (tap.count - 1)));
          const delta = target - v.currentTime;
          if (!Number.isFinite(delta) || Math.abs(delta) < 0.001) return;
          const magnitude = Math.abs(delta);
          const label = magnitude < 0.1 ? '<0.1' : String(Math.round(magnitude * 10) / 10);
          try { v.currentTime = target; } catch { return; }
          hint = document.createElement('span');
          hint.setAttribute('aria-hidden', 'true');
          const seconds = Math.floor(target);
          const clock = Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0');
          hint.textContent = (delta > 0 ? '+' : '−') + label + ' s · ' + clock;
          hint.style.cssText = 'position:fixed;top:50%;transform:translate(-50%,-50%);pointer-events:none;' +
            'z-index:2147483646;padding:8px 14px;border-radius:24px;background:rgba(0,0,0,.72);' +
            'color:white;font:600 16px system-ui;left:' + (delta > 0 ? '78%' : '22%');
          activeElement.appendChild(hint);
          hideHint = setTimeout(() => { hint?.remove(); hint = null; }, 600);
          return;
        }
      }
      const observe = (name, fn) => document.addEventListener(name, fn, {capture:true, passive:true});
      observe('pointerdown', e => {
        if (!activeElement) return;
        const prior = first;
        resetTaps();
        if (e.pointerType !== 'touch' || !e.isPrimary || !activeElement.contains(e.target) ||
            e.target.closest(excluded)) return;
        const v = currentVideo();
        if (!v) return;
        const r = v.getBoundingClientRect();
        const x = (e.clientX - r.left) / r.width, y = (e.clientY - r.top) / r.height;
        if (!(y > 0.2 && y < 0.78 && x > 0.05 && x < 0.95)) return;
        const center = x >= 0.4 && x <= 0.6;
        if (center && !holdEnabled && !centerEnabled && !swipeEnabled) return;
        const at = performance.now();
        down = {id:e.pointerId, x:e.clientX, y:e.clientY, side:center ? 0 : x < 0.5 ? -1 : 1, count:1,
          video:v, source:v.currentSrc, page:location.href, at, paused:v.paused, width:r.width, time:v.currentTime};
        if (holdEnabled && !v.paused && v.playbackRate > 0 && v.playbackRate < 2) {
          const touch = down, rate = v.playbackRate;
          holdTimer = setTimeout(() => {
            if (touch !== down || currentVideo() !== v || touch.page !== location.href ||
                touch.source !== v.currentSrc || v.paused || v.playbackRate !== rate) return;
            try {
              // Claim first because a ratechange can fire during the assignment.
              boosted = {video:v, source:v.currentSrc, rate};
              v.playbackRate = 2;
              if (!boosted || v.playbackRate !== 2) return resetTaps();
              hint = document.createElement('span');
              hint.textContent = '2×';
              hint.style.cssText = 'position:fixed;top:22%;left:48%;pointer-events:none;z-index:2147483646;background:#001633cc;color:white;padding:8px 14px;border-radius:22px';
              activeElement.appendChild(hint);
            } catch { releaseHold(); }
          }, 550);
        }
        if (prior && at - (prior.last ?? prior.at) <= 330 && prior.side === down.side && prior.video === v &&
            prior.source === down.source && prior.page === down.page &&
            Math.hypot(prior.x - down.x, prior.y - down.y) <= 36) first = prior;
      });
      const moved = e => Math.hypot(e.clientX - down.x, e.clientY - down.y) > 12;
      observe('pointermove', e => {
        if (!down) return;
        if (e.pointerId !== down.id) return resetTaps();
        if (!down.drag && !moved(e)) return;
        const dx = e.clientX - down.x, dy = Math.abs(e.clientY - down.y);
        if (!swipeEnabled || boosted || (!down.drag && Math.abs(dx) <= dy * 2) ||
            currentVideo() !== down.video || down.video.currentSrc !== down.source) return resetTaps();
        const range = timeline(down.video);
        if (!range || range.live) return resetTaps();
        releaseHold();
        first = null;
        down.drag = true;
        const factor = dy >= 144 ? 0.1 : dy >= 96 ? 0.25 : dy >= 48 ? 0.5 : 1;
        const change = (e.clientX - (down.previousX ?? down.x)) / down.width * Math.min(180,range.end-range.start);
        down.goal = Math.max(range.start, Math.min(range.end,(down.goal ?? down.time) + change * factor));
        down.previousX = e.clientX;
        if (!hint) {
          hint = document.createElement('span');
          hint.style.cssText = 'position:fixed;top:28%;left:50%;transform:translateX(-50%);pointer-events:none;z-index:2147483646;background:#001633dd;color:white;padding:8px 14px;border-radius:22px';
          activeElement.appendChild(hint);
        }
        const sec = Math.floor(down.goal);
        hint.textContent = Math.floor(sec/60) + ':' + String(sec%60).padStart(2,'0') + ' · ' + factor + '×';
      });
      // Automatic capture release after pointerup must not erase an already completed tap.
      observe('lostpointercapture', e => {
        if (down && down.id === e.pointerId) resetTaps();
      });
      observe('pointerup', e => {
        if (!down) return;
        if (down.drag && down.id === e.pointerId) {
          const drag = down;
          resetTaps();
          pending = setTimeout(() => seekIfUnclaimed(drag), 160);
          return;
        }
        if (boosted || (!down.side && !centerEnabled)) return resetTaps();
        releaseHold();
        if (down.id !== e.pointerId || moved(e) || performance.now() - down.at > 220) return resetTaps();
        const tap = down;
        down = null;
        if (!first) { first = tap; return; }
        const origin = first;
        origin.count++;
        origin.last = tap.at;
        pending = setTimeout(() => { first = null; seekIfUnclaimed(origin); }, 350);
      });
      for (const name of ['pointercancel','fullscreenchange','visibilitychange','enterpictureinpicture'])
        observe(name, resetTaps);
      // A provider can pause and restart before the delayed fallback runs. The
      // event itself takes priority even if the final media state looks unchanged.
      for (const name of ['play','pause','ended','error','emptied','loadstart','seeking','ratechange'])
        observe(name, e => {
          if (!activeElement?.contains(e.target) || e.target.tagName !== 'VIDEO') return;
          if (name === 'ratechange' && boosted?.video === e.target && e.target.playbackRate === 2) return;
          if (name === 'seeking' && hint && !down && !first && !boosted) return;
          resetTaps();
        });
      for (const name of ['blur','pagehide','popstate','orientationchange','resize']) window.addEventListener(name, resetTaps);
    }

    // The app's rotate button follows the provider's controls: while presented, the visibility of
    // a control that fades with the seek bar (YouTube's fullscreen button) is reported on change.
    // Observes only. Without such a control nothing is reported and the app falls back to taps.
    // Several controls, since a portrait layout can hide some of them for good (the app's own
    // portrait style hides YouTube's fullscreen row); any one showing means the controls show.
    var controlSelector = 'button.fullscreen-icon,.ytp-fullscreen-button,.player-control-play-pause-icon,' +
      '.player-controls-top,.ytp-play-button';
    var controlsReported = null;
    var controlsTimer = null;
    function shows(control) {
      if (control.getClientRects().length === 0) return false;
      var opacity = 1;
      for (var n = control; n && n.nodeType === 1; n = n.parentElement) {
        var style = getComputedStyle(n);
        if (style.visibility === 'hidden' || style.display === 'none') return false;
        var own = parseFloat(style.opacity);
        if (!isNaN(own)) opacity *= own;
      }
      return opacity > 0.5;
    }
    function controlsVisible() {
      var controls = activeElement ? activeElement.querySelectorAll(controlSelector) : [];
      if (!controls.length) return null;
      for (var i = 0; i < controls.length; i++) if (shows(controls[i])) return true;
      return false;
    }
    // Only move YouTube's rendered captions. Leave embedded subtitles, native tracks,
    // the video transform and the provider's own caption positioning intact.
    const youtubeCaptions = ['m.youtube.com', 'www.youtube.com'].includes(location.hostname);
    const lifted = new Map();
    function clearCaptionLift(node) {
      const previous = lifted.get(node);
      if (previous && node.style.getPropertyValue('translate') === previous.value)
        node.style.removeProperty('translate');
      lifted.delete(node);
    }
    function updateCaptions(visible) {
      const windows = youtubeCaptions && visible && activeElement?.classList.contains('quietfeed-in-window-column')
        ? activeElement.querySelectorAll('.caption-window') : [];
      for (const node of lifted.keys()) {
        if (!Array.prototype.includes.call(windows, node) || !shows(node)) clearCaptionLift(node);
      }
      if (!windows.length) return;
      const height = window.innerHeight;
      // The native capsule occupies the bottom border even when only the top controls show.
      const inset = parseFloat(getComputedStyle(activeElement).borderBottomWidth) ||
        (height >= window.innerWidth ? 84 : 68);
      let limit = height - inset;
      for (const control of activeElement.querySelectorAll(seekControl + ',button.fullscreen-icon,.ytp-chrome-bottom,.player-controls-bottom')) {
        const box = control.getBoundingClientRect();
        if (box.height > 0 && box.top > height * 0.55 && box.top < limit && shows(control))
          limit = box.top;
      }
      for (const node of windows) {
        if (!shows(node)) continue;
        const old = lifted.get(node);
        const current = node.style.getPropertyValue('translate');
        if (old && current !== old.value) { lifted.delete(node); continue; }
        if (!old && (current || !['', 'none'].includes(getComputedStyle(node).getPropertyValue('translate')))) continue;
        const rect = node.getBoundingClientRect();
        // Undo our previous offset in the measurement so repeated polls never accumulate it.
        const offset = old?.offset || 0;
        const lift = Math.max(0, Math.min(Math.ceil(rect.bottom + offset - limit + 8),
                                         Math.floor(rect.top + offset - 8)));
        if (lift === offset) continue;
        if (!lift) { clearCaptionLift(node); continue; }
        node.style.setProperty('translate', '0px -' + lift + 'px', 'important');
        lifted.set(node, {offset: lift, value: node.style.getPropertyValue('translate')});
      }
    }
    function reportControls() {
      alignPlayer();
      var visible = controlsVisible();
      updateCaptions(visible);
      if (visible === null || visible === controlsReported) return;
      controlsReported = visible;
      try {
        window.webkit.messageHandlers.stillfeed.postMessage({ type: 'fullscreenControls', visible: visible });
      } catch (error) { /* The native bridge may not be ready during teardown. */ }
    }
    document.addEventListener('fullscreenchange', function () {
      clearInterval(controlsTimer);
      for (const node of lifted.keys()) clearCaptionLift(node);
      controlsTimer = null;
      controlsReported = null;
      if (activeElement) controlsTimer = setInterval(reportControls, 200);
    });

    // The presented picture's size, after its rotation transform, so the app can choose landscape or
    // portrait. Reported on entry and whenever the picture changes (autoplay from wide to vertical).
    // Numbers only; never the source, title or URL.
    function presentedVideo() {
      var videos = activeElement ? activeElement.querySelectorAll('video') : [];
      return videos.length === 1 ? videos[0] : null;
    }
    var reportedSize = '';
    function reportSize() {
      var v = presentedVideo();
      var w = v ? v.videoWidth : 0, h = v ? v.videoHeight : 0;
      var key = activeElement ? w + 'x' + h : '';
      if (key === reportedSize) return;
      reportedSize = key;
      if (!activeElement) return;
      try {
        window.webkit.messageHandlers.stillfeed.postMessage({ type: 'fullscreenVideoSize', width: w, height: h });
      } catch (error) { /* The native bridge may not be ready during teardown. */ }
    }
    document.addEventListener('fullscreenchange', reportSize);
    ['loadedmetadata', 'resize'].forEach(function (name) {
      document.addEventListener(name, function (event) {
        if (activeElement && activeElement.contains(event.target)) reportSize();
      }, true);
    });

    // A jump of more than a minute on the presented picture (YouTube's seek bar, a chapter, the app)
    // is reported with the time it left, so the app can offer to go back. Times only.
    let steady = null, undo = null, returning = null;
    function sample(v) {
      return {video:v, source:v.currentSrc, page:location.href, time:v.currentTime};
    }
    function matches(v, point) {
      return !!point && v === point.video && v.isConnected && v.currentSrc &&
        v.currentSrc === point.source && location.href === point.page;
    }
    function clearJumps() { steady = undo = returning = null; }
    for (const name of ['fullscreenchange','visibilitychange','enterpictureinpicture'])
      document.addEventListener(name, clearJumps, true);
    window.addEventListener('pagehide', clearJumps);
    window.addEventListener('popstate', clearJumps);
    document.addEventListener('timeupdate', function (event) {
      const v = presentedVideo();
      if (!v || event.target !== v || v.seeking) return;
      if (v.closest('.ad-showing,.ad-interrupting,.ytp-live')) return clearJumps();
      steady = sample(v);
    }, true);
    document.addEventListener('seeked', function (event) {
      const v = presentedVideo();
      if (!v || event.target !== v) return;
      const prior = steady;
      const restored = matches(v, returning) && Math.abs(v.currentTime - returning.time) < 1;
      clearJumps();
      if (v.closest('.ad-showing,.ad-interrupting,.ytp-live') || !Number.isFinite(v.duration)) return;
      steady = sample(v);
      if (restored || !matches(v, prior) || Math.abs(v.currentTime - prior.time) <= 60) return;
      try {
        window.webkit.messageHandlers.stillfeed.postMessage({type:'fullscreenSeekJump', from:prior.time, to:v.currentTime});
        undo = {...prior, expires:performance.now() + 3000};
      } catch { /* The native bridge may be gone. */ }
    }, true);

    // The app's entry points: full screen from a rotation or swipe, exit, and pinch fit or fill.
    // They act on the watch page's own player only and return plain values.
    function watchVideo() {
      if (location.pathname !== '/watch' || document.pictureInPictureElement) return null;
      var main = document.querySelectorAll('#movie_player video.html5-main-video, .html5-video-player video.html5-main-video');
      var videos = main.length ? main : document.querySelectorAll('#movie_player video, .html5-video-player video');
      if (videos.length !== 1) return null;
      var v = videos[0];
      return v.isConnected && v.currentSrc && !v.error ? v : null;
    }
    // A scrub is bound to one presentation and media resource. Never pass a media URL to Swift.
    // Reloading the same URL must not restart the identifier sequence at one.
    // Keep each identifier exactly representable by both JavaScript and Swift Int.
    function nextPanelID() {
      const words = window.crypto.getRandomValues(new Uint32Array(2));
      return 1 + (words[0] & 0xfffff) * 4294967296 + words[1];
    }
    let binding = null;
    function invalidatePanel() {
      binding = null;
      return null;
    }
    for (const name of ['pagehide','popstate']) window.addEventListener(name, invalidatePanel);
    for (const name of ['fullscreenchange','enterpictureinpicture','visibilitychange'])
      document.addEventListener(name, invalidatePanel, true);
    // A provider transport action supersedes the panel snapshot even when the
    // source stays the same. Ignore unrelated media elsewhere on the page.
    for (const name of ['play','pause','seeking','ended','error'])
      document.addEventListener(name, e => {
        if (binding?.video === e.target) binding = null;
      }, true);
    function timeline(v) {
      if (!v || !v.currentSrc || !v.isConnected || v.error || v.seeking || document.hidden ||
          document.pictureInPictureElement || location.pathname !== '/watch' ||
          v.closest('.ad-showing,.ad-interrupting') || activeElement.querySelector('[aria-modal="true"],dialog[open]')) return invalidatePanel();
      const live = !!v.closest('.ytp-live') || v.duration === Infinity;
      const ranges = v.seekable;
      for (let i = 0; i < ranges.length; i++) {
        const start = ranges.start(i), end = live ? ranges.end(i) : Math.min(v.duration, ranges.end(i));
        if (!(Number.isFinite(start) && Number.isFinite(end) && end > start &&
              start >= 0 && start <= v.currentTime && v.currentTime <= end)) continue;
        // An advancing DVR window can overlap the previous one. A discontinuity
        // must not carry a pending Go Live command into a different interval.
        if (!binding || binding.video !== v || binding.source !== v.currentSrc ||
            binding.page !== location.href || binding.live !== live ||
            start >= binding.end || end <= binding.start) {
          binding = {video:v, source:v.currentSrc, page:location.href, live, id:nextPanelID()};
        }
        binding.start = start;
        binding.end = end;
        let buffered = v.currentTime;
        for (let j = 0; j < v.buffered.length; j++)
          if (v.buffered.start(j) <= v.currentTime && v.buffered.end(j) >= v.currentTime)
            buffered = Math.min(end, v.buffered.end(j));
        return {id:binding.id, start, end, buffered, live, edge:live && i === ranges.length - 1};
      }
      return invalidatePanel();
    }
    // Watch the direct children along the player path, not the entire feed.
    // Only during an autoplay gap do we need to search the player subtree.
    let trackedRoot = null, trackedVideo = null, replacement = null;
    // A source reset and a DOM replacement can be successive stages of the
    // same transition. Keep one recovery deadline until a resource returns.
    function hasResource(v) {
      return !!(v.currentSrc || v.srcObject || v.getAttribute('src')?.trim() ||
        Array.from(v.querySelectorAll('source[src]')).some(s => s.getAttribute('src').trim()));
    }
    function sourceChanged(event) {
      const v = event.target;
      if (!trackedRoot || v !== trackedVideo || !trackedRoot.contains(v)) return;
      if (event.type === 'emptied' || event.type === 'loadstart') {
        clearJumps();
        invalidatePanel();
      }
      if (hasResource(v)) {
        if (replacement && presentedVideo() === v) reconcilePlayer();
      } else if (event.type === 'emptied') {
        awaitReplacement(trackedRoot);
      }
    }
    for (const name of ['emptied','loadstart','loadedmetadata','playing'])
      document.addEventListener(name, sourceChanged, true);

    function transportVideo() {
      const v = presentedVideo();
      return v?.isConnected && (v.currentSrc || v.srcObject) && !v.error ? v : null;
    }

    function cancelReplacement() {
      if (!replacement) return;
      clearTimeout(replacement.grace);
      clearTimeout(replacement.deadline);
      replacement = null;
    }

    function awaitReplacement(root) {
      // Anchor both timers to the first loss. Spinner updates and duplicate
      // candidates must not keep the page locked indefinitely.
      if (replacement) return;
      const attempt = replacement = {};
      function check(final) {
        if (replacement !== attempt || activeElement !== root) return;
        if (!root.isConnected || root.ownerDocument !== document) return exit();
        // A video may have arrived before the mutation observer ran.
        const candidate = presentedVideo();
        if (candidate && hasResource(candidate)) return reconcilePlayer();
        if (final || (!root.querySelector('video') && root.getAttribute('aria-busy') !== 'true')) exit();
      }
      attempt.grace = setTimeout(() => check(false), 1500);
      attempt.deadline = setTimeout(() => check(true), 5000);
    }

    const playerChanges = new MutationObserver(records => {
      if (typeof document === 'undefined' || !activeElement) return;
      if (!activeElement.isConnected || activeElement.ownerDocument !== document) {
        exit();
        return;
      }
      if (!trackedVideo || records.some(record => Array.from(record.removedNodes)
          .some(node => node === trackedVideo || node.contains(trackedVideo)))) {
        reconcilePlayer();
      }
    });

    function stopTracking() {
      playerChanges.disconnect();
      cancelReplacement();
      trackedRoot = trackedVideo = null;
    }

    function reconcilePlayer() {
      const root = activeElement;
      if (!root) return;
      const old = trackedVideo;
      const next = !replacement && old && root.contains(old) ? old : presentedVideo();
      playerChanges.disconnect();
      if (old && old !== next) {
        cancelGestures();
        clearJumps();
        invalidatePanel();
      }
      trackedVideo = next;
      if (!next) {
        playerChanges.observe(root, {childList:true, subtree:true});
        awaitReplacement(root);
      } else {
        // A bare replacement node is only a placeholder. Do not extend the
        // deadline on DOM churn. Initial presentation can precede source selection.
        if (hasResource(next)) cancelReplacement();
        else if (old !== next) awaitReplacement(root);
        if (requestedElement?.tagName === 'VIDEO') requestedElement = next;
        const wrappers = [];
        for (let node = next.parentElement; node && node !== root; node = node.parentElement) {
          wrappers.push(node);
          playerChanges.observe(node, {childList:true});
        }
        for (const node of filled) {
          if (!wrappers.includes(node)) node.classList.remove('quietfeed-in-window-fill');
        }
        for (const node of wrappers) node.classList.add('quietfeed-in-window-fill');
        filled = wrappers;
        root.classList.toggle('quietfeed-in-window-column', wrappers.length > 0);
        if (old !== next) {
          controlsReported = null;
          reportSize();
        }
      }
      for (let node = root; node; node = node.parentNode) {
        if (node !== root || next) playerChanges.observe(node, {childList:true});
      }
    }

    document.addEventListener('fullscreenchange', () => {
      // Providers can repeat fullscreenchange without changing the presentation.
      if (activeElement && activeElement === trackedRoot) return;
      stopTracking();
      if (!activeElement || activeElement.tagName === 'VIDEO' || !activeElement.querySelector('video')) return;
      trackedRoot = activeElement;
      trackedVideo = requestedElement?.tagName === 'VIDEO' ? requestedElement : presentedVideo();
      reconcilePlayer();
    });

    // Only offer tracks exposed by the current HTML video. No page scraping or network requests.
    const trackIDs = new WeakMap();
    let trackSerial = 0;
    function choices(v, audio) {
      const entries = [];
      const list = audio ? v.audioTracks : v.textTracks;
      for (const track of Array.from(list || []).slice(0, 48)) {
        if (!audio && !['subtitles','captions'].includes(track.kind)) continue;
        const name = String(track.label || track.language || '').trim().slice(0, 80);
        if (!name) continue;
        if (!trackIDs.has(track)) trackIDs.set(track, ++trackSerial);
        entries.push({track, id:trackIDs.get(track), name, selected:audio ? !!track.enabled : track.mode === 'showing'});
      }
      return entries;
    }
    function extras(v, range) {
      if (!range || v.mediaKeys) return null;
      const chapters = [];
      for (const track of Array.from(v.textTracks || [])) {
        if (track.kind !== 'chapters' || !track.cues) continue;
        for (let i = 0; i < track.cues.length && chapters.length < 100; i++) {
          const cue = track.cues[i], start = cue.startTime;
          const title = String(cue.text || '').trim().slice(0, 80);
          if (title && start >= range.start && start < range.end) chapters.push({start, title});
        }
        break;
      }
      const describe = ({id,name,selected}) => ({id,name,selected});
      return {chapters, captions:choices(v,false).map(describe), audio:choices(v,true).map(describe)};
    }
    Object.defineProperty(window, '__quietfeedInWindowFullscreen', {
      configurable: false, enumerable: false, writable: false,
      value: Object.freeze({
        configure: function (options) {
          if (!activeElement || !options || ![0,5,10,15,30].includes(options.skip)) return false;
          cancelGestures();
          skipSeconds = options.skip;
          holdEnabled = options.hold === true;
          centerEnabled = options.center === true;
          swipeEnabled = options.swipe === true;
          return true;
        },
        selectTrack: function (request) {
          const v = presentedVideo(), range = timeline(v);
          if (!range || v.mediaKeys || range.id !== request?.id || request.page !== location.href ||
              !['audio','captions'].includes(request.kind)) return false;
          const audio = request.kind === 'audio', entries = choices(v,audio);
          const choice = entries.find(entry => entry.id === request.track);
          if (!entries.length || (!choice && (audio || request.track !== 0))) return false;
          try {
            if (audio) {
              choice.track.enabled = true;
              return choice.track.enabled;
            }
            if (choice) choice.track.mode = 'showing';
            for (const entry of entries) {
              if (entry !== choice && entry.track.mode === 'showing') entry.track.mode = 'disabled';
            }
            return !choice || choice.track.mode === 'showing';
          } catch { return false; }
        },
        precisionSeek: function (request) {
          const v = presentedVideo(), range = timeline(v);
          if (!range || range.id !== request?.id || (request.edge && !range.edge) || v.seeking || request.page !== location.href) return false;
          const time = request.edge && range.edge ? Math.max(range.start, range.end - 0.25) : request.time;
          if (!Number.isFinite(time) || time < range.start || time > range.end) return false;
          // Consume before assigning. WebKit delivers seeking asynchronously.
          binding = null;
          try { v.currentTime = time; return true; } catch { return false; }
        },
        ownsQueueVideo: function (video) {
          return !!activeElement && activeElement.isConnected && presentedVideo() === video &&
            watchVideo() === video && document.fullscreenElement === requestedElement;
        },
        enterQueuedVideo: function (video) {
          if (activeElement || !video || watchVideo() !== video) return false;
          enter(video);
          return !!activeElement;
        },
        enter: function () {
          if (activeElement) return true;
          var v = watchVideo();
          if (!v) return false;
          enter(v);
          return !!activeElement;
        },
        exit: function () {
          if (!activeElement) return false;
          exit();
          return true;
        },
        // Scale (1 to 8), the element's top-left corner and the picture's 1× frame in screen points,
        // from the app's pinch.
        setZoom: function (zoom) {
          var v = presentedVideo();
          if (!v || !zoom) return false;
          var scale = zoom.scale, x = zoom.x, y = zoom.y, frame = zoom.frame;
          if (![scale, x, y].every(Number.isFinite) || scale < 1 || scale > 8) return false;
          if (zoomedVideo && zoomedVideo !== v) clearZoom();
          if (scale <= 1.001) { clearZoom(); return true; }
          if (!frame || ![frame.x, frame.y, frame.width, frame.height].every(Number.isFinite) ||
              frame.width <= 0 || frame.height <= 0) return false;
          var width = v.clientWidth || window.innerWidth, height = v.clientHeight || window.innerHeight;
          if (!(width > 0 && height > 0)) return false;
          if (!zoomedVideo) {
            zoomedVideo = v;
            zoomSaved = {};
            zoomProperties.forEach(function (name) {
              zoomSaved[name] = { value: v.style.getPropertyValue(name), priority: v.style.getPropertyPriority(name) };
            });
          }
          zoomValues = zoomStyleValues(scale, x, y, frame, width, height);
          zoomScale = scale;
          applyZoomStyle();
          if (!zoomWatcher && typeof MutationObserver === 'function') {
            zoomWatcher = new MutationObserver(applyZoomStyle);
            zoomWatcher.observe(v, { attributes: true, attributeFilter: ['style'] });
          }
          return true;
        },
        setFill: function (fill) {
          if (!activeElement || typeof fill !== 'boolean') return false;
          var root = document.documentElement;
          root.classList.toggle('quietfeed-fill', fill);
          root.classList.toggle('quietfeed-fit', !fill);
          return true;
        },
        // YouTube's own fullscreen action row (hidden here; see the stylesheet) drives the app's
        // floating action bar. Kinds come from structure, not wording: the two toggle renderers are
        // like then dislike. Save is matched by label, or is the second of exactly two plain buttons
        // (share, save), as seen in Simulator.
        pageActions: function () {
          var menu = document.querySelector('.fullscreen-action-menu');
          if (!menu) return null;
          var toggles = menu.querySelectorAll('ytm-slim-metadata-toggle-button-renderer button');
          var plain = menu.querySelectorAll('ytm-slim-metadata-button-renderer button');
          var save = null;
          for (var i = 0; i < plain.length && !save; i++) {
            if (/save|playlist/i.test(plain[i].getAttribute('aria-label') || '')) save = plain[i];
          }
          if (!save && plain.length === 2) save = plain[1];
          return { like: toggles[0] || null, dislike: toggles[1] || null, save: save };
        },
        // Presses one of YouTube's own buttons. Like and dislike wait briefly for the page to confirm
        // the new pressed state; save opens YouTube's own sheet.
        pressAction: function (kind) {
          var api = this;
          if (['like', 'dislike', 'save'].indexOf(kind) < 0) return false;
          var button = (api.pageActions() || {})[kind];
          if (!button || button.disabled) return false;
          var before = button.getAttribute('aria-pressed');
          button.click();
          if (kind === 'save') return true;
          return new Promise(function (resolve) {
            var tries = 0;
            (function check() {
              var now = button.getAttribute('aria-pressed');
              if (now !== before) return resolve(now === 'true');
              if (++tries > 10) return resolve(null);
              setTimeout(check, 100);
            })();
          });
        },
        // What the app's own labels may show, read from what the page itself displays, plus the
        // screen bands the provider's visible controls occupy so the app's labels never cover them.
        // Missing values stay null and the app shows nothing for them.
        info: function (panelOpen) {
          var v = presentedVideo();
          if (!v) return invalidatePanel();
          var clean = function (text) {
            var value = String(text || '').replace(/\s+/g, ' ').trim().slice(0, 120);
            return value || null;
          };
          // The fullscreen watch layout may leave the owner row out of the page; YouTube's media
          // session (Now Playing) then carries the channel name as the artist.
          var mediaArtist = function () {
            try { return clean(navigator.mediaSession && navigator.mediaSession.metadata &&
                               navigator.mediaSession.metadata.artist); } catch (e) { return null; }
          };
          var channelNode = document.querySelector(
            'ytm-slim-owner-renderer .slim-owner-channel-name, ytm-slim-owner-renderer a[href^="/@"]');
          // A display name is not necessarily a handle. Only show @ when the
          // owner link supplies one, without its tracking query or fragment.
          let handle = null;
          const ownerLink = document.querySelector('ytm-slim-owner-renderer a[href^="/@"]');
          if (ownerLink) {
            try {
              const name = decodeURIComponent(ownerLink.pathname.slice(1)).replace(/\/$/, '');
              if (/^@[\p{L}\p{M}\p{N}_.-]{1,64}$/u.test(name)) handle = name;
            } catch (_) { /* Use the visible owner name. */ }
          }
          var chapter = null;
          try {
            for (var t = 0; t < (v.textTracks || []).length && chapter === null; t++) {
              var track = v.textTracks[t];
              if (track.kind !== 'chapters' || !track.cues) continue;
              for (var c = 0; c < track.cues.length; c++) {
                var cue = track.cues[c];
                if (cue.startTime <= v.currentTime && v.currentTime < cue.endTime) { chapter = clean(cue.text); break; }
              }
            }
          } catch (e) { /* A missing chapter track leaves the chapter empty. */ }
          var height = window.innerHeight || document.documentElement.clientHeight || 0;
          const viewportWidth = window.innerWidth || document.documentElement.clientWidth || 0;
          let topControlLeft = null, topControlY = null;
          // Leftmost visible control, so the app's rows can share the provider's margin.
          let margin = null;
          var top = 0, bottom = height, measured = false;
          var controls = activeElement.querySelectorAll('button,[role="button"],[role="slider"],' + seekControl);
          for (var i = 0; i < controls.length; i++) {
            if (!shows(controls[i])) continue;
            var r = controls[i].getBoundingClientRect();
            if (!r.width || !r.height) continue;
            // Screen-reader-only buttons (YouTube's 12 pt "Hide player controls" at the top left) are
            // not on-screen controls and must not pull the row edge or margin to zero.
            if (r.width <= 16 && r.height <= 16) continue;
            if (Number.isFinite(r.left) && r.left >= 0) margin = Math.min(margin ?? r.left, r.left);
            if (r.top < height * 0.35) {
              top = Math.max(top, r.bottom);
              measured = true;
              if (r.bottom > 0 && r.left < (topControlLeft ?? viewportWidth) && r.left + r.width > 0) {
                topControlLeft = Math.max(0, r.left);
                topControlY = r.top + r.height / 2;
              }
            }
            else if (r.bottom > height * 0.6) { bottom = Math.min(bottom, r.top); measured = true; }
          }
          // The modal panel is independent of visibility of the underlying controls.
          if (panelOpen === true) { top = 0; bottom = height; measured = true; }
          const range = timeline(v);
          return { title: clean(document.title.replace(/\s+-\s+YouTube$/, '')),
            channel: handle || clean(channelNode?.textContent) || mediaArtist(), chapter: chapter,
            position: v.currentTime, duration: Number.isFinite(v.duration) ? v.duration : null,
            live: !!v.closest('.ytp-live') || v.duration === Infinity, page: location.href,
            timeline: range, extras: panelOpen === true ? extras(v,range) : null, pixels: [v.videoWidth, v.videoHeight], rate: v.playbackRate,
            actions: (function (api) {
              var found = api.pageActions();
              var cfg = window.ytcfg, signedIn = null;
              try { signedIn = cfg && typeof cfg.get === 'function' ? cfg.get('LOGGED_IN') === true : null; } catch (e) {}
              if (!found) return null;
              var state = function (b) { return b ? b.getAttribute('aria-pressed') === 'true' : null; };
              return { signedIn: signedIn, like: state(found.like), dislike: state(found.dislike), save: !!found.save };
            })(this),
            // The zoom actually on the presented picture, so the app notices a replaced video element.
            zoom: zoomedVideo && zoomedVideo === v ? zoomScale : 1,
            viewportWidth, topControlLeft, topControlY, margin, topBand: measured ? top : null, bottomBand: measured ? bottom : null, height: height };
        },
        // Transport on the presented picture only, through the standard media element API.
        // Ads and live streams are left to the provider.
        state: function () {
          var v = transportVideo();
          if (!v) return null;
          return { playing: !v.paused && !v.ended, position: v.currentTime,
            duration: Number.isFinite(v.duration) ? v.duration : null, rate: v.playbackRate,
            width: v.videoWidth, height: v.videoHeight };
        },
        play: function () {
          var v = transportVideo();
          if (!v || v.closest('.ad-showing,.ad-interrupting')) return false;
          var started = v.play();
          if (started && started.catch) started.catch(function () {});
          return true;
        },
        pause: function () {
          var v = transportVideo();
          if (!v || v.closest('.ad-showing,.ad-interrupting')) return false;
          v.pause();
          return true;
        },
        // Undo seek: back to a reported time on the same picture, without offering undo again.
        undoSeek: function (seconds) {
          var v = transportVideo();
          if (!v || !matches(v, undo) || seconds !== undo.time || performance.now() >= undo.expires ||
              document.hidden || document.pictureInPictureElement || v.seeking || v.error ||
              !Number.isFinite(seconds) || !Number.isFinite(v.duration) ||
              seconds < 0 || seconds >= v.duration || v.closest('.ad-showing,.ad-interrupting,.ytp-live')) return false;
          for (var i = 0; i < v.seekable.length; i++) {
            if (seconds < v.seekable.start(i) || seconds > v.seekable.end(i)) continue;
            returning = undo;
            undo = null;
            try { v.currentTime = seconds; } catch (e) { returning = null; return false; }
            return true;
          }
          return false;
        },
        seekBy: function (seconds) {
          var v = transportVideo();
          if (!v || typeof seconds !== 'number' || !Number.isFinite(seconds) || !Number.isFinite(v.duration) ||
              v.closest('.ad-showing,.ad-interrupting,.ytp-live')) return false;
          for (var i = 0; i < v.seekable.length; i++) {
            var start = v.seekable.start(i), end = v.seekable.end(i);
            if (v.currentTime < start || v.currentTime > end) continue;
            try { v.currentTime = Math.max(start, Math.min(end, v.duration, v.currentTime + seconds)); } catch (e) { return false; }
            return true;
          }
          return false;
        }
      })
    });

    // Taps while presented: the app shows its rotate button briefly, alongside the provider's
    // own controls, instead of keeping it on screen. Observes only; the tap continues to the page.
    document.addEventListener('pointerup', function () {
      if (!activeElement) return;
      try {
        window.webkit.messageHandlers.stillfeed.postMessage({ type: 'fullscreenTap' });
      } catch (error) { /* The native bridge may not be ready during teardown. */ }
    }, { capture: true, passive: true });
  }

  document.addEventListener('keydown', function (event) {
    if (event.key === 'Escape' && activeElement) {
      event.preventDefault();
      exit();
    }
  }, true);
})();
