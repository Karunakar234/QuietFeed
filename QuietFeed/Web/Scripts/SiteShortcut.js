// These standalone bridges share the restricted-page contract in search-media-bridge.test.js.
function shownModal() {
  // Sites may hide a dismissed dialog instead of removing it.
  const mini = document.documentElement.classList.contains('quietfeed-mini-player');
  return Array.from(document.querySelectorAll('dialog[open],[aria-modal="true"]')).some(m => {
    if (m.closest('[hidden],[inert],[aria-hidden="true"]')) return false;
    if (getComputedStyle(m).visibility === 'hidden' &&
        // Mini mode hides the page with visibility too, so there it only closes a dialog
        // that was already hidden, and unchanged, when mini mode began.
        (!mini || window.__quietFeedMiniClosedModals?.get(m) === m.className + '|' + (m.getAttribute('style') || ''))) return false;
    for (let n = m; n; n = n.parentElement) {
      const style = getComputedStyle(n);
      // A faded-out sheet that no longer takes taps is closed; one fading in still takes them.
      if (style.display === 'none' || (style.opacity === '0' && style.pointerEvents === 'none')) return false;
    }
    // A drawer moved fully offscreen is closed; a zero-size wrapper is not.
    const r = m.getBoundingClientRect();
    if ((r.width > 0 && (r.right <= 0 || r.left >= innerWidth)) ||
        (r.height > 0 && (r.bottom <= 0 || r.top >= innerHeight))) return false;
    return true;
  });
}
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
// A closed panel may stay in the page with display:none, or faded out and untappable,
// on it or an ancestor.
const displayed = el => {
  for (let n = el; n; n = n.parentElement) {
    const style = getComputedStyle(n);
    if (style.display === 'none' || (style.opacity === '0' && style.pointerEvents === 'none')) return false;
  }
  return true;
};
const blockingDialog = () => Array.from(document.querySelectorAll('[role="dialog"],[role="alertdialog"]')).some(dialog => {
  if (dialog.closest('[hidden],[inert],[aria-hidden="true"]') || !displayed(dialog) ||
      (social && !dialog.querySelector('textarea,[contenteditable]:not([contenteditable="false"]),[role="textbox"]'))) return false;
  const rect=dialog.getBoundingClientRect(), style=getComputedStyle(dialog);
  return rect.width>0 && rect.height>0 && style.visibility==='visible' && style.opacity!=='0' &&
    rect.right>0 && rect.left<innerWidth && rect.bottom>0 && rect.top<innerHeight;
});
// Leaving the page discards a half-written post, reply or message on these sites.
const unsentDraft = () => Array.from(document.querySelectorAll(
  'textarea,[contenteditable]:not([contenteditable="false"]),[role="textbox"]:not(input)'
)).some(el => {
  if (el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[aria-readonly="true"]') ||
      el.disabled || el.readOnly) return false;
  const text=(el.matches('textarea') ? el.value : el.textContent) || '';
  if (!text.replace(/[\s\u200b-\u200d\ufeff]/g,'')) return false;
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  return rect.width>0 && rect.height>0 && style.visibility==='visible' && style.display!=='none';
});
if (location.origin !== 'https://' + expectedHost || restrictedPage() || blockingDialog() ||
    (social && unsentDraft()) ||
    shownModal()) {
  delete window.__quietFeedShortcuts;
  return [];
}
const previous=window.__quietFeedShortcuts;
if (selection && (previous?.id!==requestID || previous.url!==location.href)) return [];
const definitions = social ? [
  ['Messages', ['messages','messaging','inbox','direct messages','chat']],
  ['Notifications', ['notifications','alerts','activity']],
  ['Saved', ['saved','saved posts','saved items','bookmarks']],
  ['Following', ['following','subscriptions']]
] : [
  ['Continue Watching', ['continue watching','resume watching','keep watching']],
  ['Watchlist', ['my list','watchlist','my watchlist','my stuff','my queue']],
  ['Skip Intro', ['skip intro','skip opening']],
  ['Skip Recap', ['skip recap']],
  ['Next Episode', ['next episode','play next episode']],
  ['Episodes', ['episodes','episodes & more','seasons and episodes','episodes and more']],
  ['Audio & Subtitles', ['audio & subtitles','audio and subtitles','subtitles and audio','subtitles & audio','audio & captions','subtitles','closed captions']],
  ['Live TV', ['live tv','live channels','tv guide','channel guide']]
];
// A toolbar can survive multiple episodes at the same page URL. Bind a tap to
// the containing player and its media, without retaining either DOM node.
const playerSelector='[data-uia="player"],[data-testid="player"],[data-testid="video-player"],.watch-video,.video-player,.atvwebplayersdk-player-container';
const interruption='.ad-showing,.ad-interrupting';
const preview='[data-preview="true"],[data-testid="preview"]';
function rememberPlayer(root,video) {
  const owner=new WeakRef(root);
  const element=video && new WeakRef(video);
  const source=video?.currentSrc;
  return (current,media)=>owner.deref()===current &&
    (element ? element.deref()===media && source===media?.currentSrc : !media);
}
const targets = new Map();
for (const el of document.querySelectorAll('a[href],button,[role="tab"],[role="link"],h1,h2,h3,[role="heading"]')) {
  if (el.closest('[role="log"],form,article,[role="article"],dialog,[role="dialog"],[hidden],[inert],[aria-hidden="true"],[disabled],[aria-disabled="true"]') || el.form) continue;
  if (social && el.closest('[role="feed"],[contenteditable]:not([contenteditable="false"]),[role="textbox"]')) continue;
  const heading=el.matches('h1,h2,h3,[role="heading"]');
  // A referenced name takes precedence over stale inline labels.
  const ids=el.getAttribute('aria-labelledby')?.trim();
  const referenced=ids?.split(/\s+/)
    .map(id=>document.getElementById(id)?.textContent).join(' ').trim();
  if (ids && !referenced) continue;
  const label=(referenced || el.getAttribute('aria-label') || el.title || el.textContent || '').trim().replace(/\s+/g,' ').toLowerCase();
  const item=definitions.find(([,aliases])=>aliases.includes(label));
  if (!item || targets.has(item[0])) continue;
  const playback=['Skip Intro','Skip Recap','Next Episode','Audio & Subtitles'].includes(item[0]);
  let player=null, video=null;
  if (playback) {
    player=el.closest(playerSelector) || el.closest('[role="toolbar"]');
    if (heading || !player || el.closest(preview) || el.closest(interruption)) continue;
    const videos=Array.from(player.querySelectorAll('video')).filter(v=>
      !v.closest(preview+', [hidden],[inert],[aria-hidden="true"]') && displayed(v));
    // Preserve controls-only toolbars, but do not guess between multiple videos.
    if (videos.length>1 || (!videos.length && player.querySelector('video'))) continue;
    video=videos[0] || null;
    if (video?.closest(interruption)) continue;
  }
  if (!heading) {
    if (el.matches('a')) {
      if (!el.getAttribute("href") || el.origin!==location.origin || el.target && el.target!=='_self' || el.hasAttribute('download')) continue;
    } else if (item[0]==='Following' && !el.matches('[role="tab"]')) continue;
    else if (!playback && !el.matches('[role="tab"]') &&
               !el.closest('header,nav,[role="navigation"],[role="toolbar"]') &&
               !el.hasAttribute('aria-haspopup') && !el.hasAttribute('aria-expanded')) continue;
    if (el.hasAttribute('aria-pressed') || el.matches('[aria-checked],[role="switch"],[role="checkbox"],[role="radio"],[role="menuitemcheckbox"],[role="menuitemradio"]')) continue;
  }
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  if (!rect.width || !rect.height || style.visibility!=='visible' || style.display==='none' || style.opacity==='0') continue;
  if (playback && (rect.bottom<=0 || rect.right<=0 || rect.top>=innerHeight || rect.left>=innerWidth)) continue;
  targets.set(item[0],{el,heading,player,video});
}
if (!selection) {
  window.__quietFeedShortcuts={id:requestID,url:location.href,items:new Map(
    Array.from(targets, ([key,{el,player,video}])=>[key,{
      ref:new WeakRef(el),href:el.href,
      matchesPlayer:player ? rememberPlayer(player,video) : null
    }]))};
  return Array.from(targets.keys());
}
delete window.__quietFeedShortcuts;
const original=previous.items.get(selection);
const target=targets.get(selection);
if (!target || original?.ref.deref()!==target.el || original.href!==target.el.href) return [];
if (original.matchesPlayer && !original.matchesPlayer(target.player,target.video)) return [];
if (target.heading) target.el.scrollIntoView({block:'center',behavior:'instant'});
else target.el.click();
return [selection];