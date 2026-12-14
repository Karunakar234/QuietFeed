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
      document.querySelector('dialog[open], [aria-modal="true"]:not([aria-hidden="true"])')) return false;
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