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
  window.__qfReadPresentation = () => {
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
