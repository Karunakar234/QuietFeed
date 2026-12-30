// Read rendered video cards only when the viewer opens Up Next or Creators. No clicks or network calls.
const allowed = url => url.protocol === 'https:' && !url.username && !url.password &&
    !url.port && ['youtube.com', 'www.youtube.com', 'm.youtube.com'].includes(url.hostname);
const page = new URL(location.href);
const channelPath = url => {
    if (!allowed(url)) return '';
    let path;
    try { path = decodeURIComponent(url.pathname); } catch { return ''; }
    const match = path.match(/^\/(@[\p{L}\p{N}\p{M}_.-]{1,64}|channel\/UC[A-Za-z0-9_-]{22})(?:\/(?:videos|playlists|featured|streams|shorts))?\/?$/u);
    return match ? match[1] : '';
};
const current = channelPath(page);
if (!allowed(page) || (!current && !['/', '/watch', '/results', '/feed/subscriptions'].includes(page.pathname))) return [];
const clean = node => (node?.textContent || '').replace(/\s+/g, ' ').trim();
const discover = typeof creatorsOnly !== 'undefined' && creatorsOnly === true;
const creators = new Map();
const remember = (path, name) => {
    if (path && !creators.has(path)) creators.set(path, {path, name: (name || path).slice(0,80)});
};
const identify = root => {
    const links = new Map();
    for (const a of root.querySelectorAll('a[href]')) {
        if (a.closest('[hidden],[inert],[aria-hidden="true"],[data-ad]')) continue;
        let url;
        try { url = new URL(a.href); } catch { continue; }
        const path = channelPath(url);
        if (path && !links.get(path)) links.set(path,clean(a));
    }
    if (links.size !== 1) return '';
    const [[path,name]] = links;
    remember(path,name);
    return path;
};
if (discover) {
    if (current) remember(current,clean(document.querySelector('ytm-page-header-renderer h1, ytd-page-header-renderer h1, #channel-header #channel-name')));
    if (page.pathname === '/results') {
        for (const result of Array.from(document.querySelectorAll('ytm-channel-renderer,ytd-channel-renderer')).slice(0,12)) {
            if (result.getClientRects().length && !result.closest('[hidden],[inert],[aria-hidden="true"],[data-ad],ytd-ad-slot-renderer,ytm-ad-slot-renderer')) identify(result);
        }
    }
    if (page.pathname === '/watch') {
        const owner = document.querySelector('ytm-slim-owner-renderer, ytd-video-owner-renderer, #owner');
        if (owner && owner.getClientRects().length) identify(owner);
    }
}
const seen = new Set([page.searchParams.get('v')]);
const rows = [];
const cards = document.querySelectorAll('ytm-video-with-context-renderer, ytm-compact-video-renderer, ytm-media-item, ytm-video-renderer, ytd-video-renderer, ytd-compact-video-renderer, ytd-rich-grid-media, yt-lockup-view-model, .ytLockupViewModelHost');
// Start near the current scroll position, including cards immediately below the fold.
const start = Array.prototype.findIndex.call(cards, card => card.getBoundingClientRect().bottom > 0);
for (const card of Array.from(cards).slice(Math.max(0, start), Math.max(0, start) + 100)) {
    if (card.closest('[hidden],[inert],[aria-hidden="true"],[data-ad],ytd-ad-slot-renderer,ytm-ad-slot-renderer,ytd-promoted-video-renderer,ytm-promoted-video-renderer') ||
        !card.getClientRects().length || getComputedStyle(card).visibility !== 'visible') continue;
    const titleNode = card.querySelector('#video-title, .ytLockupMetadataViewModelTitle, .yt-lockup-metadata-view-model__title, .media-item-headline, .compact-media-item-headline, h3');
    const title = clean(titleNode);
    if (!title) continue;
    const anchor = titleNode.closest('a[href]') || titleNode.querySelector('a[href]') || card.querySelector('a[href*="/watch?"]');
    if (!anchor) continue;
    let url;
    try { url = new URL(anchor.href); } catch { continue; }
    const id = url.searchParams.get('v');
    if (!allowed(url) || url.pathname !== '/watch' || url.searchParams.getAll('v').length !== 1 ||
        !/^[a-zA-Z0-9_-]{11}$/.test(id) || seen.has(id)) continue;
    const creator = identify(card);
    const channel = clean(card.querySelector('#channel-name, a[href^="/@"], .yt-content-metadata-view-model__metadata-row:first-child .yt-core-attributed-string:first-child, .ytContentMetadataViewModelMetadataRow:first-child .ytCoreAttributedStringHost:first-child'));
    const time = clean(card.querySelector('ytd-thumbnail-overlay-time-status-renderer, ytm-thumbnail-overlay-time-status-renderer, .yt-badge-shape__text, .badge-shape-wiz__text'));
    seen.add(id);
    rows.push({id, ...(creator ? {creator} : {}), title: title.slice(0, 180), channel: channel.slice(0, 80),
        duration: /^\d{1,3}:\d\d(:\d\d)?$/.test(time) ? time : ''});
    if (rows.length === 12) break;
}
return discover ? Array.from(creators.values()) : rows;
