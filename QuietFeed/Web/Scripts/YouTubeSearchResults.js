// Read the rendered search list on demand. No provider clicks, navigation or network access.
const page = new URL(location.href);
const allowed = u => !u.username && !u.password &&
    ['https://m.youtube.com','https://www.youtube.com','https://youtube.com'].includes(u.origin);
if (!allowed(page) || page.pathname !== '/results' || page.searchParams.getAll('search_query').length !== 1 ||
    !page.searchParams.get('search_query').trim() || document.querySelector('input[type=password],dialog[open],[aria-modal=true]')) return [];
const clean = node => (node?.textContent || '').replace(/\s+/g,' ').trim();
const rows = [], seen = new Set();
const roots = 'ytm-video-with-context-renderer, ytm-media-item, ytm-video-renderer, ytd-video-renderer, ' +
    'ytm-channel-renderer, ytd-channel-renderer, ytm-playlist-renderer, ytd-playlist-renderer, ' +
    'yt-lockup-view-model, .ytLockupViewModelHost, ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2';
const blocked = '[hidden],[inert],[aria-hidden=true],[data-ad],ytm-ad-slot-renderer,ytd-ad-slot-renderer,' +
    'ytm-promoted-video-renderer,ytd-promoted-video-renderer,ytm-promoted-sparkles-web-renderer';
const ageOf = card => {
    const date = card.querySelector('time[datetime]')?.getAttribute('datetime');
    if (date && /^\d{4}-\d\d-\d\d(T|$)/.test(date)) {
        const days = (Date.now()-Date.parse(date))/86400000;
        if (Number.isFinite(days) && days>=0) return Math.floor(days);
    }
    const nodes = card.querySelectorAll('#metadata-line, .video-metadata, .compact-media-item-stats, .media-item-byline, ' +
        '.yt-content-metadata-view-model__metadata-row, .ytContentMetadataViewModelMetadataRow, time');
    for (const node of nodes) {
        const match = clean(node).match(/\b(\d{1,4}|a|an|one) (second|minute|hour|day|week|month|year)s? ago\b/i);
        if (match) {
            const scale = {second:1/86400, minute:1/1440, hour:1/24, day:1, week:7, month:30, year:365};
            return Math.floor((Number(match[1]) || 1)*scale[match[2].toLowerCase()]);
        }
    }
    return null;
};
const cards = Array.from(document.querySelectorAll(roots));
// Allow later results to be reached after scrolling long pages.
const start = cards.length > 100 ? Math.max(0, cards.findIndex(card => card.getBoundingClientRect().bottom > 0)) : 0;
for (const card of cards.slice(start,start+300)) {
    if (card.closest(blocked) || !card.getClientRects().length || getComputedStyle(card).visibility!=='visible') continue;
    const channel = card.matches('ytm-channel-renderer,ytd-channel-renderer');
    const heading = card.querySelector('#video-title, .ytLockupMetadataViewModelTitle, .yt-lockup-metadata-view-model__title, ' +
        '.media-item-headline, .compact-media-item-headline, .channel-renderer-title, h3, h4') ||
        (channel ? card.querySelector('#channel-title,#channel-name') : null);
    const anchor = heading?.closest('a[href]') || heading?.querySelector('a[href]') ||
        card.querySelector(channel ? 'a[href]' : 'a[href*="/watch?"],a[href*="/shorts/"],a[href*="/playlist?"]');
    if (!anchor || anchor.closest(blocked) || (heading && heading.closest(blocked))) continue;
    const title = clean(heading) || anchor.getAttribute('title')?.trim() || clean(anchor);
    if (!title) continue;
    let url;
    try { url=new URL(anchor.href); } catch { continue; }
    if (!allowed(url)) continue;
    let kind, key;
    if (url.pathname==='/watch' && url.searchParams.getAll('v').length===1) {
        key=url.searchParams.get('v');
        kind='video';
    } else if (url.pathname.startsWith('/shorts/') && includeShorts) {
        key=url.pathname.slice(8);
        kind='short';
    } else if (url.pathname==='/playlist' && url.searchParams.getAll('list').length===1) {
        key=url.searchParams.get('list');
        if (!/^[\w-]{2,128}$/.test(key)) continue;
        kind='playlist';
    } else if (channel) {
        try { key=decodeURIComponent(url.pathname.slice(1)).replace(/\/$/,''); } catch { continue; }
        if (!/^(@[\p{L}\p{N}\p{M}_.-]{1,64}|channel\/UC[\w-]{22})$/u.test(key)) continue;
        kind='channel';
    } else continue;
    const timed = kind==='video' || kind==='short';
    if (timed && !/^[\w-]{11}$/.test(key)) continue;
    const id=kind+':'+key;
    if (seen.has(id)) continue;
    seen.add(id);
    const badge=clean(card.querySelector('ytm-thumbnail-overlay-time-status-renderer,ytd-thumbnail-overlay-time-status-renderer,.yt-badge-shape__text,.badge-shape-wiz__text'));
    const live = kind==='video' && (/^live( now)?$/i.test(badge) || !!card.querySelector('[overlay-style="LIVE"],.badge-style-type-live-now'));
    const clock = timed && !live && /^(?:\d{1,3}:)?\d{1,2}:[0-5]\d$/.test(badge) ? badge.split(':').map(Number) : [];
    const seconds = clock.length && (clock.length===2 || clock[1]<60) ? clock.reduce((n,v)=>60*n+v,0) : null;
    const creator=clean(card.querySelector('#channel-name,a[href^="/@"],a[href^="/channel/"]'));
    rows.push({kind:live?'live':kind,key,title:title.slice(0,180),creator:channel?'':creator.slice(0,80),
        seconds,days:timed && !live ? ageOf(card) : null});
    if (rows.length===100) break;
}
return rows;
