(function () {
  function log(msg) {
    try { window.webkit.messageHandlers.stillfeed.postMessage({ type: 'debug', message: String(msg).slice(0, 600) }); } catch (e) {}
  }
  function describe(el) {
    var parts = [];
    for (var i = 0; el && i < 6; i++, el = el.parentElement) {
      var cs = getComputedStyle(el);
      parts.push(el.tagName.toLowerCase() + (el.id ? '#' + el.id : '') +
        (el.className && typeof el.className === 'string' ? '.' + el.className.trim().split(/\s+/).slice(0, 2).join('.') : '') +
        (el.hasAttribute('data-stillfeed-hidden') ? '[QF-HIDDEN]' : '') +
        (cs.position === 'fixed' ? '[fixed]' : '') + (cs.pointerEvents === 'none' ? '[pe:none]' : ''));
    }
    return parts.join(' < ');
  }
  ['touchstart', 'click'].forEach(function (type) {
    document.addEventListener(type, function (e) {
      var t = e.touches && e.touches[0];
      var x = t ? t.clientX : e.clientX, y = t ? t.clientY : e.clientY;
      log(type + ' @' + Math.round(x) + ',' + Math.round(y) + ' target=' + describe(e.target) +
          ' | atPoint=' + describe(document.elementFromPoint(x, y)) + ' defaultPrevented=' + e.defaultPrevented +
          ' | modal: dialog[open]=' + document.querySelectorAll('dialog[open]').length +
          ' inert=' + Array.prototype.map.call(document.querySelectorAll('[inert]'), function (n) { return n.tagName.toLowerCase(); }).join(',') +
          ' qfHidden=' + Array.prototype.map.call(document.querySelectorAll('[data-stillfeed-hidden]'), function (n) { return n.tagName.toLowerCase(); }).join(',') +
          ' bodyPE=' + (document.body ? getComputedStyle(document.body).pointerEvents : '?'));
    }, true);
  });
  ['play', 'playing', 'pause', 'error', 'stalled'].forEach(function (type) {
    document.addEventListener(type, function (e) {
      var m = e.target;
      log('media ' + type + ' src=' + String(m.currentSrc || '').slice(0, 60) + ' err=' + (m.error ? m.error.code + ' ' + m.error.message : ''));
    }, true);
  });
  window.addEventListener('error', function (e) { log('js error ' + e.message); });
  window.addEventListener('unhandledrejection', function (e) { log('rejection ' + (e.reason && e.reason.message || e.reason)); });
  new MutationObserver(function (records) {
    records.forEach(function (r) {
      r.addedNodes.forEach(function (n) {
        if (n.nodeType !== 1) return;
        var tag = n.tagName.toLowerCase();
        if (/dialog|popup|sheet|backdrop|overlay|upsell|promo|toast/.test(tag) || n.getAttribute('role') === 'dialog') {
          log('added ' + tag + ' text="' + (n.textContent || '').trim().replace(/\s+/g, ' ').slice(0, 160) + '"');
        }
      });
    });
  }).observe(document.documentElement, { childList: true, subtree: true });
  log('diagnostics ready ' + navigator.userAgent);
})();