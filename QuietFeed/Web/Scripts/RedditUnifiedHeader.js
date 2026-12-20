(function () {
  if (!/(^|\.)reddit\.com$/i.test(location.hostname)) return;
  const marker = 'data-quietfeed-reddit-header';
  if (document.querySelector('style[data-qf-reddit-chrome]')) return;
  const style = document.createElement('style');
  style.setAttribute('data-qf-reddit-chrome', '');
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
  function shownDialog(node) {
    return visible(node) && !node.closest('[hidden],[inert],[aria-hidden="true"]') &&
      node.getBoundingClientRect().height > 0;
  }
  const candidates = 'a[href], button, [role="button"], input, [role="searchbox"], [slot]';
  function eligible(node) {
    return node.matches(candidates) && !node.closest('article,[role="article"],dialog,[role="dialog"],[hidden],[inert],[disabled],[aria-disabled="true"],[aria-hidden="true"]') &&
      (!node.matches('a') || (node.hasAttribute('href') && node.origin===location.origin &&
        !node.hasAttribute('download') && (!node.target || node.target==='_self')));
  }
  function isMenu(node) {
    return eligible(node) && !node.form && !node.closest('form') &&
      (/^(open )?(navigation )?menu$/i.test(label(node)) ||
       (!label(node) && /hamburger/i.test(node.getAttribute('slot') || '')));
  }
  function isSearch(node) {
    return eligible(node) && (/^search\b/i.test(label(node)) ||
      node.matches('input[type="search"], [role="searchbox"], a[href^="/search"]'));
  }
  function sync() {
    pending = false;
    if (header?.isConnected && header.contains(menu) && header.contains(search) &&
        isMenu(menu) && isSearch(search)) return;
    header?.removeAttribute(marker);
    header = menu = search = undefined;
    const bars = document.querySelectorAll('shreddit-header, reddit-header-large, header');
    for (const bar of bars) {
      if (!visible(bar) || bar.getBoundingClientRect().top > 180) continue;
      const controls = [...bar.querySelectorAll(candidates)];
      const foundMenu = controls.find(node => isMenu(node) && visible(node));
      const foundSearch = controls.find(node => node !== foundMenu && isSearch(node) && visible(node));
      if (!foundMenu || !foundSearch) continue;
      header = bar;
      menu = foundMenu;
      search = foundSearch;
      header.setAttribute(marker, '');
      return;
    }
  }
  let frame = 0;
  function schedule() {
    if (pending || document.hidden) return;
    pending = true;
    frame = requestAnimationFrame(() => {
      frame = 0;
      if (document.hidden) { pending = false; return; }
      sync();
    });
  }
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
      if (frame) cancelAnimationFrame(frame);
      frame = 0;
      pending = false;
    } else schedule();
  });
  window.addEventListener('pageshow', schedule);
  window.addEventListener('popstate', schedule);
  window.__quietfeedRedditHeader = {
    press(kind) {
      if (kind !== 'menu' && kind !== 'search') return false;
      const dialogs='dialog[open],[aria-modal="true"],[role="dialog"],[role="alertdialog"]';
      if (Array.from(document.querySelectorAll(dialogs)).some(shownDialog)) return false;
      sync();
      const control = kind === 'menu' ? menu : search;
      if (!control) return false;
      if (typeof control.click === 'function') control.click();
      else control.focus?.();
      return true;
    }
  };
  new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true, attributes: true,
    attributeFilter: ['aria-label','title','slot','href','role','type','disabled','aria-disabled','hidden','aria-hidden','inert','form','target','download'] });
  sync();
})();