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
if (location.protocol !== 'https:' || restrictedPage()) {
  return {restricted:true};
}
const visible = el => {
  if (!el || el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  if (!(rect.width>0 && rect.height>0 && rect.bottom>0 && rect.right>0 &&
    rect.top<innerHeight && rect.left<innerWidth && style.visibility==='visible' && style.opacity!=='0')) return false;
  // Match rendered control/media visibility, not the conservative modal rule.
  return renderedMedia(el);
};
// Entering, zero-size and role-only dialogs obstruct diagnostics just as they
// obstruct navigation. A genuinely closed/offscreen dialog does not.
if (shownModal() || Array.from(document.querySelectorAll('[role="dialog"],[role="alertdialog"]')).some(shownDialog))
  return {obstructed:true};
// Match the search handoff's post-local exclusions without reading field values.
const postContext='[role="log"],article,[role="article"],[role="feed"],[contenteditable]:not([contenteditable="false"]),[role="textbox"]:not(input)';
const search=Array.from(document.querySelectorAll('input[type="search"],input[role="searchbox"],input[name="search_query"],input[placeholder="Search" i],input[aria-label="Search" i],[role="search"] input'))
  .some(el => visible(el) && !el.closest(postContext) && !el.readOnly && el.getAttribute('aria-readonly')!=='true' && ['text','search'].includes(el.type));
const videos=Array.from(document.querySelectorAll(musicVideo ?
    '#movie_player video.html5-main-video,ytmusic-player video' : 'video'))
  .filter(v=>visible(v) && !v.closest('[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting'));
const playing=videos.filter(v=>!v.paused && !v.ended && !v.error && v.readyState>=2 && v.videoWidth>0);
const pip=playing.some(v=>!v.disablePictureInPicture && !v.hasAttribute('disablepictureinpicture') &&
  document.pictureInPictureEnabled!==false && (typeof v.requestPictureInPicture==='function' ||
    (typeof v.webkitSetPresentationMode==='function' && v.webkitSupportsPresentationMode?.('picture-in-picture'))));
// Exclude rendered launchers with unsafe navigation or form ownership.
// This observation deliberately avoids inspecting drafts or executing actions.
const launcher=Array.from(document.querySelectorAll('button[aria-label="Search" i],button[aria-label="Open search" i],button[data-uia="search-box-launcher"],a[href="/search"],a[href="/search/"]'))
  .some(el=>visible(el) && !el.closest(postContext) && !el.closest('form,dialog,[role="dialog"]') && !el.form &&
    (el.tagName!=='A' || (el.origin===location.origin && !el.hasAttribute('download') && (!el.target || el.target==='_self'))));
return {
  search, launcher,
  video:videos.length>0, playing:playing.length>0, pip,
  audio:Array.from(document.querySelectorAll('audio,video')).some(m=>!m.paused && !m.ended && !m.error && !m.muted && m.volume>0 && m.readyState>=2),
  style:!!document.querySelector('style#stillfeed-style'),
  banner:!!document.querySelector('[data-stillfeed-hidden="block_ad_banners"]'),
  shelf:!!document.querySelector('[data-stillfeed-hidden="hide_recommendation_rows"]')
};