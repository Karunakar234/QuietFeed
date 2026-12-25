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
// A retained control with a fully transparent ancestor cannot be a visible shortcut.
// Dialog obstruction remains a separate, conservative check.
const displayed = el => {
  for (let n = el; n; n = n.parentElement) {
    const style = getComputedStyle(n);
    if (style.display === 'none' || style.opacity === '0') return false;
  }
  return true;
};
const blockingDialog = () =>
  Array.from(document.querySelectorAll('[role="dialog"],[role="alertdialog"]')).some(shownDialog);
// A call dispatched for a different origin cannot retire this document's menu.
if (location.origin !== 'https://' + expectedHost) return [];
const previous=window.__quietFeedShortcuts;
// Reject stale taps before any guard that could clear the current menu.
if (selection && (!previous || previous.id!==requestID)) return [];
if (restrictedPage() || blockingDialog() ||
    (social && unsentDraft()) ||
    shownModal()) {
  delete window.__quietFeedShortcuts;
  return [];
}
if (selection) {
  // A matching request is single-use, even if the page later returns to the same URL.
  delete window.__quietFeedShortcuts;
  if (previous.url!==location.href) return [];
}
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
// A chat draft can appear after the shortcut menu opens.
const streamingDraft = !social && unsentDraft();
const opensPlayerPanel = key => ['Live TV','Episodes','Audio & Subtitles'].includes(key);
const opensPanel = key => key==='Messages' || opensPlayerPanel(key);
// Providers can keep a control and reuse its aria-controls ID for a new panel.
// Resolve any currently mounted targets locally; do not retain the panel nodes.
const panelTargets = el => (el.getAttribute('aria-controls')?.trim() || '').split(/\s+/)
  .filter(Boolean).map(id=>document.getElementById(id));
const targets = new Map();
// A pending episode/panel shortcut must not pick an arbitrary control when
// retained players or duplicate toolbars present the same eligible action.
const ambiguousPlayerKeys = new Set();
for (const el of document.querySelectorAll('a[href],button,[role="tab"],[role="link"],h1,h2,h3,[role="heading"]')) {
  if (el.closest('[role="log"],form,article,[role="article"],dialog,[role="dialog"],[hidden],[inert],[aria-hidden="true"],[disabled],[aria-disabled="true"]') || el.form) continue;
  if (social && el.closest('[role="feed"],[contenteditable]:not([contenteditable="false"]),[role="textbox"]')) continue;
  const heading=el.matches('h1,h2,h3,[role="heading"]');
  // A referenced name takes precedence over stale inline labels.
  const ids=el.getAttribute('aria-labelledby')?.trim();
  const labels=ids?.split(/\s+/).map(id=>document.getElementById(id)?.textContent.trim());
  if (labels?.some(label=>!label)) continue;
  const referenced=labels?.join(' ');
  const label=(referenced || el.getAttribute('aria-label') || el.title || el.textContent || '').trim().replace(/\s+/g,' ').toLowerCase();
  const item=definitions.find(([,aliases])=>aliases.includes(label));
  if (!item) continue;
  const existing=targets.get(item[0]);
  // Preserve site-wide navigation and headings. For an already-discovered
  // player-bound action, validate other candidates before deciding uniqueness.
  if (existing && !existing.player) continue;
  const playback=['Skip Intro','Skip Recap','Next Episode','Audio & Subtitles'].includes(item[0]);
  if (streamingDraft && !heading && (!playback || item[0]==='Next Episode' || el.matches('a,[role="link"]'))) continue;
  if (!displayed(el)) continue;
  // Bind player panels to the video while keeping site-wide navigation independent.
  const playerPanel=!heading && opensPlayerPanel(item[0]);
  const player=(playback || playerPanel) ? el.closest(playerSelector) ||
    (playback ? el.closest('[role="toolbar"]') : null) : null;
  // Duplicate player controls cannot suppress a site-wide destination.
  if (player && ambiguousPlayerKeys.has(item[0])) continue;
  let video=null;
  if (playback || player) {
    if (heading || !player || el.closest(preview) || el.closest(interruption)) continue;
    const videos=Array.from(player.querySelectorAll('video')).filter(v=>{
      if (v.closest(preview+', [hidden],[inert],[aria-hidden="true"]') || !renderedMedia(v)) return false;
      // A retained trailer in a closed episode/language panel is not an
      // alternate owner of the visible transport (including offscreen drawers).
      const panel=v.closest('dialog,[role="dialog"],[role="alertdialog"],[aria-modal="true"]');
      return !panel || shownDialog(panel);
    });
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
  // Parked horizontal navigation drawers are not active shortcuts. Keep
  // headings and vertically scrolled site navigation reachable on purpose.
  if (!heading && (rect.right<=0 || rect.left>=innerWidth)) continue;
  if (player && (rect.bottom<=0 || rect.top>=innerHeight)) continue;
  if (existing) {
    if (player) {
      targets.delete(item[0]);
      ambiguousPlayerKeys.add(item[0]);
    } else targets.set(item[0],{el,heading,player,video});
    continue;
  }
  targets.set(item[0],{el,heading,player,video});
}
if (!selection) {
  // History traversal and page restoration can reuse both the URL and player.
  const listenerKey=Symbol.for('quietfeed.shortcutNavigation');
  if (!document[listenerKey]) {
    const expire=()=>{ delete window.__quietFeedShortcuts; };
    window.addEventListener('popstate',expire);
    window.addEventListener('pagehide',expire);
    // A reload can reuse both the video and currentSrc. Media events do not bubble.
    const invalidate=event=>window.__quietFeedShortcuts?.invalidated?.add(event.target);
    document.addEventListener('loadstart',invalidate,true);
    document.addEventListener('emptied',invalidate,true);
    document[listenerKey]=true;
  }
  window.__quietFeedShortcuts={id:requestID,url:location.href,invalidated:new WeakSet(),items:new Map(
    Array.from(targets, ([key,{el,heading,player,video}])=>[key,{
      ref:new WeakRef(el),href:el.href,heading,
      panel:opensPanel(key) ? el.getAttribute('aria-controls') : null,
      panels:opensPanel(key) ? panelTargets(el).map(panel=>panel ? new WeakRef(panel) : null) : null,
      matchesPlayer:player ? rememberPlayer(player,video) : null
    }]))};
  return Array.from(targets.keys());
}
const original=previous.items.get(selection);
const target=targets.get(selection);
if (!target || original?.ref.deref()!==target.el || original.href!==target.el.href ||
    original.heading!==target.heading) return [];
if (target.video && previous.invalidated.has(target.video)) return [];
if (!!original.matchesPlayer!==!!target.player) return [];
if (original.matchesPlayer && !original.matchesPlayer(target.player,target.video)) return [];
if (opensPanel(selection) && !target.heading) {
  if (original.panel!==target.el.getAttribute('aria-controls')) return [];
  const panels=panelTargets(target.el);
  if (original.panels.length!==panels.length || panels.some((panel,i)=>
    original.panels[i] ? original.panels[i].deref()!==panel : panel!==null)) return [];
  if (target.el.getAttribute('aria-expanded')==='true' ||
      target.el.matches('[role="tab"][aria-selected="true"]')) return [selection];
}
if (target.heading) target.el.scrollIntoView({block:'center',behavior:'instant'});
else target.el.click();
return [selection];
