const state = window.__quietFeedMiniVideo;
const video = state?.element?.deref?.();
if (!video || !video.isConnected || location.href !== state.url || video.currentSrc !== state.source ||
    !document.documentElement.classList.contains('quietfeed-mini-player') ||
    !video.matches('video.quietfeed-mini-player-video') || video.ended || video.error ||
    video.closest('[hidden],[inert],[aria-hidden="true"]') ||
    document.querySelector('dialog[open], [aria-modal="true"]:not([aria-hidden="true"])')) return false;
const rect=video.getBoundingClientRect(), style=getComputedStyle(video);
if (rect.width<=0 || rect.height<=0 || style.visibility!=='visible' || style.opacity==='0') return false;
if (toggle) {
  if (video.paused) {
    try { await video.play(); } catch { return false; }
  } else video.pause();
}
return true;