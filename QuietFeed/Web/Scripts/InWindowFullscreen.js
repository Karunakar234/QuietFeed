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
        /* Keeps the provider's bottom controls and seek bar clear of the home indicator. */
        padding-bottom: max(env(safe-area-inset-bottom, 0px), 24px) !important;
        box-sizing: border-box !important;
      }
      /* iPhone YouTube: its fullscreen action row (like, dislike, share, save, More videos) sat over
         the video and the seek bar's drag area (seen on device: 380+48 over 396+44). Hidden in this
         fullscreen only, like Apple's player; it returns on exit. The seek bar stays on top. */
      .quietfeed-in-window-column .fullscreen-action-menu {
        display: none !important;
      }
      .quietfeed-in-window-column .ytPlayerProgressBarHost {
        z-index: 2147483646 !important;
      }
      .quietfeed-in-window-column > .quietfeed-in-window-fill {
        flex: 1 1 auto !important; min-height: 0 !important; height: auto !important;
      }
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
  var seekControl = '[role="slider"],.ytp-progress-bar,.ytProgressBarLineProgressBar,.ytm-progress-bar,input[type="range"]';
  function playerFor(video) {
    for (var n = video.parentElement; n && n !== document.body && n !== document.documentElement; n = n.parentElement) {
      if (n.querySelector(seekControl)) return n;
    }
    return (video.closest && video.closest('#player-container-id,ytm-player,.html5-video-player')) ||
      video.parentElement || video;
  }
  var filled = [];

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
    document.documentElement.style.background = '#000';
    document.body.style.background = '#000';
    document.body.style.overflow = 'hidden';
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
    if (filled.length) window.dispatchEvent(new Event('resize'));
    return Promise.resolve();
  }

  function exit() {
    if (!activeElement) return Promise.resolve();
    activeElement.classList.remove('quietfeed-in-window-fullscreen', 'quietfeed-in-window-column');
    if (savedStyle === null) activeElement.removeAttribute('style');
    else activeElement.setAttribute('style', savedStyle);
    activeElement = null;
    requestedElement = null;
    savedStyle = null;
    document.documentElement.classList.remove('quietfeed-fullscreen');
    document.body.style.overflow = '';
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
  }

  document.addEventListener('keydown', function (event) {
    if (event.key === 'Escape' && activeElement) {
      event.preventDefault();
      exit();
    }
  }, true);
})();