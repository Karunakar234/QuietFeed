// Shared closed-dialog rule. Loaded ahead of SiteShortcut, PlayerAction and MiniVideoStatus, and interpolated
// into WebModel.setMiniPlayerMode and startPictureInPicture, so every caller agrees on which dialog is open.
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
