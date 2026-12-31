// Runs only in the main frame's isolated WKContentWorld. The page keeps its
// controls and event stream. Native/cross-origin controls need no DOM access.
(() => {
  if (window.__qfReadPresentation) return;
  const youtube = /(^|\.)youtube\.com$/.test(location.hostname);
  const slider = '.ytp-progress-bar,.ytp-scrubber-button,.ytProgressBarLineProgressBar,' +
    '.ytPlayerProgressBarHost,.ytProgressBarPlayheadProgressBarPlayheadDot,.ytm-progress-bar,' +
    '[role="slider"][aria-label*="seek" i],input[type="range"][aria-label*="time" i],' +
    '[role="slider"][aria-valuetext*=":"],input[type="range"][aria-label*="seek" i],' +
    '.vjs-progress-holder,.plyr__progress,.shaka-range-container[data-shaka-controls="seek"],' +
    '[data-uia="timeline"],[data-testid="seek-bar"],[data-testid="progress-bar"]';
  let native = null, root = null, mode = 'inline', owner = null, previous = '';
  let control = false;
  let hidden = false, style = null, watchedBody = null, video = null;
  // Optional fallbacks for exposed, unprotected HTML video surfaces. WebKit, native
  // controls, embedded frames and the YouTube in-window adapter retain their inputs.
  let prefs = null, press = null, first = null, timer = null, pending = null, accelerated = null;
  function clearInput() {
    if (timer != null) clearTimeout(timer);
    if (pending != null) clearTimeout(pending);
    timer = pending = press = first = null;
    const old = accelerated;
    accelerated = null;
    if (old && old.video.currentSrc === old.src && old.video.playbackRate === 2) {
      try { old.video.playbackRate = old.rate; } catch {}
    }
  }
  function eligible() {
    return prefs && root && mode === 'html' && !hidden && !document.hidden && owner === null &&
      !root.classList?.contains('quietfeed-in-window-fullscreen') && !document.pictureInPictureElement &&
      video?.isConnected && !video.controls && !video.mediaKeys && !video.srcObject && video.currentSrc &&
      !video.error && !video.seeking && !video.ended && Number.isFinite(video.duration) && video.duration > 0 &&
      !video.closest('.ad-showing,.ad-interrupting,.ytp-live,[aria-hidden="true"],[inert]') &&
      !root.querySelector('[role="dialog"],[role="menu"],dialog[open],iframe') &&
      (video === root || root.querySelectorAll('video').length === 1);
  }
  function same(t) {
    return eligible() && t.video === video && t.src === video.currentSrc && t.page === location.href &&
      t.paused === video.paused && t.rate === video.playbackRate &&
      Math.abs(video.currentTime - t.time) <= 0.4 + (performance.now() - t.at) / 1000 * Math.abs(t.rate);
  }
  function startInput(e) {
    const prior = first;
    clearInput();
    if (!prefs || e.pointerType !== 'touch' || !e.isPrimary || e.target !== video || !eligible()) return;
    const box = video.getBoundingClientRect();
    const x = (e.clientX - box.left) / box.width, y = (e.clientY - box.top) / box.height;
    if (!(y > 0.2 && y < 0.75 && x > 0.07 && x < 0.93)) return;
    const t = press = {video, id:e.pointerId, x:e.clientX, y:e.clientY, at:performance.now(),
      src:video.currentSrc, page:location.href, rate:video.playbackRate, paused:video.paused,
      side:x < 0.4 ? -1 : x > 0.6 ? 1 : 0, time:video.currentTime};
    if (prior && t.at - prior.at <= 330 && t.side === prior.side &&
        Math.hypot(prior.x - t.x, prior.y - t.y) <= 36 && same(prior)) first = prior;
    if (prefs.hold && !t.paused && t.rate > 0 && t.rate < 2) {
      timer = setTimeout(() => {
        if (press !== t || !same(t)) return;
        try { accelerated = t; video.playbackRate = 2; } catch { clearInput(); }
      }, 550);
    }
  }
  function moved(e) {
    return press.id !== e.pointerId || Math.hypot(press.x - e.clientX, press.y - e.clientY) > 12;
  }
  function finishInput(e) {
    if (!press) return;
    const t = press, origin = first;
    const valid = !accelerated && !moved(e) && performance.now() - t.at <= 220 && same(t);
    clearInput();
    if (!valid || !t.side || !prefs.skip) return;
    if (!origin) { first = t; return; }
    pending = setTimeout(() => {
      if (!same(origin)) return;
      const ranges = video.seekable;
      for (let i = 0; i < ranges.length; i++) {
        const start = ranges.start(i), end = Math.min(video.duration, ranges.end(i));
        if (video.currentTime < start || video.currentTime > end) continue;
        try { video.currentTime = Math.min(end, Math.max(start, video.currentTime + origin.side * prefs.skip)); } catch {}
        return;
      }
    }, 350);
  }
  const notify = () => {
    const key = mode + ':' + (owner !== null);
    if (previous === key) return;
    previous = key;
    window.webkit?.messageHandlers?.qfPresentation?.postMessage('changed');
  };
  const stop = () => {
    if (owner === null) return;
    owner = null;
    notify();
  };
  const onStart = e => {
    if (owner !== null || !root || mode === 'native' || e.isPrimary === false) return;
    const track = e.target.closest?.(slider);
    const handle = track ||
      (root.classList?.contains('quietfeed-in-window-fullscreen') &&
       e.target.closest?.('button,[role="button"],[role="dialog"],[role="menu"],[role="slider"],input,select,a'));
    if (!handle || !root.contains(handle)) return;
    control = !track;
    owner = e.pointerId ?? e.changedTouches?.[0]?.identifier ?? 0;
    // YouTube can defer seeking until release. Signal the page world through
    // the shared player node before the native countdown gets another tick.
    if (youtube && track && root.classList?.contains('quietfeed-in-window-fullscreen'))
      root.dispatchEvent(new Event('quietfeed-timeline-press'));
    notify();
  };
  const onEnd = e => {
    if (owner === null) return;
    if (e.pointerId != null && owner !== e.pointerId) return;
    if (e.changedTouches?.length && !Array.from(e.changedTouches).some(t => t.identifier === owner)) return;
    stop();
  };
  const changes = new MutationObserver(() => {
    if (!root?.isConnected || (video && !video.isConnected) || (native && !native.isConnected) ||
        (!video && root?.querySelector('video'))) update();
  });
  const bodyObserver = new MutationObserver(() => update());
  const update = () => {
    if (typeof document === "undefined") return;
    if (youtube && document.body && document.body !== watchedBody) {
      watchedBody = document.body;
      bodyObserver.disconnect();
      bodyObserver.observe(watchedBody, {attributes:true, attributeFilter:['faux-fullscreen']});
    }
    if (native && !native.isConnected) native = null;
    // In-window fullscreen (InWindowFullscreen.js) overrides the page world's Fullscreen API,
    // which this isolated world can't see; its marker class is shared DOM.
    const inWindow = document.querySelector('.quietfeed-in-window-fullscreen');
    const html = document.fullscreenElement || document.webkitFullscreenElement || inWindow;
    const faux = youtube && document.body?.getAttribute('faux-fullscreen') === 'true'
      && document.querySelector('#movie_player video,ytm-player video,#player video');
    const next = hidden ? null : native || html || (faux && document.body) || null;
    const media = next?.matches('video') ? next : next === document.body && faux ? faux : next?.querySelector('video') || null;
    const nextMode = !next ? 'inline' : native ? 'native' : html ? 'html' : 'provider';
    if (root !== next || mode !== nextMode || media !== video) {
      clearInput();
      changes.disconnect();
      owner = null;
      style?.remove();
      style = null;
      root = next;
      video = media;
      mode = nextMode;
      if (root) changes.observe(document, {subtree:true, childList:true});
      if (mode === 'html' || mode === 'provider') {
        // A removable stylesheet leaves provider inline declarations intact.
        // Only known seek handles suppress browser panning, never menu lists.
        style = document.createElement('style');
        const scope = mode === 'provider' ? 'body[faux-fullscreen="true"]'
          : root === inWindow ? '.quietfeed-in-window-fullscreen' : ':fullscreen';
        style.textContent = 'html,body{overscroll-behavior:none!important}' +
          (mode === 'provider' ? 'html,body{overflow:hidden!important}' : '') +
          scope + ' :is(' + slider + '){touch-action:none!important}';
        (document.head || document.documentElement).appendChild(style);
      }
    }
    notify();
  };
  window.__qfReadPresentation = options => {
    if (options !== undefined) {
      if (options && [0,5,10,15,30].includes(options.skip)) {
        prefs = {skip:options.skip, hold:options.hold === true};
      } else {
        clearInput();
        prefs = null;
      }
    }
    update();
    return owner !== null && control ? {mode, seeking:false, control:true} : {mode, seeking:owner !== null};
  };
  const listen = (name, fn) => document.addEventListener(name, fn, {capture:true, passive:true});
  listen('webkitbeginfullscreen', e => {
    if (e.target.tagName === 'VIDEO') { native = e.target; update(); }
  });
  listen('webkitendfullscreen', e => {
    if (e.target === native) { native = null; update(); }
  });
  listen('webkitpresentationmodechanged', e => {
    if (e.target.tagName !== 'VIDEO') return;
    if (e.target.webkitPresentationMode === 'fullscreen') native = e.target;
    else if (native === e.target) native = null;
    update();
  });
  listen('enterpictureinpicture', e => {
    if (video && e.target !== video) return;
    if (native === e.target) native = null;
    stop();
    update();
  });
  listen('emptied', e => {
    if (!video || e.target !== video) return;
    if (native === video && !video.webkitDisplayingFullscreen) native = null;
    stop();
    update();
  });
  for (const name of ['DOMContentLoaded','fullscreenchange','webkitfullscreenchange','leavepictureinpicture'])
    listen(name, update);
  listen('loadedmetadata', () => { if (youtube || root) update(); });
  listen('visibilitychange', () => { stop(); update(); });
  if (window.PointerEvent) {
    listen('pointerdown', onStart);
    listen('pointerdown', startInput);
    listen('pointermove', e => { if (press && moved(e)) clearInput(); });
    listen('pointerup', finishInput);
    listen('lostpointercapture', e => {
      if (press && press.id === e.pointerId) clearInput();
    });
    for (const name of ['pointercancel','visibilitychange','fullscreenchange','webkitfullscreenchange'])
      listen(name, clearInput);
    listen('ratechange', e => {
      if (e.target !== video || (accelerated?.video === video && video.playbackRate === 2)) return;
      clearInput();
    });
    for (const name of ['play','pause','seeking','loadstart','emptied','ended','error','enterpictureinpicture'])
      listen(name, e => { if (e.target === video) clearInput(); });
    for (const name of ['blur','pagehide','orientationchange','resize']) window.addEventListener(name, clearInput);
    for (const name of ['pointerup','pointercancel','lostpointercapture']) listen(name, onEnd);
  } else {
    listen('touchstart', onStart);
    listen('touchend', onEnd);
    listen('touchcancel', onEnd);
  }
  window.addEventListener('blur', stop);
  window.addEventListener('pagehide', () => { hidden = true; native = null; update(); });
  window.addEventListener('pageshow', () => { hidden = false; previous = ''; update(); });
  window.addEventListener('orientationchange', () => { stop(); update(); });
  window.visualViewport?.addEventListener('resize', update);
  update();
})();
