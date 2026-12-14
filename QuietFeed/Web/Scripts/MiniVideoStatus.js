function shownModal() {
  // Sites may hide a dismissed dialog instead of removing it.
  const mini = document.documentElement.classList.contains('quietfeed-mini-player');
  return Array.from(document.querySelectorAll('dialog[open],[aria-modal="true"]')).some(m => {
    if (m.closest('[hidden],[inert],[aria-hidden="true"]')) return false;
    if (getComputedStyle(m).visibility === 'hidden' &&
        // Mini mode hides the page with visibility too, so there it only closes a dialog
        // that was already hidden, and unchanged, when mini mode began.
        (!mini || window.__quietFeedMiniClosedModals?.get(m) === m.className + '|' + (m.getAttribute('style') || ''))) return false;
    for (let n = m; n; n = n.parentElement) {
      const style = getComputedStyle(n);
      // A faded-out sheet that no longer takes taps is closed; one fading in still takes them.
      if (style.display === 'none' || (style.opacity === '0' && style.pointerEvents === 'none')) return false;
    }
    // A drawer moved fully offscreen is closed; a zero-size wrapper is not.
    const r = m.getBoundingClientRect();
    if ((r.width > 0 && (r.right <= 0 || r.left >= innerWidth)) ||
        (r.height > 0 && (r.bottom <= 0 || r.top >= innerHeight))) return false;
    return true;
  });
}
const state = window.__quietFeedMiniVideo;
const video = state?.element?.deref?.();
function current() {
  if (!video || window.__quietFeedMiniVideo !== state || !video.isConnected ||
      video.ownerDocument !== document || location.href !== state.url || video.currentSrc !== state.source ||
      document.fullscreenElement || document.pictureInPictureElement || video.webkitDisplayingFullscreen ||
      ['fullscreen','picture-in-picture'].includes(video.webkitPresentationMode) ||
      !document.documentElement.classList.contains('quietfeed-mini-player') ||
      (state.streaming && (video.loop || video.closest('.ad-showing,.ad-interrupting'))) ||
      !video.matches('video.quietfeed-mini-player-video') || video.ended || video.error ||
      video.closest('[hidden],[inert],[aria-hidden="true"],[data-preview="true"],[data-testid="preview"]') ||
      shownModal()) return false;
  const rect=video.getBoundingClientRect(), style=getComputedStyle(video);
  return rect.width>0 && rect.height>0 && style.visibility==='visible' && style.opacity!=='0';
}
if (!current()) return false;
if (toggle) {
  if (video.paused) {
    try { await video.play(); } catch { return false; }
    // Expansion or another minimize can replace the session during the promise.
    return current() && !video.paused;
  } else video.pause();
}
return true;