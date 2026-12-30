// Executed only on request, in WebKit's isolated client world.
const page = new URL(location.href);
const ids = page.searchParams.getAll('v');
if (page.origin !== 'https://m.youtube.com' || page.username || page.password ||
    page.pathname !== '/watch' || ids.length !== 1 || ids[0] !== videoID ||
    !/^[\w-]{11}$/.test(videoID) || document.querySelector('input[type=password]')) return null;
const blocked = '[hidden],[inert],[aria-hidden="true"],[data-ad],form,[contenteditable],ytm-commentbox-renderer,ytm-comment-simplebox-renderer';
function visible(node) {
    if (!node || node.closest(blocked) || !node.getClientRects().length) return false;
    for (let n=node; n; n=n.parentElement) {
        const style=getComputedStyle(n);
        if (style.display==='none' || style.visibility!=='visible' || style.opacity==='0') return false;
    }
    return true;
}
const selector='ytm-comment-renderer,ytm-comment-view-model,ytd-comment-view-model,ytd-comment-renderer';
if (reveal) {
    const list=Array.from(document.querySelectorAll(selector)).find(visible);
    if (list) {
        list.scrollIntoView({block:'center',behavior:'instant'});
        return true;
    }
    // Only activate YouTube's explicit comments entry point, never a composer or reply.
    if (document.querySelector('dialog[open],[aria-modal=true]')) return false;
    const entries=Array.from(document.querySelectorAll('ytm-comments-entry-point-header-renderer,ytm-comments-entry-point-header-view-model')).filter(visible);
    if (entries.length!==1) return false;
    const entry=entries[0];
    if (entry.closest('a,button,form,[role=button]') || entry.querySelector('input,textarea,[contenteditable]')) return false;
    entry.scrollIntoView({block:'center',behavior:'instant'});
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
    const content=root.querySelector('#content-text,.comment-text,.ytCommentViewModelText,.yt-comment-view-model__text,[id="comment-content"]');
    if (!visible(content) || content.closest(selector)!==root) continue;
    if (content.querySelector('textarea,input,[contenteditable]')) continue;
    const copy=content.cloneNode(true);
    copy.querySelectorAll(blocked+',script,style').forEach(node=>node.remove());
    const text=clean(copy.textContent,1200);
    if (!text) continue;
    const authorNode=root.querySelector('#author-text,.comment-author-text,.ytCommentViewModelAuthorButton,.yt-comment-view-model__author-button');
    const author=visible(authorNode) ? clean(authorNode.textContent,80) : '';
    const anchor=author && (authorNode.closest('a[href]') || authorNode.querySelector('a[href]'));
    const path=authorPath(anchor);
    const key=JSON.stringify([author,path,text]);
    if (seen.has(key)) continue;
    seen.add(key);
    rows.push({author,path,text,times:timestamps(text)});
    if (rows.length===50) break;
}
return JSON.stringify(rows);
