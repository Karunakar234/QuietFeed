// These standalone bridges share the restricted-page contract in search-media-bridge.test.js.
const restrictedPage = () => {
  const sensitive = /(?:^|\/)(?:login|log-in|signin|sign-in|signup|sign-up|auth|oauth|oauth2|authorize|password|checkout|payment|register|callback|account|accounts|billing|purchase|wallet|security|reset-password)(?:\/|$)/i;
  // A hash route can switch screens. Ordinary fragments and query text are not routes.
  const hashPath = location.hash.match(/^#!?(\/[^?#]*)/);
  try {
    if (sensitive.test(decodeURIComponent(location.pathname)) ||
        (hashPath && sensitive.test(decodeURIComponent(hashPath[1])))) return true;
  } catch { return true; }
  if (document.querySelector('input[type="password"]')) return true;
  return Array.from(document.querySelectorAll('input[autocomplete]')).some(input =>
    /(?:^|\s)(?:one-time-code|current-password|new-password|cc-\S+)(?:\s|$)/i.test(input.getAttribute('autocomplete')));
};
// A delayed call for a different host must not cancel the active page's request.
// On the same host retire the old search presentation even if the new page is restricted.
if (location.origin !== 'https://' + expectedHost) return false;
window.__quietFeedEndSearch?.();
const initialURL = location.href;
let searchDestination = null;
let cancelled = false;
window.__quietFeedSearchRequest = requestID;
const allowedPage = () => !cancelled && window.__quietFeedSearchRequest === requestID &&
  (location.href === initialURL || location.href === searchDestination) && location.origin === 'https://' + expectedHost &&
  !restrictedPage();
if (!allowedPage()) return false;
// Ignore post-local tools and duplicate controls parked outside the viewport.
const postContext='[role="log"],article,[role="article"],[role="feed"],[contenteditable]:not([contenteditable="false"]),[role="textbox"]:not(input)';
const visible = el => {
  if (el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
  const rect = el.getBoundingClientRect(), style = getComputedStyle(el);
  if (!(rect.width > 0 && rect.height > 0 && rect.bottom > 0 && rect.right > 0 &&
    rect.top < innerHeight && rect.left < innerWidth && style.visibility === 'visible' &&
    style.display !== 'none' && style.opacity !== '0')) return false;
  // A retained control may have a visible box but be fully transparent via an ancestor.
  for (let n = el.parentElement; n; n = n.parentElement) {
    const outer = getComputedStyle(n);
    if (outer.display === 'none' || outer.opacity === '0') return false;
  }
  return true;
};
const style=document.createElement('style');
const music=expectedHost==='music.youtube.com', youtube=expectedHost==='m.youtube.com';
const spotify=expectedHost==='open.spotify.com';
let opened=false;
let field;
function cleanup() {
  cancelled=true;
  window.removeEventListener('popstate',cleanup);
  style.remove();
  document.removeEventListener('focusout', blur, true);
  window.removeEventListener('pagehide', cleanup);
  if (window.__quietFeedEndSearch===cleanup) delete window.__quietFeedEndSearch;
}
function blur(event) {
  if (event.target===field) setTimeout(()=>{ if(document.activeElement!==field) cleanup(); },250);
}
try {
  // History traversal and page cache restoration can keep the same URL.
  window.__quietFeedEndSearch=cleanup;
  window.addEventListener('pagehide',cleanup);
  window.addEventListener('popstate',cleanup);
  if (music || youtube) {
    // Restore the provider's own search surface below the floating capsule.
    const header=music ? 'ytmusic-nav-bar' : 'ytm-mobile-topbar-renderer';
    style.textContent='html body '+header+' { display:flex !important; position:fixed !important; top:calc(env(safe-area-inset-top) + 60px) !important; left:0 !important; width:100% !important; z-index:2147483640 !important; }';
    document.head.appendChild(style);
  }
  // Re-evaluate after launcher clicks and focus changes. Never reach through a
  // dialog into the header or treat a composer's people picker as global search.
  const dialogs = () => Array.from(document.querySelectorAll(
    'dialog[open],[role="dialog"],[role="alertdialog"],[aria-modal="true"]'
  )).filter(shownDialog);
  // Distinguish absent references from unresolved ones during page updates.
  const referencedLabel = el => {
    const ids=el.getAttribute('aria-labelledby')?.trim();
    if (!ids) return el.hasAttribute('aria-labelledby') ? '' : null;
    const nodes=ids.split(/\s+/).map(id=>document.getElementById(id));
    return nodes.every(Boolean) ? nodes.map(node=>node.textContent).join(' ').trim().replace(/\s+/g,' ') : '';
  };
  // Comment search can sit beside the post or reuse the header after focus.
  const postSearch = /^(?:open\s+)?search\s+(?:in\s+)?(?:(?:the\s+)?(?:comments|replies)|this\s+(?:post|thread))\b/i;
  // Keep ordinary people search available outside a recipient picker.
  const messageSearch = /^(?:open\s+)?search\s+(?:in\s+(?:(?:this|the)\s+)?(?:conversation|chat)|this\s+(?:conversation|chat)|(?:for\s+)?(?:recipients?|people\s+to\s+message))\b/i;
  // These music sites may expose a collection/queue filter next to global search.
  const musicLibrary = spotify || expectedHost==='www.pandora.com' || expectedHost==='music.amazon.com';
  const collectionSearch = /^(?:open\s+)?search\s+(?:in\s+(?:(?:this|the|your)\s+)?(?:playlist|queue|library|collection)|(?:this|the|your)\s+(?:playlist|queue|library|collection))\b/i;
  // A player can keep its language filter mounted beside the catalog header.
  const languageSearch = /^(?:open\s+)?search\s+(?:for\s+|in\s+)?(?:subtitles|captions|audio tracks|(?:audio |subtitle )?languages)\b/i;
  const languagePanel = /^(?:audio (?:&|and) (?:subtitles|captions)|subtitles|closed captions|audio languages|subtitle languages)$/i;
  // Match channel-only filters, not catalog labels like "Search channels, movies and shows".
  const liveGuide = expectedHost==='tubitv.com' || expectedHost==='pluto.tv';
  const guideSearch = /^(?:open\s+)?search\s+(?:in\s+)?(?:(?:the|this)\s+)?(?:(?:live\s+)?channels|(?:(?:live\s+)?tv|channel|program)\s+guide|guide)[.…]*$/i;
  const guidePanel = /^(?:(?:live\s+)?tv|channel|program)\s+guide$/i;
  // Chat/comment sidebars can be mounted outside an explicit log or feed.
  // Keep these exact host-specific names separate from the global catalog.
  const discussionPanel = expectedHost==='www.twitch.tv' ? /^(?:stream chat|chat)$/i :
    expectedHost==='www.crunchyroll.com' ? /^(?:comments|episode comments)$/i : null;
  const localSearch = el => {
    const scoped = node => [referencedLabel(node),node.getAttribute('aria-label'),node.placeholder,node.title]
      .some(label=>{
        const text=label?.trim();
        return text && (postSearch.test(text) || messageSearch.test(text) ||
          languageSearch.test(text) || (musicLibrary && collectionSearch.test(text)) ||
          (liveGuide && guideSearch.test(text)));
      });
    // A nested generic search landmark must not mask an outer local scope.
    // Named HTML sections are implicit regions even without a role attribute.
    const panels='[role="region"],[role="tabpanel"],section[aria-label],section[aria-labelledby]';
    const containers=panels+',[role="search"],search,[role="complementary"],aside[aria-label],aside[aria-labelledby]';
    for (let node=el.closest(containers); node; node=node.parentElement?.closest(containers)) {
      if (scoped(node)) return true;
      const label=referencedLabel(node) ?? node.getAttribute('aria-label')?.trim() ?? '';
      if (node.matches(panels) && languagePanel.test(label)) return true;
      if (discussionPanel?.test(label)) return true;
      if (liveGuide && (guidePanel.test(label) || guideSearch.test(label))) return true;
    }
    return scoped(el);
  };
  const searchLabel = el => {
    if (localSearch(el)) return false;
    const label=referencedLabel(el);
    // A missing/empty referenced name can be a control mid-recycle.
    if (label==='') return false;
    // Explicit search semantics work independently of the site's language.
    if (el.type==='search' || el.getAttribute('role')==='searchbox') return true;
    return label===null || /^search(?:\s|$)/i.test(label);
  };
  const findField = () => {
    const open=dialogs();
    const scope=open.length ? open[0] : document;
    if (open.length > 1) return null;
    if (open.length) {
      if (scope.querySelector('textarea,[contenteditable]:not([contenteditable="false"]),[role="textbox"]:not(input)')) return null;
      const referenced=referencedLabel(scope);
      if (referenced==='' || localSearch(scope)) return null;
      const label=referenced ?? scope.getAttribute('aria-label')?.trim();
      if (label ? !/^search(?:\s|$)/i.test(label) : !scope.querySelector('[role="search"]')) return null;
    }
    return Array.from(scope.querySelectorAll(
      spotify ? 'input[data-testid="search-input"],input[role="searchbox"],input[type="search"]' :
      'input[aria-labelledby],input[data-testid="search-input"],input[data-uia="search-box-input"],input[name="search"],input[aria-label^="Search " i],input[placeholder^="Search " i],ytmusic-search-box input,ytm-searchbox input,input.searchbox-input,input[type="search"],input[role="searchbox"],[role="search"] input,input[name="search_query"],input[aria-label="Search" i],input[placeholder="Search" i]'
    )).find(el => !el.closest(postContext) && visible(el) && !el.disabled && !el.readOnly && el.getAttribute('aria-readonly')!=='true' && !messageInput(el) && searchLabel(el) &&
      ['text','search'].includes(el.type) && !el.closest('form:has(input[type="password"]),dialog:has(input[type="password"]),[role="dialog"]:has(input[type="password"])') &&
      !el.form?.querySelector('input[type="password"]') && !/username|password|one-time-code|cc-/i.test(el.autocomplete));
  };
  field=findField();
  if (!field) {
    if (dialogs().length) return false;
    const selector='button[aria-labelledby],button[aria-label="Search" i],button[aria-label="Open search" i],button[title="Search" i]' +
      ',button[data-uia="search-box-launcher"],button[data-testid="search-button"],a[href="/search"],a[href="/search/"],a[href="/explore/search/"]' + (music ? ',ytmusic-search-box #search-icon' : '');
    const trigger=Array.from(document.querySelectorAll(selector))
      .find(el=>{
        if (el.closest(postContext) || localSearch(el) || !visible(el) || el.disabled || el.closest('form,dialog,[role="dialog"]') || el.form) return false;
        const label=referencedLabel(el);
        if (label!==null && !/^(?:open )?search$/i.test(label)) return false;
        // Skip links that cannot safely navigate instead of letting them mask
        // a later provider search button. An overlay can leave a draft intact.
        if (el.tagName==='A' && (unsentDraft() || el.origin!==location.origin ||
            el.hasAttribute('download') || (el.target && el.target!=='_self'))) return false;
        return true;
      });
    if (!trigger) return false;
    // The provider may have opened a search panel whose field is still mounting.
    // An expanded toggle must not be pressed again to close it.
    if (trigger.getAttribute('aria-expanded')!=='true') {
      if (trigger.tagName==='A') searchDestination=trigger.href;
      trigger.click();
    }
    for (let i=0; i<12 && !field; i++) {
      await new Promise(resolve=>setTimeout(resolve,80));
      if (!allowedPage()) return false;
      field=findField();
    }
  }
  if (!field || !allowedPage()) return false;
  field.focus();
  if (document.activeElement!==field || !allowedPage() || field!==findField()) return false;
  if (music || youtube) document.addEventListener('focusout',blur,true);
  if (query) {
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set.call(field,query);
    field.dispatchEvent(new Event('input',{bubbles:true}));
    // Provider input handlers can synchronously dismiss the search or start another one.
    if (cancelled || window.__quietFeedSearchRequest !== requestID) return false;
  }
  opened=true;
} finally { if (!opened || !(music || youtube)) cleanup(); }
return true;