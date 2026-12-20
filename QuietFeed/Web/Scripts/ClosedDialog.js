// Shared by page shortcuts, website search, Reddit's header and media controls.
function shownModal() {
  return Array.from(document.querySelectorAll('dialog[open],[aria-modal="true"]')).some(shownDialog);
}

function shownDialog(m) {
  const mini = document.documentElement.classList.contains('quietfeed-mini-player');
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
}


// Opacity is composited through ancestors. A retained player can have positive
// bounds and its own opacity of 1 while its entire parent is invisible.
function renderedMedia(media) {
  if (getComputedStyle(media).visibility !== 'visible') return false;
  for (let n = media; n; n = n.parentElement) {
    const style = getComputedStyle(n);
    if (style.display === 'none' || (style.opacity !== '' && Number(style.opacity) === 0)) return false;
  }
  return true;
}

// The passive health check and active handoff must agree on the selected player.
// Neither selection nor capability probing enters presentation or changes the page.
function pictureInPictureSelection(music) {
  if (document.pictureInPictureEnabled === false || document.pictureInPictureElement || document.fullscreenElement ||
      shownModal()) return null;
  if (music && location.origin !== 'https://music.youtube.com') return null;
  // WebKit can change presentation before the document flags catch up.
  const videos = Array.from(document.querySelectorAll('video'));
  if (videos.some(v => v.webkitDisplayingFullscreen ||
      ['fullscreen','picture-in-picture'].includes(v.webkitPresentationMode))) return null;
  // A pinned video owns the handoff. Never substitute a feed card on pause or navigation.
  const mini = window.__quietFeedMiniVideo;
  let pinned;
  try { pinned = mini?.element?.deref?.(); } catch { return null; }
  if (mini && (mini.invalidated || !pinned?.isConnected || pinned.ownerDocument !== document ||
      mini.url !== location.href || mini.source !== pinned.currentSrc ||
      !pinned.matches('video.quietfeed-mini-player-video') || (mini.streaming && pinned.loop))) return null;
  let video = null, best = -1;
  for (const candidate of videos) {
    if (mini && candidate !== pinned) continue;
    if (music && !candidate.matches('#movie_player video.html5-main-video,ytmusic-player video')) continue;
    if (candidate.paused || candidate.ended || candidate.error || candidate.readyState < 2 ||
        !candidate.videoWidth ||
        candidate.closest('[hidden],[inert],[aria-hidden="true"],.ad-showing,.ad-interrupting,[data-preview="true"],[data-testid="preview"]')) continue;
    const rect = candidate.getBoundingClientRect();
    const width = Math.min(innerWidth, rect.right) - Math.max(0, rect.left);
    const height = Math.min(innerHeight, rect.bottom) - Math.max(0, rect.top);
    if (width <= 0 || height <= 0 || !renderedMedia(candidate)) continue;
    const score = width * height + (candidate.muted || candidate.volume <= 0 ? 0 : innerWidth * innerHeight);
    if (score > best) { video = candidate; best = score; }
  }
  if (!video || video.disablePictureInPicture || video.hasAttribute('disablepictureinpicture') ||
      video.webkitPresentationMode === 'picture-in-picture') return null;
  return {video, mini};
}

function pictureInPictureAPI(video) {
  try {
    if (typeof video.webkitSupportsPresentationMode === 'function' &&
        video.webkitSupportsPresentationMode('picture-in-picture') === true &&
        typeof video.webkitSetPresentationMode === 'function') return 'webkit';
    if (document.pictureInPictureEnabled !== false &&
        typeof video.requestPictureInPicture === 'function') return 'standard';
  } catch {}
  return null;
}
