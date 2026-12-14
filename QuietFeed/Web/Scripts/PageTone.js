(function () {
  if (location.protocol !== 'https:' || window.__quietfeedPageTone) return;
  window.__quietfeedPageTone = true;
  let last, pending = false, lastRun = 0;
  function background(node) {
    for (; node && node.nodeType === 1; node = node.parentElement) {
      const match = /rgba?\(([^)]+)\)/.exec(getComputedStyle(node).backgroundColor || '');
      if (!match) continue;
      const [r, g, b, a = 1] = match[1].split(',').map(Number);
      if (a > 0.5) return [r, g, b];
    }
    return null;
  }
  function check() {
    pending = false;
    lastRun = Date.now();
    const rgb = background(document.elementFromPoint(innerWidth / 2, 4)) || background(document.body)
      || background(document.documentElement);
    // No background of its own means the browser's canvas shows: white unless the page opts into dark.
    const light = rgb ? (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255 > 0.6
      : !/dark/.test(getComputedStyle(document.documentElement).colorScheme || '');
    if (light === last) return;
    last = light;
    window.webkit.messageHandlers.stillfeed.postMessage({ type: 'pageTone', light });
  }
  function schedule() {
    if (pending) return;
    pending = true;
    setTimeout(check, Math.max(0, 500 - (Date.now() - lastRun)));
  }
  addEventListener('scroll', schedule, { passive: true, capture: true });
  addEventListener('popstate', schedule);
  addEventListener('pageshow', schedule);
  setInterval(schedule, 2000);
  schedule();
})();