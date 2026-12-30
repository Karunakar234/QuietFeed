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
    instagram: 'main article, [role="feed"] > [role="article"]',
    x: '[data-testid="tweet"]',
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
  // The versioned skins own their card corners. Keep the generic fallback for unskinned pages.
  const fallback = id === 'youtube' || id === 'youtube_music'
    ? ':not(:has(style#qf-youtube-style,style#qf-youtube-music-style))' : '';
  const root = 'html[data-qf-rounded-page]:not(:has(input[type="password"],input[autocomplete="one-time-code"]))' + fallback;
  const musicCatalogue = ['spotify','amazon_music','pandora'].includes(id);
  const internationalCatalogue = ['apple_tv','crunchyroll','tubi','pluto_tv','twitch'].includes(id);
  const regionalCatalogue = ['aha','etv_win','sun_nxt','zee5'].includes(id);
  const streamingCatalogue = ['netflix','amazon_prime','disney_plus','hulu','hbo_max','paramount_plus','peacock'].includes(id);
  const scope = root + ' :is(main,[role="main"],[role="feed"],[role="grid"],[data-testid="shelf"],#contents,ytm-app,ytmusic-app)';
  const safe = ':not(dialog *,[role="dialog"] *,[aria-modal="true"] *,[role="menu"] *,[role="navigation"] *,nav *,form *,[contenteditable="true"] *,[data-quietfeed-reel-pager] *)';
  const tile = scope + ' :is(' + tiles.join(',') + ')' + safe + ':not([data-qf-ig-post] *)';
  const article = scope + ' :is(article,[role="article"])';
  const outer = ':not(article *,[role="article"] *,[data-tracking-duration-id] *,shreddit-post *,[data-pagelet^="FeedUnit_"] *,[role="comment"] *)';
  // Instagram feed posts marked below own their card and media geometry; the generic
  // card, tile and artwork rules skip them so the two never stack.
  const igFree = ':not([data-qf-ig-post],[data-qf-ig-post] *)';
  const card = (post ? ':is(' + article + ',' + root + ' :is(' + post + '))' : article) + outer + safe + igFree;
  const artwork = ':not([role="button"] *,button *,[class*="avatar" i],[class*="avatar" i] *,[data-testid*="avatar" i] *,[alt*="profile picture" i],[style*="50%"])';
  const flowCard = card + ':not([data-qf-fixed-post],[style*="position: absolute"],[style*="position:absolute"],[style*="transform:"],[data-e2e="recommend-list-item-container"])';
  const livePost = '[data-type="vscroller"] > :is([data-tracking-duration-id],[data-qf-feed-row])';
  const feedRow = root + ':not([data-qf-short-video]) [data-type="vscroller"] > [data-qf-feed-row]' + safe;
  const fixedPost = root + ':not([data-qf-short-video]) ' + livePost + '[data-qf-fixed-post]' + safe;
  const expandedPostContent = ':has(dialog[open],[role="menu"],[role="dialog"],[aria-expanded="true"],[contenteditable="true"])';
  const igPost = root + ':not([data-qf-short-video]) [data-qf-ig-post]' + safe;
  const igMedia = igPost + ' [data-qf-ig-media]';
  // Brand reflections are limited to frame edges and pearl surfaces. Never
  // recolour provider text or place a tint over the playing video.
  const reflection = ({
    spotify: '48,215,178', facebook: '80,154,255', instagram: '247,127,204',
    netflix: '255,126,143', amazon_prime: '70,181,248', disney_plus: '62,150,255',
    hulu: '62,202,167', hbo_max: '158,120,255', paramount_plus: '86,150,255',
    peacock: '237,153,211', tubi: '247,177,121'
  })[id] || '151,152,255';
  const glass = 'inset 0 1px 0 rgba(255,255,255,.72), inset 0 0 0 1px rgba(94,128,235,.31), 0 4px 14px rgba(47,59,149,.13)';
  // Never change media aspect ratios, crop an infographic, clip a menu or resize a pager.
  style.textContent = `
    /* Keep original DOM, hit targets, media, menus and provider routing. */
    ${root}:not([data-qf-short-video]) {
      --qf-pearl-edge: rgba(73,101,222,.26);
      --qf-pearl-ink: #17144c;
      --qf-pearl-action: #1845d9;
      --qf-pearl-fill: radial-gradient(ellipse at 12% 0%, rgba(${reflection},.22), transparent 58%), linear-gradient(128deg, #fff, #edf2ff 58%, #f4efff);
      --qf-pearl-ring: inset 0 1px 0 #fff, inset 0 -2px 2px rgba(${reflection},.35), inset 0 0 0 1px var(--qf-pearl-edge), 0 5px 13px rgba(43,63,161,.14);
    }
    ${scope} [role="tablist"] [role="tab"][aria-selected="true"]${safe}:not(html[data-qf-short-video] *) {
      box-shadow: inset 0 -3px 0 var(--qf-pearl-action);
    }
    ${social ? `
    ${root}:not([data-qf-short-video]) :is([aria-label="Stories"],[data-pagelet="Stories"],[data-testid="story-tray"],[aria-label="Create a post"])${safe} {
      border-radius: 24px !important;
      box-shadow: var(--qf-pearl-ring);
    }
    ${root}:not([data-qf-short-video]) :is(a[href*="/stories/"],[aria-label="Stories"] [role="listitem"])${safe} {
      box-shadow: 0 0 0 1px #fff, 0 0 0 3px rgba(${reflection},.63), 0 3px 10px rgba(24,69,217,.14);
    }
    ${root}[data-qf-short-video] :is([aria-label="Like"],[aria-label="Share"],[aria-label="Comment"],[aria-label="Save"]):is(button,[role="button"])${safe} {
      border-radius: 24px;
      box-shadow: inset 0 0 0 1px rgba(255,255,255,.52), 0 2px 10px rgba(21,31,86,.25);
    }
    ` : ''}
    ${musicCatalogue ? `
    ${scope} :is([data-testid="tracklist-row"],[data-testid="card-container"],[data-testid="playlist-card"],[data-testid="station-card"])${safe} {
      border-radius: 18px !important;
      box-shadow: var(--qf-pearl-ring);
    }
    ${root} :is([data-testid="now-playing-bar"],[data-testid="now-playing-widget"],[data-testid="player-bar"])${safe} {
      border-radius: 24px;
      box-shadow: var(--qf-pearl-ring);
    }
    ` : ''}
    ${streamingCatalogue || regionalCatalogue || internationalCatalogue ? `
    ${scope} :is([data-testid="hero"],[data-testid="billboard"],[data-automation-id="hero"],.billboard-row,[data-testid="hero-carousel"])${safe} {
      border-radius: 28px;
      box-shadow: var(--qf-pearl-ring);
    }
    ${scope} :is([role="progressbar"],progress)${safe} {
      accent-color: var(--qf-pearl-action);
      border-radius: 999px;
    }
    ${scope} :is([data-testid="play-button"],[data-automation-id="play-button"],button[aria-label="Play"],button[aria-label="Resume"])${safe}:not([aria-disabled="true"],:disabled,[data-testid="player"] *) {
      border-radius: 999px !important;
      box-shadow: var(--qf-pearl-ring);
    }
    ` : ''}
    ${streamingCatalogue || regionalCatalogue || internationalCatalogue ? `
    @media (prefers-contrast: no-preference) and (forced-colors: none) {
      ${scope} :is([data-testid="hero"],[data-testid="billboard"],[data-automation-id="hero"],.billboard-row,[data-testid="hero-carousel"]) :is(button[aria-label="Play"],button[aria-label="Resume"],button[data-testid="play-button"])${safe}:not(:disabled,[aria-disabled="true"],[data-testid="player"] *,html[data-qf-short-video] *) {
        background: linear-gradient(165deg,#245eff,#1039df);
        color: #fff;
        box-shadow: inset 0 2px 2px rgba(255,255,255,.72), 0 3px 12px rgba(32,65,212,.28);
      }
    }
    ` : ''}
    /* Never override a dark provider's foreground without a matching surface. */
    ${root}:not([data-qf-short-video])[data-qf-pearl-light] body {
      background-color: #eff3ff;
    }
    ${root}[data-qf-pearl-light]:not([data-qf-short-video]) :is([role="tablist"],[data-testid="story-tray"],[aria-label="Stories"])${safe} {
      background-image: var(--qf-pearl-fill);
      border-radius: 24px;
    }
    @media (prefers-reduced-transparency: reduce), (prefers-contrast: more), (forced-colors: active) {
      ${root}:not([data-qf-short-video]) {
        --qf-pearl-ring: inset 0 0 0 1px currentColor;
        --qf-pearl-fill: none;
      }
    }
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
    ${musicCatalogue ? `
    ${scope} :is(a[href*="/album/"],a[href*="/playlist/"],[data-testid="card-container"]) img${artwork}${safe}:not([alt*="artist" i]) {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],header,main) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[aria-modal="true"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${internationalCatalogue ? `
    ${scope} :is(a[href*="/movie/"],a[href*="/movies/"],a[href*="/show/"],a[href*="/series/"],a[href*="/tv-shows/"],[data-a-target="preview-card-image-link"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],header) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[aria-modal="true"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${regionalCatalogue ? `
    ${scope} :is(a[href*="/movie/"],a[href*="/movies/"],a[href*="/episode/"],a[href*="/episodes/"],a[href*="/webseries/"],a[href*="/web-series/"],a[href*="/tv-shows/"],a[href*="/detail/"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],main,header) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[aria-modal="true"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'peacock' ? `
    ${scope} :is([data-testid="content-tile"],[data-testid="poster"],a[href*="/watch/"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],main,header) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'paramount_plus' ? `
    ${scope} :is([data-testid="content-tile"],[data-testid="poster"],a[href*="/movies/"],a[href*="/shows/"],a[href*="/video/"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],main,header) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'hbo_max' ? `
    ${scope} :is([data-testid="content-tile"],[data-testid="poster"],a[href*="/movie/"],a[href*="/episode/"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],main,header) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'hulu' ? `
    ${scope} :is([data-testid="content-tile"],[data-testid="title-card"],a[href*="/movie/"],a[href*="/series/"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],main,header) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'disney_plus' ? `
    ${scope} :is([data-testid="content-tile"],[data-testid="poster"],a[href*="/movies/"],a[href*="/series/"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],main) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'amazon_prime' ? `
    ${scope} :is([data-automation-id="title-card"],[data-testid="title-card"]) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],header) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'netflix' ? `
    ${root} :is([data-uia="title-card"],.title-card-container) img${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root} :is([role="search"],.searchBox) input:is([type="search"],[role="searchbox"],[data-uia="search-box-input"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ` : ''}
    ${id === 'linkedin' ? `
    ${root} :is([role="search"],header,.global-nav__search) input:is([type="search"],[role="searchbox"],.search-global-typeahead__input):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ${scope} :is(.job-card-container,.jobs-search-results__list-item,.feed-shared-update-v2)${safe} {
      border-radius: 18px !important;
      background-clip: padding-box;
      scroll-margin-block: 12px;
    }
    ${scope} [role="tablist"] [role="tab"]${safe} {
      border-radius: 999px !important;
    }
    ` : ''}
    ${id === 'tiktok' ? `
    ${root} :is([role="search"],header) input:is([type="search"],[role="searchbox"],[data-e2e="search-user-input"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ${root}[data-qf-short-video] [data-e2e="recommend-list-item-container"]${safe} {
      border-radius: 0 !important;
      box-shadow: none;
      outline-color: transparent;
    }
    ${root}[data-qf-short-video] [data-e2e="recommend-list-item-container"] video${safe} {
      border-radius: 0 !important;
    }
    ` : ''}
    ${id === 'threads' ? `
    ${root} :is([role="search"],main) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"],[contenteditable="true"] *) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ${scope} [role="tablist"] [role="tab"]${safe} {
      border-radius: 999px !important;
    }
    ${card} { scroll-margin-block: 12px; }
    ` : ''}
    ${id === 'x' ? `
    ${root} :is([role="search"],[data-testid="SearchBox_Search_Input_label"]) input:is([type="search"],[role="searchbox"],[data-testid="SearchBox_Search_Input"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ${scope} [role="tablist"] [role="tab"]${safe} {
      border-radius: 999px !important;
    }
    ${card} [data-testid="tweetPhoto"]${safe} {
      border-radius: 14px !important;
    }
    ${card} { scroll-margin-block: 12px; }
    ` : ''}
    ${id === 'reddit' ? `
    ${root} :is(shreddit-header,reddit-header-large,[role="search"]) input:is([type="search"],[role="searchbox"]):not(dialog *,[role="dialog"] *,[type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ${scope} :is(button,a)[role="tab"]${safe} {
      border-radius: 999px !important;
    }
    ${root} shreddit-post:not(shreddit-post *)${safe} {
      scroll-margin-block: 12px;
    }
    ` : ''}
    ${id === 'instagram' ? `
    ${root}:not([data-qf-short-video]) :is(main,[role="main"]) a[href^="/stories/"]${safe} {
      border-radius: 16px !important;
    }
    ${root}:not([data-qf-short-video]) :is([role="search"],header,[role="banner"]) input:is([type="search"],[role="searchbox"]):not([type="password"],dialog *,[role="dialog"] *) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ${root}[data-qf-short-video] :is(main,[role="main"]) video${safe} {
      border-radius: 0 !important;
    }
    /* One card per feed post: 12px outer margin, 22px corners, 14px between posts.
       The card clips so fixed-width provider media can never paint past it. */
    ${igPost} {
      position: relative;
      box-sizing: border-box !important;
      width: calc(100% - 24px) !important;
      max-width: calc(100% - 24px) !important;
      min-width: 0 !important;
      margin: 0 auto 14px !important;
      padding-block-end: 12px;
      border: 1px solid rgba(94,128,235,.26) !important;
      border-radius: 22px !important;
      box-shadow: inset 0 1px 0 rgba(255,255,255,.7), 0 4px 14px rgba(47,59,149,.11);
      overflow: clip !important;
      isolation: isolate;
      scroll-margin-block: 12px;
    }
    ${igPost}${expandedPostContent} {
      overflow: visible !important;
    }
    ${root}[data-qf-pearl-light]:not([data-qf-short-video]) [data-qf-ig-post]${safe} {
      background: linear-gradient(128deg, rgba(255,255,255,.96), rgba(239,243,255,.94) 58%, rgba(246,242,255,.94)) !important;
    }
    /* Media sits 8px inside the card with 16px corners. Provider aspect boxes,
       carousel tracks and slide transforms keep their own sizing. */
    ${igMedia} {
      position: relative;
      box-sizing: border-box !important;
      width: calc(100% - 16px) !important;
      max-width: calc(100% - 16px) !important;
      min-width: 0 !important;
      margin-inline: auto !important;
      border-radius: 16px !important;
      overflow: clip !important;
      isolation: isolate;
    }
    ${igMedia} :is(img,video)${safe} {
      display: block;
      max-width: 100%;
      border-radius: 0 !important;
    }
    /* Instagram lays media out at the pixel width it measured; scale that subtree
       to the inset frame instead of cropping it or leaving a placeholder strip. */
    ${igMedia} [data-qf-ig-fit] {
      zoom: var(--qf-ig-media-scale) !important;
      margin-inline: 0 !important;
    }
    ${igPost} [data-qf-ig-overflow] {
      box-sizing: border-box !important;
      width: auto !important;
      max-width: 100% !important;
      min-width: 0 !important;
      margin-inline: 0 !important;
    }
    ` : ''}
    ${id === 'facebook' ? `
    ${feedRow} {
      box-sizing: border-box !important;
      margin-block: 5px !important;
      border-radius: 22px !important;
      box-shadow: ${glass};
      outline: 1px solid rgba(127,166,192,.2);
      outline-offset: -1px;
    }
    ${feedRow}:not(${expandedPostContent}) {
      clip-path: inset(0 round 22px);
    }
    ${feedRow}:not([data-qf-fixed-post]) {
      margin-inline: 12px !important;
      max-width: calc(100% - 24px) !important;
    }
    ${fixedPost} {
      margin-inline: auto !important;
      max-width: none !important;
      box-sizing: border-box !important;
      zoom: var(--qf-post-scale) !important;
      border-radius: 22px !important;
    }
    ${fixedPost}:not([data-qf-feed-row]) {
      overflow: clip !important;
    }
    ${fixedPost}:not([data-qf-feed-row])${expandedPostContent} {
      overflow: visible !important;
    }
    ` : ''}
    /* Shared search and tab styling; provider controls retain their behavior. */
    ${root}:not([data-qf-short-video]) :is([role="search"],header,[role="banner"]) input:is([type="search"],[role="searchbox"])${safe.replace(',form *','')}:not([type="password"]) {
      border-radius: 999px !important;
      box-shadow: inset 0 0 0 1px rgba(128,165,185,.24);
    }
    ${scope} [role="tablist"] [role="tab"]${safe} {
      border-radius: 999px !important;
    }
    ${tile} {
      border-radius: 16px !important;
      box-shadow: ${glass};
    }
    ${tile} img${artwork}${safe},
    ${scope} :is(figure,picture) > img${artwork}${safe}${igFree},
    ${scope} :is([role="listitem"],[role="gridcell"],li) a[href] > img${artwork}${safe}${igFree},
    ${card} :is(a[href*="/photo"],a[href*="/posts/"],a[href*="/p/"]) img${artwork}${safe},
    ${card} > img${artwork}${safe},
    ${card} :is(figure img,picture img,[data-testid="tweetPhoto"] img,video)${artwork}${safe} {
      border-radius: 14px !important;
    }
    ${root}[data-qf-short-video] main video:not(dialog *,[role="dialog"] *),
    ${root} :is([data-quietfeed-reel-pager] video,[data-quietfeed-reel-fit-reel] video,ytm-reel-video-renderer video,ytd-reel-video-renderer video,[data-e2e="feed-video"] video) {
      border-radius: 0 !important;
    }
    @media (prefers-reduced-transparency: reduce), (prefers-contrast: more) {
      ${card}, ${tile} { box-shadow: inset 0 0 0 1px currentColor; }
      ${card} { outline-color: currentColor; }
    }`;
  (document.head || document.documentElement).appendChild(style);

  // Mobile Facebook gives the post and its descendants the same fixed pixel width.
  // Shrinking only the parent leaves the menu and collage outside its right edge.
  if (id === 'facebook') {
    const pending = new Set();
    let queued = false;
    function flush() {
      queued = false;
      if (!window.document || document.hidden) { pending.clear(); return; }
      const updates = [];
      for (const post of pending) {
        const width = post.style.width;
        const natural = width.endsWith('px') ? parseFloat(width) : 0;
        const live = post.isConnected && post.matches(livePost);
        const available = live ? Math.min(innerWidth, post.parentElement.clientWidth || innerWidth) : 0;
        // Ignore tiny tiles, offscreen placeholders and stale pre-rotation widths.
        const fit = available >= 240 && natural > 0 && natural >= available - 24 && natural <= available * 1.15 &&
          !['absolute', 'fixed'].includes(post.style.position) && !post.style.transform;
        updates.push([post, fit ? String((available - 24) / natural) : '']);
      }
      pending.clear();
      for (const [post, scale] of updates) {
        if (post.style.getPropertyValue('--qf-post-scale') !== scale) {
          post.style.setProperty('--qf-post-scale', scale);
        }
        post.toggleAttribute('data-qf-fixed-post', !!scale);
      }
    }
    function enqueue(post) {
      pending.add(post);
      if (document.hidden) { pending.clear(); return; }
      if (!queued) {
        queued = true;
        if (window.requestAnimationFrame) window.requestAnimationFrame(flush);
        else setTimeout(flush, 0);
      }
    }
    const candidates = livePost + ',[data-qf-fixed-post]';
    const refresh = () => document.querySelectorAll(candidates).forEach(enqueue);
    const widths = new WeakMap();
    const resize = window.ResizeObserver && new ResizeObserver(entries => {
      for (const {target, contentRect} of entries) {
        if (widths.get(target) === contentRect.width) continue;
        widths.set(target, contentRect.width);
        for (const post of target.children) if (post.matches(candidates)) enqueue(post);
      }
    });
    function discover(node) {
      if (node.nodeType !== 1) return;
      if (node.matches(candidates)) enqueue(node);
      node.querySelectorAll(candidates).forEach(enqueue);
      if (resize) {
        if (node.matches('[data-type="vscroller"]')) resize.observe(node);
        node.querySelectorAll('[data-type="vscroller"]').forEach(list => resize.observe(list));
      }
    }
    discover(document.documentElement);
    window.addEventListener('resize', refresh);
    window.addEventListener('pageshow', refresh);
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) { queued = false; refresh(); }
      else pending.clear();
    });
    new MutationObserver(records => {
      if (!window.document) return;
      for (const record of records) {
        if (record.type === 'childList') record.addedNodes.forEach(discover);
        else if (record.attributeName === 'data-type') discover(record.target);
        else if (record.target.matches(candidates)) enqueue(record.target);
      }
    }).observe(document.documentElement, {childList: true, subtree: true, attributes: true,
      attributeFilter: ['style', 'data-tracking-duration-id', 'data-qf-feed-row', 'data-type']});
  }

  // Instagram feed posts: mark each post once, find its media frame by geometry (the tallest
  // ancestor of the post's main photo or video that adds no header or action rows), and fit
  // provider pixel widths into the inset frame. Work is batched per frame and limited to posts
  // touched by a mutation or a width change; Instagram's own DOM is never moved or wrapped.
  if (id === 'instagram') {
    const posts = 'main article, [role="feed"] > [role="article"]';
    const excludedRoute = () => /^\/(?:reels?|stories|direct|accounts)(?:\/|$)/i.test(location.pathname);
    const isFeedPost = node => node.matches(posts) && !node.parentElement?.closest('article,[role="article"]') &&
      !node.closest('dialog,[role="dialog"],[aria-modal="true"],[data-quietfeed-reel-pager]') &&
      !['absolute', 'fixed'].includes(node.style.position);
    const pending = new Set();
    const widths = new WeakMap();
    let queued = false;
    const rect = node => node.getBoundingClientRect();
    const resize = window.ResizeObserver && new ResizeObserver(entries => {
      for (const { target, contentRect } of entries) {
        if (widths.get(target) === contentRect.width) continue;
        widths.set(target, contentRect.width);
        enqueue(target);
      }
    });
    function mark(node) {
      if (!node.hasAttribute('data-qf-ig-post')) {
        node.setAttribute('data-qf-ig-post', '');
        resize?.observe(node);
      }
      enqueue(node);
    }
    function enqueue(node) {
      pending.add(node);
      if (queued || document.hidden) return;
      queued = true;
      if (window.requestAnimationFrame) window.requestAnimationFrame(flush);
      else setTimeout(flush, 0);
    }
    // The post's own photo or video: wide relative to the card, never an avatar or header image.
    function mainMedia(post, width) {
      for (const node of post.querySelectorAll('img,video')) {
        if (node.closest('header,button,[role="button"]') || /profile picture/i.test(node.alt || '')) continue;
        const box = rect(node);
        if (box.width >= width * 0.5 && box.height > 0) return { node, box };
      }
      return null;
    }
    function frameFor(post, media) {
      let frame = media.node;
      while (frame.parentElement && frame.parentElement !== post &&
             rect(frame.parentElement).height <= media.box.height + 1.5) frame = frame.parentElement;
      return frame === media.node ? null : frame;
    }
    function flush() {
      queued = false;
      if (!window.document || document.hidden) { pending.clear(); return; }
      const route = excludedRoute();
      const writes = [];
      for (const post of pending) {
        if (!post.isConnected) { resize?.unobserve(post); continue; }
        if (route) continue;
        const card = rect(post);
        if (card.width < 120) continue;
        let frame = post.querySelector('[data-qf-ig-media]');
        const media = mainMedia(post, card.width);
        if (!frame && media) frame = frameFor(post, media);
        if (!frame) continue;
        // Ancestors between card and frame that the provider sized past the card (100vw, negative margins).
        const overflow = [];
        for (let node = frame.parentElement; node && node !== post; node = node.parentElement) {
          if (node.hasAttribute('data-qf-ig-overflow')) continue;
          const box = rect(node);
          if (box.left < card.left - 1 || box.right > card.right + 1) overflow.push(node);
        }
        // Scale only the subtree holding the media, and only for a provider pixel width wider than the frame.
        let target = media && media.node !== frame && frame.contains(media.node) ? media.node : null;
        while (target && target.parentElement !== frame) target = target.parentElement;
        let scale = '';
        if (target && media) {
          const current = parseFloat(target.style.getPropertyValue('--qf-ig-media-scale')) || 1;
          const natural = media.box.width / current;
          const ratio = frame.clientWidth / natural;
          if (ratio >= 0.7 && ratio < 0.995) scale = ratio.toFixed(4);
        }
        writes.push({ post, frame, overflow, target, scale, measured: !!media });
      }
      pending.clear();
      for (const { post, frame, overflow, target, scale, measured } of writes) {
        for (const stale of post.querySelectorAll('[data-qf-ig-media]')) if (stale !== frame) stale.removeAttribute('data-qf-ig-media');
        frame.setAttribute('data-qf-ig-media', '');
        overflow.forEach(node => node.setAttribute('data-qf-ig-overflow', ''));
        // A lazy image that has not laid out yet keeps the previous fit.
        if (!measured) continue;
        for (const fitted of frame.querySelectorAll('[data-qf-ig-fit]')) {
          if (fitted !== target || !scale) {
            fitted.removeAttribute('data-qf-ig-fit');
            fitted.style.removeProperty('--qf-ig-media-scale');
          }
        }
        if (target && scale && target.style.getPropertyValue('--qf-ig-media-scale') !== scale) {
          target.style.setProperty('--qf-ig-media-scale', scale);
          target.setAttribute('data-qf-ig-fit', '');
        }
      }
    }
    function discover(node) {
      if (node.nodeType !== 1) return;
      if (isFeedPost(node)) mark(node);
      else {
        const owner = node.closest('[data-qf-ig-post]');
        if (owner) { enqueue(owner); return; }
      }
      for (const found of node.querySelectorAll(posts)) if (isFeedPost(found)) mark(found);
    }
    discover(document.documentElement);
    const refresh = () => document.querySelectorAll('[data-qf-ig-post]').forEach(enqueue);
    window.addEventListener('pageshow', refresh);
    document.addEventListener('visibilitychange', () => { if (!document.hidden) { queued = false; refresh(); } });
    new MutationObserver(records => {
      if (!window.document) return;
      for (const record of records) {
        record.addedNodes.forEach(discover);
        // Recycled media inside a post (carousel slides, lazy video) re-checks only that post.
        if (!record.addedNodes.length && record.removedNodes.length) {
          const owner = record.target.closest?.('[data-qf-ig-post]');
          if (owner) enqueue(owner);
        }
      }
    }).observe(document.documentElement, { childList: true, subtree: true });
    // Regression audit for device checks (Web Inspector): reports geometry only, never content or URLs.
    window.__quietfeedInstagramCards = Object.freeze({
      audit() {
        const issues = [];
        const tolerance = 1;
        document.querySelectorAll('[data-qf-ig-post]').forEach((post, index) => {
          const card = rect(post);
          if (card.width === 0) return;
          const parent = post.parentElement ? rect(post.parentElement) : null;
          if (parent && Math.abs((card.left - parent.left) - (parent.right - card.right)) > tolerance) issues.push({ index, issue: 'card-off-center' });
          if (card.left < -tolerance || card.right > innerWidth + tolerance) issues.push({ index, issue: 'card-outside-viewport' });
          const frame = post.querySelector('[data-qf-ig-media]');
          if (!frame) return;
          const box = rect(frame);
          if (box.left < card.left - tolerance || box.right > card.right + tolerance ||
              box.top < card.top - tolerance || box.bottom > card.bottom + tolerance) issues.push({ index, issue: 'media-outside-card' });
          if (Math.abs((box.left - card.left) - (card.right - box.right)) > tolerance) issues.push({ index, issue: 'media-off-center' });
          for (const media of frame.querySelectorAll('img,video')) {
            const item = rect(media);
            // Off-screen carousel slides are translated sideways; only their width must fit.
            if (item.width > box.width + tolerance) { issues.push({ index, issue: 'media-wider-than-frame' }); break; }
          }
        });
        if (document.documentElement.scrollWidth > innerWidth + tolerance) issues.push({ index: -1, issue: 'horizontal-page-overflow' });
        return issues;
      }
    });
  }

  function sync() {
    lastPath = location.pathname + location.hash;
    let path;
    try { path = decodeURIComponent(location.pathname + '/' + location.hash); } catch { path = '/login'; }
    const blocked = /(?:^|\/)(?:login|log-in|signin|sign-in|signup|sign-up|auth|oauth2?|authorize|password|checkout|payment|register|callback|accounts?|billing|purchase|wallet|security|reset-password|messages|direct|chat|settings)(?:[/?#]|$)/i.test(path);
    document.documentElement.toggleAttribute('data-qf-short-video',
      /^\/(?:reels?|shorts)(?:\/|$)/i.test(location.pathname) || (id === 'tiktok' && /^\/(?:foryou|following|video|@[^/]+\/video)(?:\/|$)/i.test(location.pathname)) || (id === 'tiktok' && location.pathname === '/'));
    // Sample once per navigation. A transparent or unrecognised canvas keeps provider colours.
    const canvas = document.body && window.getComputedStyle?.(document.body).backgroundColor;
    const rgb = canvas && /^rgb[(](\d+),\s*(\d+),\s*(\d+)[)]$/.exec(canvas);
    document.documentElement.toggleAttribute('data-qf-pearl-light',
      !!rgb && rgb.slice(1).every(value => Number(value) > 215));
    const internationalPlayback = internationalCatalogue && /(?:^|\/)(?:watch|play|playback|player|live-tv|videos|clip)(?:\/|$)/i.test(location.pathname);
    const playbackRoute = (streamingCatalogue || regionalCatalogue) && /(?:^|\/)(?:watch|play|playback|player)(?:\/|$)/i.test(location.pathname);
    document.documentElement.toggleAttribute('data-qf-rounded-page',
      !blocked && !playbackRoute && !internationalPlayback && !document.fullscreenElement && !document.webkitFullscreenElement && !nativeVideo?.isConnected);
  }
  let nativeVideo;
  for (const event of ['pageshow', 'popstate', 'hashchange']) window.addEventListener(event, sync);
  for (const event of ['fullscreenchange', 'webkitfullscreenchange']) document.addEventListener(event, sync);
  document.addEventListener('webkitbeginfullscreen', e => { nativeVideo = e.target; sync(); }, true);
  document.addEventListener('webkitendfullscreen', () => { nativeVideo = null; sync(); }, true);
  // Observe route changes without wrapping the provider's history functions.
  let lastPath = location.pathname + location.hash;
  let routeSyncQueued = false;
  new MutationObserver(() => {
    if (!window.document || routeSyncQueued) return;
    if (lastPath === location.pathname + location.hash && !(nativeVideo && !nativeVideo.isConnected)) return;
    routeSyncQueued = true;
    const flush = () => {
      routeSyncQueued = false;
      if (!window.document) return;
      if (!nativeVideo?.isConnected) nativeVideo = null;
      sync();
    };
    if (document.hidden || !window.requestAnimationFrame) flush();
    else window.requestAnimationFrame(flush);
  }).observe(document.documentElement, { childList: true, subtree: true });
  sync();
})();
