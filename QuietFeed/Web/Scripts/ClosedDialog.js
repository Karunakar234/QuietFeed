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
