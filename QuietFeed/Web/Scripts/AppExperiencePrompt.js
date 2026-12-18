(function () {
  if (location.protocol !== 'https:' || !/(^|\.)(facebook|instagram)\.com$/i.test(location.hostname)) return;
  const about = /get the full (app )?experience|open (the )?(facebook|instagram)( app)?|use the app|get the app/i;
  const dismiss = /^(close|not now|no thanks|maybe later|dismiss)$/i;
  const marker = 'data-quietfeed-app-prompt';
  const style = document.createElement('style');
  style.textContent = `[${marker}] { display: none !important; }`;
  (document.head || document.documentElement).appendChild(style);
  const pressed = new WeakMap();
  let pending = false;
  function name(node) {
    return (node.getAttribute('aria-label') || node.textContent || '').replace(/\s+/g, ' ').trim();
  }
  // React sites listen for pointer/mouse events, not only click.
  function press(node, valid) {
    const init = { bubbles: true, cancelable: true, view: window };
    for (const type of ['pointerdown', 'mousedown', 'pointerup', 'mouseup']) {
      const Event = type.startsWith('pointer') && window.PointerEvent ? PointerEvent : MouseEvent;
      node.dispatchEvent(new Event(type, init));
      if (!valid()) return false;
    }
    node.click();
    return true;
  }
  // The pop-up's whole layer: its fixed-position wrapper also holds the backdrop and, on some sites, the X.
  // Never a wrapper that holds the video itself.
  const protectedContent = 'video,audio,form,input,textarea,select,[contenteditable]:not([contenteditable="false"]),[role="textbox"]';
  const dialogs = 'dialog,[role="dialog"],[aria-modal="true"]';
  const interrupted = new WeakSet();
  function isPromotion(dialog) {
    if (!dialog.isConnected || !dialog.matches('[role="dialog"],[aria-modal="true"]') ||
        dialog.closest(protectedContent + ',[hidden],[inert],[aria-hidden="true"]') ||
        dialog.querySelector(protectedContent) || dialog.querySelector(dialogs)) return false;
    const label = (dialog.getAttribute('aria-label') || '').trim();
    if (/^(comments?|replies|sign in|log in|login|sign up)\b/i.test(label)) return false;
    return about.test((label + ' ' + (dialog.textContent || '')).slice(0, 600));
  }
  function canDismiss(control) {
    return control.matches('button,[role="button"]') && !control.form &&
      !control.closest('form,a[href],[disabled],[aria-disabled="true"],[hidden],[inert],[aria-hidden="true"]') &&
      control.getClientRects().length && dismiss.test(name(control));
  }
  // A provider can reuse the same node for an account action during pointerdown.
  function dismissPrompt(dialog, root, control) {
    pressed.set(dialog, Date.now());
    if (!press(control, () => isPromotion(dialog) && layer(dialog) === root &&
        root.contains(control) && canDismiss(control))) interrupted.add(dialog);
    else setTimeout(schedule, 1600);
  }
  function layer(dialog) {
    let root = dialog;
    for (let node = dialog.parentElement; node && node !== document.body; node = node.parentElement) {
      if (getComputedStyle(node).position === 'fixed') root = node;
    }
    // A fixed page shell may also contain another dialog, an editor or the player.
    if (root === dialog || root.matches(dialogs) || root.querySelector(protectedContent) ||
        [...root.querySelectorAll(dialogs)].some(node => node !== dialog)) return dialog;
    return root;
  }
  const reelStyle = document.createElement('style');
  const reelFrame = 'data-quietfeed-reel-frame';
  const reelPage = 'data-quietfeed-reel-page';
  reelStyle.textContent = `html[${reelPage}], html[${reelPage}] body, html[${reelPage}] body > div {
    background: #000 !important; }`;
  (document.head || document.documentElement).appendChild(reelStyle);
  let lastReelSync = 0;
  let resizeRequests = 0;
  function clearReelMarks() {
    resizeRequests = 0;
    for (const node of document.querySelectorAll(`[${reelFrame}]`)) node.style.removeProperty('transform');
    for (const node of document.querySelectorAll(`[${reelFrame}]`)) node.removeAttribute(reelFrame);
    document.documentElement.removeAttribute(reelPage);
  }
  // Facebook's reel viewer is a fixed box sized once (698 pt with 648 pt reels on a 874 pt screen: the
  // screen minus QuietFeed's header and footer, which were showing on the feed). Forcing its height broke
  // Facebook's swiping, so Facebook is asked to measure again with a resize event, which it handles
  // itself. Until it fills the screen (or if it never does) the box is centred on a black page.
  function fillFacebookReels() {
    document.documentElement.setAttribute(reelPage, '');
    const video = [...document.querySelectorAll('video')].find(v => v.getBoundingClientRect().height > 0);
    if (!video) return;
    let list;
    for (let node = video; node && node !== document.body; node = node.parentElement) {
      if (/y/.test(getComputedStyle(node).scrollSnapType)) { list = node; break; }
    }
    const frame = list && list.parentElement;
    if (!frame || frame === document.body) return;
    for (const node of document.querySelectorAll(`[${reelFrame}]`)) {
      if (node !== frame) { node.style.removeProperty('transform'); node.removeAttribute(reelFrame); }
    }
    frame.setAttribute(reelFrame, '');
    const height = frame.offsetHeight;
    if (height > 0 && height < innerHeight - 1 && resizeRequests < 6) {
      resizeRequests += 1;
      window.dispatchEvent(new Event('resize'));
    }
    const offset = height > 0 && height < innerHeight ? Math.round((innerHeight - height) / 2) : 0;
    const value = `translateY(${offset}px)`;
    if (frame.style.getPropertyValue('transform') !== value) frame.style.setProperty('transform', value, 'important');
  }
  function syncReelPage() {
    if (!/^\/reels?(\/|$)/.test(location.pathname)) { clearReelMarks(); return; }
    const now = Date.now();
    if (now - lastReelSync < 300) { setTimeout(schedule, 320); return; }
    lastReelSync = now;
    if (/(^|\.)facebook\.com$/i.test(location.hostname)) fillFacebookReels();
  }
  function sync() {
    pending = false;
    syncReelPage();
    const now = Date.now();
    const promotions = new Set();
    for (const dialog of document.querySelectorAll('[role="dialog"], [aria-modal="true"]')) {
      if (interrupted.has(dialog) || !isPromotion(dialog)) continue;
      const marked = dialog.closest(`[${marker}]`);
      if (!marked && !dialog.getClientRects().length) continue;
      const root = layer(dialog);
      if (marked === root) { promotions.add(root); continue; }
      const control = [...root.querySelectorAll('button, [role="button"]')].find(canDismiss);
      const at = pressed.get(dialog);
      if (control && at === undefined) { dismissPrompt(dialog, root, control); continue; }
      if (control && now - at < 1500) { setTimeout(schedule, 1600); continue; }
      promotions.add(root);
    }
    for (const node of document.querySelectorAll(`[${marker}]`)) {
      if (!promotions.has(node)) node.removeAttribute(marker);
    }
    for (const root of promotions) if (!root.hasAttribute(marker)) root.setAttribute(marker, '');
  }
  function schedule() {
    if (pending) return;
    pending = true;
    requestAnimationFrame(sync);
  }
  new MutationObserver(records => {
    // Ignore clock and label churn outside dialogs while still detecting reused layers.
    if (pending) return;
    if (records.some(record => record.type === 'childList' ||
        (record.type === 'characterData' ? record.target.parentElement : record.target)
          ?.closest(`${dialogs},[${marker}]`))) schedule();
  }).observe(document.documentElement, {
    childList: true, subtree: true, characterData: true, attributes: true,
    attributeFilter: ['role','aria-label','aria-modal','aria-hidden','hidden','inert','contenteditable']
  });
  schedule();
})();