(function () {
  if (!/(^|\.)reddit\.com$/i.test(location.hostname)) return;
  const marker = 'data-quietfeed-reddit-header';
  const style = document.createElement('style');
  style.textContent = `[${marker}] { display: none !important; }`;
  document.head.appendChild(style);
  let header;
  let menu;
  let search;
  let pending = false;

  function label(node) {
    return (node?.getAttribute('aria-label') || node?.getAttribute('title') || node?.textContent || '')
      .replace(/\s+/g, ' ').trim();
  }
  function visible(node) {
    return !!node && node.getClientRects().length > 0 && getComputedStyle(node).visibility === 'visible';
  }
  function sync() {
    pending = false;
    if (header?.isConnected && menu?.isConnected && search?.isConnected) return;
    header?.removeAttribute(marker);
    header = menu = search = undefined;
    const bars = document.querySelectorAll('shreddit-header, reddit-header-large, header');
    for (const bar of bars) {
      if (!visible(bar) || bar.getBoundingClientRect().top > 180) continue;
      const controls = [...bar.querySelectorAll('a[href], button, [role="button"], input, [role="searchbox"], [slot]')];
      const foundMenu = controls.find(node =>
        /^(open )?(navigation )?menu$/i.test(label(node)) ||
        /hamburger/i.test(node.getAttribute('slot') || '')
      );
      const foundSearch = controls.find(node =>
        /^search\b/i.test(label(node)) || node.matches('input[type="search"], [role="searchbox"], a[href^="/search"]')
      );
      if (!foundMenu || !foundSearch) continue;
      header = bar;
      menu = foundMenu;
      search = foundSearch;
      header.setAttribute(marker, '');
      return;
    }
  }
  function schedule() {
    if (pending) return;
    pending = true;
    requestAnimationFrame(sync);
  }
  window.__quietfeedRedditHeader = {
    press(kind) {
      sync();
      const control = kind === 'menu' ? menu : search;
      if (!control) return false;
      if (typeof control.click === 'function') control.click();
      else control.focus?.();
      return true;
    }
  };
  new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true, attributes: true,
    attributeFilter: ['aria-label', 'title', 'slot', 'href'] });
  sync();
})();