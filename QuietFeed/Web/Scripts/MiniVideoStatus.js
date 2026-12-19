const state = window.__quietFeedMiniVideo;
const video = state?.element?.deref?.();
function ownsPresentation(v) {
  return v.webkitDisplayingFullscreen || v.webkitPresentationMode === 'fullscreen' ||
    v.webkitPresentationMode === 'picture-in-picture';
}
function current() {
  if (!video || state.invalidated || window.__quietFeedMiniVideo !== state || !video.isConnected ||
      video.ownerDocument !== document || location.href !== state.url || video.currentSrc !== state.source ||
      document.fullscreenElement || document.pictureInPictureElement || ownsPresentation(video) ||
      !document.documentElement.classList.contains('quietfeed-mini-player') ||
      (state.streaming && (video.loop || video.closest('.ad-showing,.ad-interrupting'))) ||
      !video.matches('video.quietfeed-mini-player-video') || video.ended || video.error ||
      video.closest('[hidden],[inert],[aria-hidden="true"],[data-preview="true"],[data-testid="preview"]') ||
      shownModal()) return false;
  // Another video can enter fullscreen or PiP before WebKit updates the document flags.
  for (const other of document.getElementsByTagName('video')) {
    if (other !== video && ownsPresentation(other)) return false;
  }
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