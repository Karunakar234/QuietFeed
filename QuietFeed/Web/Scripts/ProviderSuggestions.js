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
const header = music ? 'ytmusic-search-box input' : 'ytm-searchbox input,ytm-mobile-topbar-renderer input[name="search"],input[name="search_query"]';
const findField = () => {
  const fields = Array.from(document.querySelectorAll(header)).filter(el =>
    !el.disabled && !el.readOnly && ['text', 'search'].includes(el.type) && !localSearch(el) && searchLabel(el) &&
    !el.closest('article,[role="article"],[role="feed"]'));
  return fields.length === 1 ? fields[0] : null;
};

let field = findField();
if (!field) {
  // m.youtube.com mounts the search box only after its header search button.
  // Press it once; QuietFeed's native panel covers the provider overlay.
  const launchers = Array.from(document.querySelectorAll(music
    ? 'ytmusic-search-box #search-icon,ytmusic-nav-bar button[aria-label="Search" i]'
    : 'ytm-mobile-topbar-renderer button[aria-label="Search" i],ytm-mobile-topbar-renderer button[aria-label="Search YouTube" i]'));
  if (launchers.length !== 1 || unsentDraft()) return {status: 'unavailable', items: []};
  launchers[0].click();
  window.__quietFeedSuggestOpened = true;
  for (let i = 0; i < 15 && !field; i++) {
    await new Promise(resolve => setTimeout(resolve, 80));
    if (!current()) return {status: 'stale', items: []};
    field = findField();
  }
  if (!field) return {status: 'unavailable', items: []};
}

// Provider suggestion rows. Role-based markup first, then the provider's
// element names. Each row reports whether the provider marks it as account
// search history (a remove control or a history icon).
const rowSelector = music
  ? 'ytmusic-search-suggestions-section ytmusic-search-suggestion,ytmusic-search-box [role="listbox"] [role="option"]'
  : 'ytm-search [role="listbox"] [role="option"],ytm-searchbox [role="listbox"] [role="option"],ytm-search ytm-search-suggestion,ytm-search .search-suggestion,ytm-search .searchbox-dropdown-item';
const seen = new Set();
const read = () => {
  const items = [];
  seen.clear();
  for (const row of document.querySelectorAll(rowSelector)) {
    if (row.closest('[hidden],[aria-hidden="true"]')) continue;
    const textNode = row.querySelector(music ? '.text,yt-formatted-string' : '.search-suggestion-text,.text,[class*="suggestion-text"]') || row;
    const text = (textNode.innerText || textNode.textContent || '').replace(/\s+/g, ' ').trim();
    if (!text || text.length > 200 || seen.has(text.toLocaleLowerCase())) continue;
    seen.add(text.toLocaleLowerCase());
    const history = !!row.querySelector('[aria-label^="Remove" i],[aria-label^="Delete" i],.remove-icon,[icon*="history" i],[class*="history" i]');
    items.push({text, history});
    if (items.length >= 12) break;
  }
  return items;
};
const snapshot = () => read().map(item => item.text).join('\n');

const before = snapshot();
const setValue = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
if (field.value !== query) {
  setValue.call(field, query);
  field.dispatchEvent(new Event('input', {bubbles: true}));
}
// Wait for the provider to replace its list for this query. An unchanged list
// is still valid after the deadline (the same suggestions can apply).
let latest = [];
for (let i = 0; i < 20; i++) {
  await new Promise(resolve => setTimeout(resolve, 90));
  if (!current() || field.value !== query) return {status: 'stale', items: []};
  latest = read();
  if (latest.length && (snapshot() !== before || i >= 6)) break;
}
if (!current()) return {status: 'stale', items: []};
return {status: latest.length ? 'live' : 'empty', items: latest};
