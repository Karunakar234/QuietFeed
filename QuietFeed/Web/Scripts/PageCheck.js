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
// Use the active handoff's read-only scope and selector rules, without
// inspecting drafts or field values, focusing elements or activating controls.
const postContext='[role="log"],article,[role="article"],[role="feed"],[contenteditable]:not([contenteditable="false"]),[role="textbox"]:not(input)';
const {referencedLabel,localSearch,searchLabel,fieldSelector,launcherSelector}=providerSearchScope(location.hostname);
const search=Array.from(document.querySelectorAll(fieldSelector))
  .some(el=>visible(el) && !el.closest(postContext) && !el.readOnly && el.getAttribute('aria-readonly')!=='true' &&
    !messageInput(el) && searchLabel(el) && ['text','search'].includes(el.type) &&
    !el.closest('form:has(input[type="password"]),dialog:has(input[type="password"]),[role="dialog"]:has(input[type="password"])') &&
    !el.form?.querySelector('input[type="password"]') && !/username|password|one-time-code|cc-/i.test(el.autocomplete));
const unmarkedMedia=el=>!el.closest('[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting');
const videos=Array.from(document.querySelectorAll(musicVideo ?
    '#movie_player video.html5-main-video,ytmusic-player video' : 'video'))
  .filter(v=>visible(v) && unmarkedMedia(v));
// Report a single summary of visible, unmarked video states. A usable player
// takes precedence over an errored/ended secondary element. No provider text,
// error message, source or inferred DRM/sign-in reason crosses the bridge.
const available=videos.filter(v=>!v.ended && !v.error);
const ready=v=>v.readyState>=2 && v.videoWidth>0;
const playing=available.filter(v=>!v.paused && ready(v));
const videoPaused=!playing.length && available.some(v=>v.paused && ready(v));
const videoNotReady=!playing.length && !videoPaused && available.length>0;
const videoError=!available.length && videos.some(v=>!!v.error);
const videoEnded=!available.length && !videoError && videos.some(v=>v.ended);
// The native observation runs in an isolated content world. A DOM marker may
// be visible there while the active page world's pin identity is not. Do not
// infer the owner or substitute another video in that case.
const unverifiedPin=!window.__quietFeedMiniVideo &&
  (document.documentElement.classList.contains('quietfeed-mini-player') ||
    document.querySelector('video.quietfeed-mini-player-video'));
const selection=playing.length && !unverifiedPin ? pictureInPictureSelection(musicVideo) : null;
const pip=!!(selection && playing.includes(selection.video) && pictureInPictureAPI(selection.video));
// Exclude rendered launchers with unsafe navigation or form ownership.
// This observation deliberately avoids inspecting drafts or executing actions.
const launcher=Array.from(document.querySelectorAll(launcherSelector))
  .some(el=>{
    if (!visible(el) || el.closest(postContext) || localSearch(el) || el.closest('form,dialog,[role="dialog"]') || el.form) return false;
    const label=referencedLabel(el);
    if (label!==null && !/^(?:open )?search$/i.test(label)) return false;
    return el.tagName!=='A' || (el.origin===location.origin && !el.hasAttribute('download') && (!el.target || el.target==='_self'));
  });
// A marker can survive a replaced stylesheet or a provider's display override.
// Keep stylesheet presence separate from evidence of an applied hiding rule.
const filterStyle=document.querySelector('style#stillfeed-style');
const markerRuleActive=()=>{
  try {
    const sheet=filterStyle?.sheet;
    if (!sheet || sheet.disabled || filterStyle.disabled) return false;
    const media=filterStyle.media;
    if (media && media.toLowerCase()!=='all' && !window.matchMedia?.(media)?.matches) return false;
    return Array.from(sheet.cssRules).some(rule=>rule.selectorText==='[data-stillfeed-hidden]' &&
      rule.style?.getPropertyValue('display')==='none' && rule.style.getPropertyPriority('display')==='important');
  } catch { return false; }
};
const markerHiding=markerRuleActive();
const hiddenMatch=key=>markerHiding && Array.from(document.querySelectorAll('[data-stillfeed-hidden="'+key+'"]'))
  .some(el=>getComputedStyle(el).display==='none');
return {
  search, launcher,
  video:videos.length>0, playing:playing.length>0, videoPaused, videoNotReady, videoEnded, videoError, pip,
  audio:Array.from(document.querySelectorAll('audio,video')).some(m=>unmarkedMedia(m) && !m.paused && !m.ended && !m.error && !m.muted && m.volume>0 && m.readyState>=2),
  style:!!filterStyle,
  banner:hiddenMatch('block_ad_banners'),
  shelf:hiddenMatch('hide_recommendation_rows')
};