// Executed only on request, in WebKit's isolated client world.
const page = new URL(location.href);
const ids = page.searchParams.getAll('v');
if (page.origin !== 'https://m.youtube.com' || page.username || page.password ||
    page.pathname !== '/watch' || ids.length !== 1 || ids[0] !== videoID ||
    !/^[\w-]{11}$/.test(videoID) || document.querySelector('input[type=password]')) return null;
const blocked = '[hidden],[inert],[aria-hidden="true"],[data-ad],form,[contenteditable],ytm-commentbox-renderer,ytm-comment-simplebox-renderer';
function rendered(node) {
    if (!node.getClientRects().length) return false;
    for (let n=node; n; n=n.parentElement) {
        const style=getComputedStyle(n);
        if (style.display==='none' || style.visibility!=='visible' || style.opacity==='0') return false;
    }
    return true;
}
function visible(node) {
    return !!node && !node.closest(blocked) && rendered(node);
}
// YouTube's 2026 mobile comment renderer hides its own text and author line from VoiceOver,
// because the row's button carries the label (seen in Simulator). Only that node may be aria-hidden.
const ownHidden='.YtmCommentRendererText,.YtmCommentRendererTitle';
function visibleText(node) {
    if (!node) return false;
    if (node.matches(ownHidden) && node.getAttribute('aria-hidden')==='true') {
        return !!node.parentElement && !node.parentElement.closest(blocked) && rendered(node);
    }
    return visible(node);
}
const selector='ytm-comment-renderer,ytm-comment-view-model,ytd-comment-view-model,ytd-comment-renderer';
// A watch-page preview can reuse the same renderer as a full comment. Treat
// those previews as entry points only, even if a carousel is currently visible.
const preview='comments-entry-point-teaser-view-model,ytm-comments-entry-point-header-renderer,ytm-comments-entry-point-header-view-model';
const contentSelector='#content-text,.comment-text,.ytCommentViewModelText,.yt-comment-view-model__text,[id="comment-content"],.YtmCommentRendererText';
function loadedText(root) {
    if (root.closest(preview)) return '';
    const content=root.querySelector(contentSelector);
    if (!visibleText(content) || content.closest(selector)!==root ||
        content.querySelector('textarea,input,[contenteditable]')) return '';
    const copy=content.cloneNode(true);
    copy.querySelectorAll(blocked+',script,style').forEach(node=>node.remove());
    return copy.textContent.trim();
}
const disabledEntry='[disabled],[aria-disabled="true" i]';
function commentEntry() {
    if (location.href!==page.href || document.querySelector('input[type=password]')) return null;
    // Only activate YouTube's explicit comments entry point, never a composer or reply.
    // YouTube keeps empty bottom-sheet dialogs hidden in the page (seen in Simulator: two
    // aria-hidden bottom-sheet-container[aria-modal=true]), so only a visible dialog blocks.
    if (Array.from(document.querySelectorAll('dialog[open],[aria-modal=true]')).some(visible)) return null;
    // The 2026 watch page shows comments as a carousel host with role=button that holds the
    // comments teaser (yt-video-metadata-carousel-view-model > … > comments-entry-point-teaser-view-model).
    // It is matched by that structure, not by its label.
    const carousels=Array.from(document.querySelectorAll('yt-video-metadata-carousel-view-model[role=button]'))
        .filter(host=>host.querySelector('comments-entry-point-teaser-view-model'));
    const entries=Array.from(document.querySelectorAll('ytm-comments-entry-point-header-renderer,ytm-comments-entry-point-header-view-model'))
        .concat(carousels).filter(visible);
    if (entries.length!==1) return null;
    const entry=entries[0];
    const outer=entry.parentElement && entry.parentElement.closest('a,button,form,[role=button]');
    if (outer || (!carousels.includes(entry) && entry.matches('[role=button]')) ||
        entry.querySelector('input,textarea,[contenteditable],form')) return null;
    return entry;
}
function availableEntry() {
    const entry=commentEntry();
    return entry && !entry.closest(disabledEntry+',[aria-busy="true" i]') ? entry : null;
}
if (reveal) {
    const list=Array.from(document.querySelectorAll(selector)).slice(0,160).find(loadedText);
    if (list) {
        list.scrollIntoView({block:'center',behavior:'instant'});
        return true;
    }
    const entry=availableEntry();
    if (!entry) return false;
    entry.scrollIntoView({block:'center',behavior:'instant'});
    if (availableEntry()!==entry) return false;
    entry.click();
    return true;
}
const clean=(text,limit)=>String(text||'').replace(/\s+/g,' ').trim().slice(0,limit).replace(/[\uD800-\uDBFF]$/,'');
function authorPath(anchor) {
    if (!anchor) return '';
    try {
        const url=new URL(anchor.href);
        if (!['https://m.youtube.com','https://www.youtube.com','https://youtube.com'].includes(url.origin) ||
            url.username || url.password) return '';
        const path=decodeURIComponent(url.pathname.slice(1)).replace(/\/$/,'');
        return /^(?:@[\p{L}\p{N}\p{M}_.-]{1,64}|channel\/UC[\w-]{22})$/u.test(path) ? path : '';
    } catch { return ''; }
}
function timestamps(text) {
    const times=new Set();
    for (const m of text.matchAll(/(?:^|[^\d:])(?:(\d{1,2}):)?(\d{1,3}):([0-5]\d)(?![\d:])/g)) {
        if (m[1] && (m[2].length!==2 || +m[2]>=60)) continue;
        times.add(Number(m[1]||0)*3600 + Number(m[2])*60 + Number(m[3]));
        if (times.size===8) break;
    }
    return Array.from(times);
}
const seen=new Set(), rows=[];
for (const root of Array.from(document.querySelectorAll(selector)).slice(0,160)) {
    const text=clean(loadedText(root),1200);
    if (!text) continue;
    const authorNode=root.querySelector('#author-text,.comment-author-text,.ytCommentViewModelAuthorButton,.yt-comment-view-model__author-button,.YtmCommentRendererTitle');
    const author=visibleText(authorNode) && authorNode.closest(selector)===root ? clean(authorNode.textContent,80) : '';
    // The 2026 renderer links the channel from the avatar beside the author line.
    const anchor=author && (authorNode.closest('a[href]') || authorNode.querySelector('a[href]') ||
        Array.from(root.querySelectorAll('a.YtmCommentRendererIconContainer[href]')).find(a=>a.closest(selector)===root));
    const path=authorPath(anchor);
    const key=JSON.stringify([author,path,text]);
    if (seen.has(key)) continue;
    seen.add(key);
    rows.push({author,path,text,times:timestamps(text)});
    if (rows.length===50) break;
}
// A missing teaser can still be loading. Only report explicit unavailability.
if (!rows.length && commentEntry()?.closest(disabledEntry)) return JSON.stringify({disabled:true});
return JSON.stringify(rows);
