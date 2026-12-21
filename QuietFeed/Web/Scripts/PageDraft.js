// A single-line composer may retain search attributes after the provider reuses it.
// Match explicit message semantics before reading any single-line field value.
function messageInput(el) {
  if (el.type !== 'text' && el.type !== 'search') return false;
  const action = /^(?:(write|send|add|type|enter|compose|start)\s+(?:(?:a|an|your)\s+)?)?(?:message|reply|comment)\b/i;
  // A search field may be labeled "Message search". Require a composer
  // prompt or a bare composer label (optionally ending in an ellipsis)
  // before overriding explicit search semantics.
  const composer = label => {
    const match = action.exec(label);
    return !!match && (el.type === 'text' || !!match[1] || /^[\s.…]*$/.test(label.slice(match[0].length)));
  };
  const ids = el.getAttribute('aria-labelledby')?.trim();
  if (ids && composer(ids.split(/\s+/).map(id => document.getElementById(id)?.textContent || '').join(' ').trim())) return true;
  return composer((el.getAttribute('aria-label') || '').trim()) ||
    composer(el.placeholder.trim()) || (el.type === 'text' && /^(message|reply|comment)$/i.test(el.name));
}

// Leaving the page discards a half-written post, reply or message on these sites.
const unsentDraft = (emptyPrompt = null, additionalMessageInput = null) => Array.from(document.querySelectorAll(
  'input:not([type]),input[type="text"],input[type="search"],textarea,[contenteditable]:not([contenteditable="false"]),[role="textbox"]:not(input)'
)).some(el => {
  if (el === emptyPrompt) return false;
  if (el.matches('input') && !messageInput(el) && !additionalMessageInput?.(el)) return false;
  if (el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[aria-readonly="true"]') ||
      el.disabled || el.readOnly) return false;
  const text=(el.matches('textarea,input') ? el.value : el.textContent) || '';
  if (!text.replace(/[\s\u200b-\u200d\ufeff]/g,'')) return false;
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  if (!(rect.width>0 && rect.height>0 && style.visibility==='visible' && style.display!=='none')) return false;
  // Providers can retain a dismissed composer in a fully transparent wrapper.
  // Match the shared visible-control boundary without reading or clearing its draft.
  for (let node=el.parentElement; node; node=node.parentElement) {
    const outer=getComputedStyle(node);
    if (outer.display==='none' || outer.visibility==='hidden' ||
        outer.visibility==='collapse' || outer.opacity==='0') return false;
  }
  return true;
});

// Read-only search scope and selector rules shared by the active handoff and
// passive page check. No input values, focus or provider actions are needed.
function providerSearchScope(expectedHost) {
  const spotify=expectedHost==='open.spotify.com', music=expectedHost==='music.youtube.com';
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
  const fieldSelector=spotify ? 'input[data-testid="search-input"],input[role="searchbox"],input[type="search"]' :
      'input[aria-labelledby],input[data-testid="search-input"],input[data-uia="search-box-input"],input[name="search"],input[aria-label^="Search " i],input[placeholder^="Search " i],ytmusic-search-box input,ytm-searchbox input,input.searchbox-input,input[type="search"],input[role="searchbox"],[role="search"] input,input[name="search_query"],input[aria-label="Search" i],input[placeholder="Search" i]';
  const launcherSelector='button[aria-labelledby],button[aria-label="Search" i],button[aria-label="Open search" i],button[title="Search" i]' +
      ',button[data-uia="search-box-launcher"],button[data-testid="search-button"],a[href="/search"],a[href="/search/"],a[href="/explore/search/"]' + (music ? ',ytmusic-search-box #search-icon' : '');
  return {referencedLabel,localSearch,searchLabel,fieldSelector,launcherSelector};
}

