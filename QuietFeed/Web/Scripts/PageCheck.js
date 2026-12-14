if (location.protocol !== 'https:' ||
    /\/(login|log-in|signin|sign-in|signup|sign-up|auth|oauth|authorize|password|checkout|payment|register|callback|account|accounts|billing|purchase|wallet|security|reset-password)(\/|$)/i.test(location.pathname) ||
    document.querySelector('input[type="password"],input[autocomplete="one-time-code"],input[autocomplete^="cc-"]')) {
  return {restricted:true};
}
const visible = el => {
  if (!el || el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  return rect.width>0 && rect.height>0 && rect.bottom>0 && rect.right>0 &&
    rect.top<innerHeight && rect.left<innerWidth && style.visibility==='visible' && style.opacity!=='0';
};
const any = selector => Array.from(document.querySelectorAll(selector)).some(visible);
if (any('dialog[open],[aria-modal="true"]')) return {obstructed:true};
const search=Array.from(document.querySelectorAll('input[type="search"],input[role="searchbox"],input[name="search_query"],input[placeholder="Search" i],input[aria-label="Search" i],[role="search"] input'))
  .some(el => visible(el) && !el.readOnly && ['text','search'].includes(el.type));
const videos=Array.from(document.querySelectorAll(musicVideo ?
    '#movie_player video.html5-main-video,ytmusic-player video' : 'video'))
  .filter(v=>visible(v) && !v.closest('[data-preview="true"],.ad-showing,.ad-interrupting'));
const playing=videos.filter(v=>!v.paused && !v.ended && !v.error && v.readyState>=2 && v.videoWidth>0);
const pip=playing.some(v=>!v.disablePictureInPicture && !v.hasAttribute('disablepictureinpicture') &&
  document.pictureInPictureEnabled!==false && (typeof v.requestPictureInPicture==='function' ||
    (typeof v.webkitSetPresentationMode==='function' && v.webkitSupportsPresentationMode?.('picture-in-picture'))));
return {
  search, launcher:any('button[aria-label="Search" i],button[aria-label="Open search" i],button[data-uia="search-box-launcher"],a[href="/search"],a[href="/search/"]'),
  video:videos.length>0, playing:playing.length>0, pip,
  audio:Array.from(document.querySelectorAll('audio,video')).some(m=>!m.paused && !m.ended && !m.error && !m.muted && m.volume>0 && m.readyState>=2),
  style:!!document.querySelector('style#stillfeed-style'),
  banner:!!document.querySelector('[data-stillfeed-hidden="block_ad_banners"]'),
  shelf:!!document.querySelector('[data-stillfeed-hidden="hide_recommendation_rows"]')
};