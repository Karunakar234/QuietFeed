// Read rendered video cards only when the viewer opens Up Next. No clicks or network calls.
const allowed = url => url.protocol === 'https:' && !url.username && !url.password &&
    !url.port && ['youtube.com', 'www.youtube.com', 'm.youtube.com'].includes(url.hostname);
const page = new URL(location.href);
if (!allowed(page) || !['/', '/watch', '/results', '/feed/subscriptions'].includes(page.pathname)) return [];
const clean = node => (node?.textContent || '').replace(/\s+/g, ' ').trim();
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
    const channel = clean(card.querySelector('#channel-name, a[href^="/@"], .yt-content-metadata-view-model__metadata-row:first-child .yt-core-attributed-string:first-child, .ytContentMetadataViewModelMetadataRow:first-child .ytCoreAttributedStringHost:first-child'));
    const time = clean(card.querySelector('ytd-thumbnail-overlay-time-status-renderer, ytm-thumbnail-overlay-time-status-renderer, .yt-badge-shape__text, .badge-shape-wiz__text'));
    seen.add(id);
    rows.push({id, title: title.slice(0, 180), channel: channel.slice(0, 80),
        duration: /^\d{1,3}:\d\d(:\d\d)?$/.test(time) ? time : ''});
    if (rows.length === 12) break;
}
return rows;
