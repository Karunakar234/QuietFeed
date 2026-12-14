(function () {
  var activeElement = null;
  var savedStyle = null;

  function ensureStyle() {
    if (document.getElementById('quietfeed-fullscreen-style')) return;
    var fullscreenStyle = document.createElement('style');
    fullscreenStyle.id = 'quietfeed-fullscreen-style';
    fullscreenStyle.textContent = `
      html.quietfeed-fullscreen, html.quietfeed-fullscreen body {
        background: #000 !important;
        overflow: hidden !important;
      }
      .quietfeed-in-window-fullscreen,
      .quietfeed-in-window-fullscreen video {
        background: #000 !important;
      }
      .quietfeed-in-window-fullscreen video {
        object-fit: contain !important;
      }
    `;
    (document.head || document.documentElement).appendChild(fullscreenStyle);
  }

  function notify() {
    document.dispatchEvent(new Event('fullscreenchange'));
    document.dispatchEvent(new Event('webkitfullscreenchange'));
    try {
      window.webkit.messageHandlers.stillfeed.postMessage({ type: 'videoFullscreen', active: !!activeElement });
    } catch (error) { /* The native bridge may not be ready during teardown. */ }
  }

  function enter(element) {
    if (!element || activeElement === element) return Promise.resolve();
    if (activeElement) exit();
    ensureStyle();
    activeElement = element;
    savedStyle = element.getAttribute('style');
    document.documentElement.classList.add('quietfeed-fullscreen');
    element.classList.add('quietfeed-in-window-fullscreen');
    Object.assign(element.style, {
      position: 'fixed', inset: '0', width: '100vw', height: '100vh',
      maxWidth: 'none', maxHeight: 'none', margin: '0', zIndex: '2147483647',
      background: '#000', boxShadow: '0 0 0 100vmax #000'
    });
    document.documentElement.style.background = '#000';
    document.body.style.background = '#000';
    document.body.style.overflow = 'hidden';
    notify();
    return Promise.resolve();
  }

  function exit() {
    if (!activeElement) return Promise.resolve();
    activeElement.classList.remove('quietfeed-in-window-fullscreen');
    if (savedStyle === null) activeElement.removeAttribute('style');
    else activeElement.setAttribute('style', savedStyle);
    activeElement = null;
    savedStyle = null;
    document.documentElement.classList.remove('quietfeed-fullscreen');
    document.body.style.overflow = '';
    notify();
    return Promise.resolve();
  }

  try {
    Object.defineProperty(Document.prototype, 'fullscreenEnabled', { configurable: true, get: function () { return true; } });
    Object.defineProperty(Document.prototype, 'webkitFullscreenEnabled', { configurable: true, get: function () { return true; } });
    Object.defineProperty(Document.prototype, 'fullscreenElement', { configurable: true, get: function () { return activeElement; } });
    Object.defineProperty(Document.prototype, 'webkitFullscreenElement', { configurable: true, get: function () { return activeElement; } });
    Object.defineProperty(Element.prototype, 'requestFullscreen', { configurable: true, value: function () { return enter(this); } });
    Object.defineProperty(Element.prototype, 'webkitRequestFullscreen', { configurable: true, value: function () { return enter(this); } });
    Object.defineProperty(Document.prototype, 'exitFullscreen', { configurable: true, value: exit });
    Object.defineProperty(Document.prototype, 'webkitExitFullscreen', { configurable: true, value: exit });
  } catch (error) { /* Keep WebKit's implementation if a property cannot be replaced. */ }

  document.addEventListener('keydown', function (event) {
    if (event.key === 'Escape' && activeElement) {
      event.preventDefault();
      exit();
    }
  }, true);
})();