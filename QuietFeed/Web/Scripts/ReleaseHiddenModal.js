(function () {
  var timer = null;
  function anyVisiblePopup() {
    var popups = document.querySelectorAll('tp-yt-paper-dialog, tp-yt-iron-dropdown, ytmusic-popup-container [role="dialog"], dialog[open]');
    for (var i = 0; i < popups.length; i++) {
      var box = popups[i].getBoundingClientRect();
      if (box.width > 0 && box.height > 0 && getComputedStyle(popups[i]).visibility !== 'hidden') return true;
    }
    return false;
  }
  function check() {
    timer = null;
    var blocked = document.querySelectorAll('ytmusic-app-layout[inert], ytmusic-player-bar[inert], ytmusic-app [inert]');
    if (!blocked.length || anyVisiblePopup()) return;
    for (var i = 0; i < blocked.length; i++) blocked[i].removeAttribute('inert');
  }
  // Wait a moment so a pop-up that's still opening counts as visible.
  function schedule() { if (timer === null) timer = setTimeout(check, 400); }
  new MutationObserver(schedule).observe(document.documentElement, {
    subtree: true, childList: true, attributes: true, attributeFilter: ['inert', 'style', 'hidden']
  });
  document.addEventListener('touchstart', check, true);
})();