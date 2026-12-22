// Live provider search suggestions for YouTube and YouTube Music (QF-244).
// Types the query into the provider's own search box inside the signed-in page,
// lets the provider fetch and render its personalized suggestions, then returns
// the rendered text only. Nothing is submitted, stored or sent anywhere else.
// Arguments: expectedHost, query, requestID. Composed after PageDraft.js.
const music = expectedHost === 'music.youtube.com', youtube = expectedHost === 'm.youtube.com';
if (!(music || youtube) || location.origin !== 'https://' + expectedHost) return {status: 'unsupported', items: []};
const sensitive = /(?:^|\/)(?:login|signin|sign-in|auth|oauth|oauth2|authorize|password|account|accounts|billing|purchase|payment|checkout)(?:\/|$)/i;
try { if (sensitive.test(decodeURIComponent(location.pathname))) return {status: 'restricted', items: []}; }
catch { return {status: 'restricted', items: []}; }
if (document.querySelector('input[type="password"]')) return {status: 'restricted', items: []};

window.__quietFeedSuggestRequest = requestID;
const current = () => window.__quietFeedSuggestRequest === requestID && location.origin === 'https://' + expectedHost;
const {localSearch, searchLabel} = providerSearchScope(expectedHost);
// Only the provider's global header search box. The header may be hidden by the
// QuietFeed skin, so visibility is not required; local and post searches are.
// Live markup checked 2026-12-21: m.youtube.com uses yt-searchbox (older pages
// used ytm-searchbox); YouTube Music uses ytmusic-search-box.
const header = music ? 'ytmusic-search-box input#input,ytmusic-search-box input[role="combobox"]'
  : 'yt-searchbox input[name="search_query"],ytm-searchbox input[name="search"],ytm-searchbox input[name="search_query"]';
const findField = () => {
  const fields = Array.from(new Set(document.querySelectorAll(header))).filter(el =>
    !el.disabled && !el.readOnly && ['text', 'search'].includes(el.type) && !localSearch(el) && searchLabel(el) &&
    !el.closest('article,[role="article"],[role="feed"]'));
  return fields.length === 1 ? fields[0] : null;
};
// The provider fetches suggestions only while its search box is open.
const isOpen = () => music ? !!document.querySelector('ytmusic-search-box[opened]')
  : !!document.querySelector('ytm-mobile-topbar-renderer [data-mode="searching"]');
const launcherSelector = music
  ? 'ytmusic-search-box button[aria-label="Initiate search" i]'
  : 'ytm-mobile-topbar-renderer button.topbar-button-search-button,ytm-mobile-topbar-renderer button[aria-label="Search YouTube" i]:not(yt-searchbox *)';

// QuietFeed's skin hides m.youtube.com's header with display:none, and
// yt-searchbox renders no suggestions while it is not laid out (checked live
// 2026-12-21). Keep it laid out but invisible and untouchable while the native
// panel is open; cancelProviderSuggestions removes this style.
if (youtube && !document.getElementById('quietfeed-suggest-header')) {
  const keep = document.createElement('style');
  keep.id = 'quietfeed-suggest-header';
  keep.textContent = 'html body ytm-mobile-topbar-renderer { display:block !important; position:fixed !important; top:0 !important; left:0 !important; width:100% !important; opacity:0 !important; pointer-events:none !important; clip-path:inset(50%) !important; }';
  document.head.appendChild(keep);
}

let field = findField();
if (!field || !isOpen()) {
  // Press the provider's own header Search button once; QuietFeed's native
  // panel sits above the provider overlay while suggestions load.
  const launchers = Array.from(new Set(document.querySelectorAll(launcherSelector)));
  if (launchers.length !== 1 || unsentDraft()) {
    if (!field) return {status: 'unavailable', items: []};
  } else {
    launchers[0].click();
    window.__quietFeedSuggestOpened = true;
    for (let i = 0; i < 15 && !(field && isOpen()); i++) {
      await new Promise(resolve => setTimeout(resolve, 80));
      if (!current()) return {status: 'stale', items: []};
      field = findField();
    }
    if (!field) return {status: 'unavailable', items: []};
  }
}
if (!current() || !field?.isConnected || findField() !== field || !isOpen()) return {status: 'unavailable', items: []};

// Provider suggestion rows are role=option entries in the box's listbox. The
// provider's own accessible name (aria-label/title) is the cleanest text; the
// row container reports whether the provider marks it as account history.
const rowSelector = music
  ? 'ytmusic-search-box [role="listbox"] [role="option"]'
  : 'yt-searchbox [role="listbox"] [role="option"],ytm-searchbox [role="listbox"] [role="option"]';
const seen = new Set();
const read = () => {
  const items = [];
  seen.clear();
  for (const row of document.querySelectorAll(rowSelector)) {
    if (row.closest('[hidden],[aria-hidden="true"]')) continue;
    const titled = music ? row.querySelector('yt-formatted-string[title]') : null;
    const raw = row.getAttribute('aria-label') || titled?.getAttribute('title') || row.innerText || row.textContent || '';
    const text = raw.replace(/\s+/g, ' ').trim();
    if (!text || text.length > 200 || seen.has(text.toLocaleLowerCase())) continue;
    seen.add(text.toLocaleLowerCase());
    const container = row.closest('ytmusic-search-suggestion,.ytSuggestionComponentSuggestion') || row;
    const history = !!container.querySelector('[aria-label^="Remove" i],[aria-label^="Delete" i],.remove-icon,[icon*="history" i],[class*="RemoveButton"]');
    items.push({text, history});
    if (items.length >= 12) break;
  }
  return items;
};
const snapshot = items => items.map(item => item.text).join('\n');

const before = snapshot(read());
const changedQuery = field.value !== query;
const beforeRows = Array.from(document.querySelectorAll(rowSelector));
const rowsReplaced = () => {
  const rows = Array.from(document.querySelectorAll(rowSelector));
  return rows.length > 0 && rows.every(row => !beforeRows.includes(row));
};
const setValue = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
if (field.value !== query) {
  setValue.call(field, query);
  field.dispatchEvent(new Event('input', {bubbles: true}));
}
// Do not attribute an unchanged list to a newly typed query. Identical
// suggestions are acceptable when the provider replaces its rows or the field already held this query.
let latest = [];
for (let i = 0; i < 20; i++) {
  await new Promise(resolve => setTimeout(resolve, 90));
  if (!current() || !field.isConnected || findField() !== field || !isOpen() || field.value !== query) return {status: 'stale', items: []};
  latest = read();
  if (latest.length && (!changedQuery || snapshot(latest) !== before || rowsReplaced())) break;
}
if (!current()) return {status: 'stale', items: []};
if (changedQuery && latest.length && snapshot(latest) === before && !rowsReplaced()) return {status: 'empty', items: []};
return {status: latest.length ? 'live' : 'empty', items: latest};
