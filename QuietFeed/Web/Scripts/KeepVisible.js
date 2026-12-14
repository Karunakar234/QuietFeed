(function () {
  var props = { hidden: false, webkitHidden: false, visibilityState: 'visible', webkitVisibilityState: 'visible' };
  Object.keys(props).forEach(function (name) {
    try {
      Object.defineProperty(document, name, { configurable: true, get: function () { return props[name]; } });
    } catch (e) { /* leave the browser's own value */ }
  });
  ['visibilitychange', 'webkitvisibilitychange'].forEach(function (type) {
    window.addEventListener(type, function (event) { event.stopImmediatePropagation(); }, true);
  });
})();