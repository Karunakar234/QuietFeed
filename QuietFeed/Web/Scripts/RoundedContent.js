// Provider-owned content stays in place. CSS also covers newly appended and recycled tiles.
(() => {
  const { host, id } = options;
  const canonical = name => name.replace(/^(?:www|m)\./, '');
  if (location.protocol !== 'https:' || location.port || canonical(location.hostname) !== canonical(host) ||
      document.querySelector('style[data-qf-rounded]')) return;

  const style = document.createElement('style');
  style.setAttribute('data-qf-rounded', '');
  const social = ['facebook', 'instagram', 'x', 'threads', 'linkedin', 'reddit', 'tiktok'].includes(id);
  const post = {
    facebook: '[data-type="vscroller"] > [data-tracking-duration-id], [data-pagelet^="FeedUnit_"]',
    reddit: 'shreddit-post',
    linkedin: '.feed-shared-update-v2',
    tiktok: '[data-e2e="recommend-list-item-container"]',
    threads: '[data-pressable-container="true"][role="article"]'
  }[id];
  const tiles = [
    'ytm-rich-item-renderer', 'ytm-shorts-lockup-view-model', 'ytmusic-two-row-item-renderer',
    'ytd-rich-grid-media', 'ytd-reel-item-renderer', '[data-testid="card-container"]',
    '[data-testid="tracklist-row"]', '[data-testid="title-card"]', '.title-card-container',
    '[data-testid="poster"]', '[data-testid="content-tile"]', '[data-a-target="preview-card-image-link"]',
    '[data-automation-id="title-card"]', '[data-testid="video-card"]', 'music-image-row',
    'a[href*="/watch/"]', 'a[href*="/tv-show/"]', 'a[href*="/shows/"]', 'a[href*="/browse/"]',
    'a[href*="/videos/"]', 'a[href*="/tv/"]', 'a[href*="/play/"]', 'a[href*="/entity/"]',
    'a[href*="/detail/"]', 'a[href*="/title/"]', 'a[href*="/movie/"]', 'a[href*="/movies/"]',
    'a[href*="/show/"]', 'a[href*="/series/"]', 'a[href*="/album/"]', 'a[href*="/playlist/"]',
    'a[href*="/reel/"]', 'a[href*="/shorts/"]', 'a[href*="/video/"]'
  ];
  const root = 'html[data-qf-rounded-page]:not(:has(input[type="password"],input[autocomplete="one-time-code"]))';
  const scope = root + ' :is(main,[role="main"],[role="feed"],[role="grid"],[data-testid="shelf"],#contents,ytm-app,ytmusic-app)';
  const safe = ':not(dialog *,[role="dialog"] *,[aria-modal="true"] *,[role="menu"] *,[role="navigation"] *,nav *,form *,[contenteditable="true"] *,[data-quietfeed-reel-pager] *)';
  const tile = scope + ' :is(' + tiles.join(',') + ')' + safe;
  const article = scope + ' :is(article,[role="article"])';
  const outer = ':not(article *,[role="article"] *,[data-tracking-duration-id] *,shreddit-post *,[data-pagelet^="FeedUnit_"] *,[role="comment"] *)';
  const card = (post ? ':is(' + article + ',' + root + ' :is(' + post + '))' : article) + outer + safe;
  const artwork = ':not([role="button"] *,button *,[class*="avatar" i],[class*="avatar" i] *,[data-testid*="avatar" i] *,[alt*="profile picture" i],[style*="50%"])';
  const flowCard = card + ':not([style*="position: absolute"],[style*="position:absolute"],[style*="transform:"],[data-e2e="recommend-list-item-container"])';
  const glass = 'inset 0 1px 0 rgba(255,255,255,.15), inset 0 0 0 1px rgba(126,165,185,.21), 0 3px 10px rgba(5,16,30,.12)';
  // Never change media aspect ratios, crop an infographic, clip a menu or resize a pager.
  style.textContent = `
    ${card} {
      border-radius: 22px !important;
      box-shadow: ${glass};
      outline: 1px solid rgba(127,166,192,.18);
      outline-offset: -1px;
      background-clip: padding-box;
    }
    ${social ? `
    ${flowCard}:not(html[data-qf-short-video] *) {
      box-sizing: border-box !important;
      margin-inline: 12px !important;
      max-width: calc(100% - 24px) !important;
      margin-block-end: 12px;
    }
    ${card} :is(img[sizes],img[width="100%"],[data-type="image"] img, [data-visualcompletion="media-vc-image"])${artwork}${safe} {
      border-radius: 14px !important;
      max-width: 100%;
    }
    ` : ''}
    ${tile} {
      border-radius: 16px !important;
      box-shadow: ${glass};
    }
    ${tile} img${artwork}${safe},
    ${scope} :is(figure,picture) > img${artwork}${safe},
    ${scope} :is([role="listitem"],[role="gridcell"],li) a[href] > img${artwork}${safe},
    ${card} :is(a[href*="/photo"],a[href*="/posts/"],a[href*="/p/"]) img${artwork}${safe},
    ${card} > img${artwork}${safe},
    ${card} :is(figure img,picture img,[data-testid="tweetPhoto"] img,video)${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root}[data-qf-short-video] main video:not(dialog *,[role="dialog"] *),
    ${root} :is([data-quietfeed-reel-pager] video,[data-quietfeed-reel-fit-reel] video,ytm-reel-video-renderer video,ytd-reel-video-renderer video,[data-e2e="feed-video"] video) {
      border-radius: 16px !important;
    }
    @media (prefers-reduced-transparency: reduce), (prefers-contrast: more) {
      ${card}, ${tile} { box-shadow: inset 0 0 0 1px currentColor; }
      ${card} { outline-color: currentColor; }
    }`;
  (document.head || document.documentElement).appendChild(style);

  function sync() {
    lastPath = location.pathname;
    let path;
    try { path = decodeURIComponent(location.pathname + '/' + location.hash); } catch { path = '/login'; }
    const blocked = /(?:^|\/)(?:login|log-in|signin|sign-in|signup|sign-up|auth|oauth2?|authorize|password|checkout|payment|register|callback|accounts?|billing|purchase|wallet|security|reset-password|messages|direct|chat|settings)(?:[/?#]|$)/i.test(path);
    document.documentElement.toggleAttribute('data-qf-short-video',
      /^\/(?:reels?|shorts)(?:\/|$)/i.test(location.pathname) || id === 'tiktok');
    document.documentElement.toggleAttribute('data-qf-rounded-page',
      !blocked && !document.fullscreenElement && !document.webkitFullscreenElement && !nativeVideo?.isConnected);
  }
  let nativeVideo;
  for (const event of ['pageshow', 'popstate', 'hashchange']) window.addEventListener(event, sync);
  for (const event of ['fullscreenchange', 'webkitfullscreenchange']) document.addEventListener(event, sync);
  document.addEventListener('webkitbeginfullscreen', e => { nativeVideo = e.target; sync(); }, true);
  document.addEventListener('webkitendfullscreen', () => { nativeVideo = null; sync(); }, true);
  // Observe route changes without wrapping the provider's history functions.
  let lastPath = location.pathname;
  new MutationObserver(() => {
    if (!window.document) return;
    if (lastPath !== location.pathname || (nativeVideo && !nativeVideo.isConnected)) {
      if (!nativeVideo?.isConnected) nativeVideo = null;
      sync();
    }
  }).observe(document.documentElement, { childList: true, subtree: true });
  sync();
})();
