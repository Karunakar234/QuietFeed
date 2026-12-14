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
const editorOpen = () => social && Array.from(document.querySelectorAll('[role="dialog"],[role="alertdialog"]')).some(dialog => {
  if (dialog.closest('[hidden],[inert],[aria-hidden="true"]') ||
      !dialog.querySelector('textarea,[contenteditable]:not([contenteditable="false"]),[role="textbox"]')) return false;
  const rect=dialog.getBoundingClientRect(), style=getComputedStyle(dialog);
  return rect.width>0 && rect.height>0 && style.visibility==='visible' && style.opacity!=='0';
});
if (location.origin !== 'https://' + expectedHost || restrictedPage() || editorOpen() ||
    document.querySelector('dialog[open],[aria-modal="true"]:not([aria-hidden="true"])')) {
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
const targets = new Map();
for (const el of document.querySelectorAll('a[href],button,[role="tab"],[role="link"],h1,h2,h3,[role="heading"]')) {
  if (el.closest('form,article,[role="article"],dialog,[role="dialog"],[hidden],[inert],[aria-hidden="true"],[disabled],[aria-disabled="true"]') || el.form) continue;
  if (social && el.closest('[role="feed"],[contenteditable]:not([contenteditable="false"]),[role="textbox"]')) continue;
  const heading=el.matches('h1,h2,h3,[role="heading"]');
  const label=(el.getAttribute('aria-label') || el.title || el.textContent || '').trim().replace(/\s+/g,' ').toLowerCase();
  const item=definitions.find(([,aliases])=>aliases.includes(label));
  if (!item || targets.has(item[0])) continue;
  const playback=['Skip Intro','Skip Recap','Next Episode','Audio & Subtitles'].includes(item[0]);
  if (playback && (heading || !el.closest('[data-uia="player"],[data-testid="player"],[data-testid="video-player"],[role="toolbar"],.watch-video,.video-player,.atvwebplayersdk-player-container'))) continue;
  if (!heading) {
    if (el.matches('a')) {
      if (!el.getAttribute("href") || el.origin!==location.origin || el.target && el.target!=='_self' || el.hasAttribute('download')) continue;
    } else if (item[0]==='Following' && !el.matches('[role="tab"]')) continue;
    else if (!playback && !el.matches('[role="tab"]') &&
               !el.closest('header,nav,[role="navigation"],[role="toolbar"]') &&
               !el.hasAttribute('aria-haspopup') && !el.hasAttribute('aria-expanded')) continue;
    if (el.hasAttribute('aria-pressed') || el.matches('[role="switch"],[role="checkbox"]')) continue;
  }
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  if (!rect.width || !rect.height || style.visibility!=='visible' || style.display==='none' || style.opacity==='0') continue;
  targets.set(item[0],{el,heading});
}
if (!selection) {
  window.__quietFeedShortcuts={id:requestID,url:location.href,items:new Map(
    Array.from(targets, ([key,{el}])=>[key,{ref:new WeakRef(el),href:el.href}]))};
  return Array.from(targets.keys());
}
delete window.__quietFeedShortcuts;
const original=previous.items.get(selection);
const target=targets.get(selection);
if (!target || original?.ref.deref()!==target.el || original.href!==target.el.href) return [];
if (target.heading) target.el.scrollIntoView({block:'center',behavior:'instant'});
else target.el.click();
return [selection];