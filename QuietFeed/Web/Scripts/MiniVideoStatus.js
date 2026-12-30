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
  const rect=video.getBoundingClientRect();
  return rect.width>0 && rect.height>0 && renderedMedia(video);
}
if (!current()) return false;
// Only an explicit YouTube mini-player command can move the pinned video.
// Never cross an unbuffered gap between separate seekable ranges.
if (typeof skipSeconds !== 'undefined' && skipSeconds !== 0) {
  if (toggle || (skipSeconds !== -10 && skipSeconds !== 10) ||
      !['m.youtube.com', 'www.youtube.com'].includes(location.hostname) ||
      location.pathname !== '/watch' || state.streaming || video.loop || video.seeking ||
      video.closest('.ad-showing,.ad-interrupting,.ytp-live') ||
      !Number.isFinite(video.duration) || video.duration <= 0) return false;
  const time = video.currentTime;
  const ranges = video.seekable;
  for (let i = 0; i < ranges.length; i++) {
    const start = ranges.start(i), end = ranges.end(i);
    if (time < start || time > end) continue;
    const destination = Math.max(start, Math.min(time + skipSeconds, end, video.duration));
    if (!Number.isFinite(destination) || destination === time) return false;
    try { video.currentTime = destination; } catch { return false; }
    return true;
  }
  return false;
}
if (toggle) {
  if (video.paused) {
    try { await video.play(); } catch { return false; }
    // Expansion or another minimize can replace the session during the promise.
    return current() && !video.paused;
  } else video.pause();
}
return true;
