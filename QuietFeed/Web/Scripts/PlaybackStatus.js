(function () {
  if (window.__quietfeedPlaybackStatus) return;
  window.__quietfeedPlaybackStatus = true;
  var lastTime = 0;
  var lastMetadataSignature = '';
  // The YouTube video whose title and artwork were last published.
  var describedVideo = null;
  var lastCompletionPosition = null;
  function validID(id) {
    return !!id && id.length <= 256 && id !== '.' && id !== '..' && /^[\p{L}\p{N}_.-]+$/u.test(id);
  }
  // Apply the library's secure content-link boundary to all identity
  // evidence. Do not resolve relative/malformed OG references or sign-in
  // destinations into plausible content IDs.
  function secureContentURL(value) {
    if (typeof value !== 'string' || !/^https:\/\/[^\/\s\\]/i.test(value) ||
        /[\x00-\x20\\]/.test(value)) return null;
    var url = new URL(value);
    if (url.protocol !== 'https:' || url.username || url.password || url.port ||
        /^(login|accounts|auth|signin)\./.test(url.hostname)) return null;
    var parts = url.pathname.split('/').filter(Boolean).map(decodeURIComponent);
    if (parts.some(part => /^(login|signin|sign-in|auth|oauth|authorize|password|checkout|callback)$/i.test(part)) ||
        Array.from(url.searchParams.keys()).some(name => /^(access_token|token|id_token|code|session|password)$/i.test(name))) return null;
    return url;
  }
  // Match recognized YouTube video identities in the shared library (including
  // Shorts, live, embed and short links). Tracking/playlist parameters do not
  // define identity, and absent or ambiguous references are not evidence.
  function youtubeContentKey(value) {
    try {
      var url = secureContentURL(value);
      if (!url) return null;
      var shortLink = url.hostname === 'youtu.be' || url.hostname === 'www.youtu.be';
      if (!shortLink && !/(^|\.)youtube\.com$/.test(url.hostname)) return null;
      var parts = url.pathname.split('/').filter(Boolean).map(decodeURIComponent);
      var provider = /(^|\.)music\.youtube\.com$/.test(url.hostname) ? 'youtube_music' : 'youtube';
      var key = null;
      if (shortLink) key = validID(parts[0]) ? 'video:' + parts[0] : null;
      else if (parts[0] === 'watch') {
        var ids = url.searchParams.getAll('v');
        key = ids.length === 1 && validID(ids[0]) ? 'video:' + ids[0] : null;
      } else key = contentAfter(url.pathname, ['shorts','live','embed'], 'video');
      return key ? provider + ':' + key : null;
    } catch (_) { return null; }
  }
  function metadata(media) {
    // A titled Music session is one coherent snapshot. Missing track fields
    // must not inherit the previous track's page author, artwork or album.
    var session = (location.hostname === 'music.youtube.com' || musicCatalogHost) &&
      navigator.mediaSession && navigator.mediaSession.metadata;
    var sessionTitle = typeof session?.title === 'string' ? session.title.trim() : '';
    var art = '';
    if (sessionTitle && session.artwork) {
      for (var i = session.artwork.length - 1; i >= 0; i--) {
        var src = session.artwork[i]?.src;
        if (typeof src === 'string' && src.trim()) { art = src.trim(); break; }
      }
    }
    var stalePage = false;
    if (!sessionTitle && (youtubeHost || socialPostHost || episodeMetadataHost || musicCatalogHost)) {
      var identity = youtubeHost ? youtubeContentKey : socialPostHost ? socialContentKey : musicCatalogHost ? musicCatalogKey : streamingContentKey;
      var currentID = identity(location.href);
      var declaredURL = document.querySelector('meta[property="og:url"]')?.content;
      var declaredID = null;
      // A relative or malformed Open Graph URL is not independent evidence
      // of page ownership. Only an explicit secure URL can contradict it.
      if (typeof declaredURL === 'string' && /^https:\/\//i.test(declaredURL.trim())) {
        declaredID = identity(declaredURL.trim());
      }
      // A cross-provider link or an unresolved share URL is not proof of
      // staleness. Compare only recognized identities within this provider.
      stalePage = !!(currentID && declaredID && currentID !== declaredID &&
        ((episodeMetadataHost || musicCatalogHost) ?
          // A series/episode or album/track can legitimately describe
          // different levels of the catalog. Compare like kinds only.
          currentID.split(':').slice(0, 2).join(':') === declaredID.split(':').slice(0, 2).join(':') :
          currentID.split(':')[0] === declaredID.split(':')[0]));
    }
    // While explicit page identity disagrees, do not attach its descriptive
    // fields to the new video. Keep status/progress reporting independent.
    var title = sessionTitle || (stalePage ? '' : document.querySelector('meta[property="og:title"]')?.content || document.title || '');
    var thumbnail = sessionTitle ? art : (stalePage ? '' : document.querySelector('meta[property="og:image"]')?.content || '');
    var creator = sessionTitle ? (typeof session.artist === 'string' ? session.artist.trim() : '') :
      (stalePage ? '' : document.querySelector('meta[name="author"]')?.content || '');
    // Album is shown only in the transient now-playing state.
    var album = sessionTitle && typeof session.album === 'string' ? session.album.trim().slice(0, 180) : '';
    // Same-document YouTube navigation changes the URL before the title and
    // artwork. Without contradicting Open Graph evidence, the previous video's
    // title could be saved under the new video, so Resume would open a
    // different video than its label. Withhold a title or artwork that still
    // belongs to the last video until the page replaces it.
    if (youtubeHost && !sessionTitle) {
      var titleKey = youtubeContentKey(location.href);
      if (titleKey) {
        // Each field is checked on its own: the title can update before the artwork.
        if (describedVideo?.key !== titleKey) {
          describedVideo = { key: titleKey, title: '', thumbnail: '',
            staleTitle: describedVideo?.title || '', staleThumbnail: describedVideo?.thumbnail || '' };
        }
        if (title === describedVideo.staleTitle) title = '';
        if (thumbnail === describedVideo.staleThumbnail) thumbnail = '';
        if (title) describedVideo.title = title;
        if (thumbnail) describedVideo.thumbnail = thumbnail;
      }
    }
    var duration = media && isFinite(media.duration) && media.duration > 0 ? media.duration : 0;
    var type = media && media.tagName === 'AUDIO' ? 'audio' : 'video';
    var signature = JSON.stringify([location.href, title, thumbnail, creator, album, Math.round(duration), type]);
    if (signature === lastMetadataSignature) return null;
    return { signature: signature, value: { url: location.href, title: title, thumbnail: thumbnail,
      creator: creator, album: album, duration: duration, mediaType: type } };
  }
  // A feed can keep the previous video in the DOM after the next one starts.
  // Only a real playing event can take over from a still-playing element.
  var activeMedia;
  // Social post routes can change while the old inline video remains connected.
  // Scope this guard to the reviewed providers; continuous music/watch sessions
  // may intentionally keep playing through URL changes.
  function socialProvider(host) {
    if (/(^|\.)facebook\.com$/.test(host)) return 'facebook';
    if (/(^|\.)instagram\.com$/.test(host)) return 'instagram';
    if (/(^|\.)(x\.com|twitter\.com)$/.test(host)) return 'x';
    if (/(^|\.)(threads\.net|threads\.com)$/.test(host)) return 'threads';
    if (/(^|\.)reddit\.com$/.test(host) || host === 'redd.it') return 'reddit';
    if (/(^|\.)tiktok\.com$/.test(host)) return 'tiktok';
    if (/(^|\.)linkedin\.com$/.test(host)) return 'linkedin';
    return null;
  }
  var socialPostHost = !!socialProvider(location.hostname);
  // The reviewed streaming providers also retain the previous episode player
  // during same-document navigation. Prime's episode/ASIN query can identify
  // a different title even when its pathname does not change.
  function primeProvider(host) {
    // The more-specific Amazon Music host belongs to the music provider,
    // not the broader Prime/Amazon domain family.
    return !/(^|\.)music\.amazon\.com$/.test(host) &&
      /(^|\.)(primevideo\.com|amazon\.(com|co\.uk|de|fr|it|es|in|ca|com\.au|co\.jp|com\.br|com\.mx|nl))$/.test(host);
  }
  var primeHost = primeProvider(location.hostname);
  function episodeProvider(host) {
    if (/(^|\.)netflix\.com$/.test(host)) return 'netflix';
    if (primeProvider(host)) return 'amazon_prime';
    if (/(^|\.)disneyplus\.com$/.test(host)) return 'disney_plus';
    if (/(^|\.)hulu\.com$/.test(host)) return 'hulu';
    if (/(^|\.)(hbomax\.com|max\.com)$/.test(host)) return 'hbo_max';
    if (/(^|\.)paramountplus\.com$/.test(host)) return 'paramount_plus';
    if (/(^|\.)peacocktv\.com$/.test(host)) return 'peacock';
    if (/(^|\.)aha\.video$/.test(host)) return 'aha';
    if (/(^|\.)etvwin\.com$/.test(host)) return 'etv_win';
    if (/(^|\.)sunnxt\.com$/.test(host)) return 'sun_nxt';
    if (/(^|\.)zee5\.com$/.test(host)) return 'zee5';
    if (/(^|\.)tv\.apple\.com$/.test(host)) return 'apple_tv';
    if (/(^|\.)crunchyroll\.com$/.test(host)) return 'crunchyroll';
    if (/(^|\.)tubitv\.com$/.test(host)) return 'tubi';
    if (/(^|\.)pluto\.tv$/.test(host)) return 'pluto_tv';
    if (/(^|\.)twitch\.tv$/.test(host)) return 'twitch';
    return null;
  }
  function musicCatalogProvider(host) {
    if (host === 'open.spotify.com') return 'spotify';
    if (/(^|\.)pandora\.com$/.test(host)) return 'pandora';
    if (/(^|\.)music\.amazon\.com$/.test(host)) return 'amazon_music';
    return null;
  }
  var musicCatalogHost = !!musicCatalogProvider(location.hostname);
  var episodeMetadataHost = !!episodeProvider(location.hostname);
  var tubiHost = /(^|\.)tubitv\.com$/.test(location.hostname);
  var plutoHost = /(^|\.)pluto\.tv$/.test(location.hostname);
  var liveGuideHost = tubiHost || plutoHost;
  // Regional VOD providers use full content paths (including series parents).
  // Keep the pathname guard when returning to their catalog as well.
  var regionalVodHost = /(^|\.)(aha\.video|etvwin\.com|sunnxt\.com|zee5\.com)$/.test(location.hostname);
  var appleTVHost = /(^|\.)tv\.apple\.com$/.test(location.hostname);
  var crunchyrollHost = /(^|\.)crunchyroll\.com$/.test(location.hostname);
  var twitchHost = /(^|\.)twitch\.tv$/.test(location.hostname);
  var streamingHost = episodeMetadataHost || liveGuideHost || regionalVodHost || appleTVHost || crunchyrollHost || twitchHost;
  var routeOwnedHost = socialPostHost || streamingHost;
  var activeRouteKey = null;
  var activeYoutubeKey = null;
  // A completion can authorize one queue countdown. Keep page and media identity
  // in the document. Only an opaque request ID crosses the bridge.
  var queueEnd = null;
  // Keep the media URL in this document. Progress alone cannot prove a new
  // source started, even when YouTube reuses the same element and watch URL.
  var queuePlaying = null;
  let restoreAllowed = false;
  let programmeStarted = false;
  let restoreKey = null;
  let preRollProgress = null;
  // A play request may buffer, fail or be cancelled before another playing
  // event arrives. Invalidate the old token first, even if the bridge is gone.
  function cancelCountdown() {
    if (!queueEnd) return;
    const token = queueEnd.id;
    queueEnd = null;
    try {
      window.webkit.messageHandlers.stillfeed.postMessage({type:'queueCancelled', token});
    } catch (_) { /* Native readiness still checks the revoked token. */ }
  }
  function revokeQueuePresentation() {
    restoreAllowed = false;
    preRollProgress = null;
    cancelCountdown();
  }
  function checkQueueRoute() {
    if ((restoreAllowed && youtubeContentKey(location.href) !== restoreKey) ||
        (queueEnd && queueEnd.page !== location.href)) revokeQueuePresentation();
  }
  function matchesQueuePlayback(v) {
    return !!queuePlaying && queuePlaying.owner === activeMedia &&
      queuePlaying.source === v?.currentSrc && queuePlaying.key === activeYoutubeKey;
  }
  function watchPlayer(v) {
    return v?.isConnected && v.tagName === 'VIDEO' && v.currentSrc &&
      v.closest('#movie_player, #player, ytm-player') &&
      location.pathname === '/watch' && activeYoutubeKey && !markedPreview(v);
  }
  function queuePlayer(v) {
    return watchPlayer(v) && !v.closest('.ad-showing,.ad-interrupting');
  }
  // This signal can only keep an existing native deadline alive. It never
  // requests fullscreen, changes media playback or sends the source URL.
  function waitingForProgramme(v) {
    return restoreAllowed && !programmeStarted && window.__qfInWindowVideo === true &&
      activeMedia?.deref() === v && watchPlayer(v) && !!v.closest('.ad-showing,.ad-interrupting') &&
      !v.paused && !v.ended && !v.error && !v.seeking && !document.hidden &&
      youtubeContentKey(location.href) === activeYoutubeKey && !document.pictureInPictureElement &&
      !document.fullscreenElement && !shownModal() && !competingPlayback(v);
  }
  // A stalled player can emit repeated playing/timeupdate events. Only a real
  // start can establish a source, then renew only beyond its previous position.
  function advancingPreRoll(v, progress) {
    if (!waitingForProgramme(v) || !Number.isFinite(v.currentTime) || v.currentTime < 0) return false;
    if (!preRollProgress || preRollProgress.owner !== activeMedia || preRollProgress.source !== v.currentSrc) {
      if (progress) return false;
      preRollProgress = {owner:activeMedia, source:v.currentSrc, position:v.currentTime};
      return true;
    }
    if (v.currentTime <= preRollProgress.position) return false;
    preRollProgress.position = v.currentTime;
    return true;
  }
  function competingPlayback(v) {
    return Array.from(document.querySelectorAll('video,audio')).some(other =>
      other !== v && !other.paused && !other.ended && !other.error);
  }
  function queueEligible(v) {
    return matchesQueuePlayback(v) && queuePlayer(v) && v.ended && !v.error && !v.loop &&
      !v.seeking && Number.isFinite(v.duration) && v.duration > 0 &&
      Math.abs(v.duration - v.currentTime) <= 1 && youtubeContentKey(location.href) === activeYoutubeKey &&
      !v.closest('.ytp-live') && !document.pictureInPictureElement && (!document.fullscreenElement ||
        window.__quietfeedInWindowFullscreen?.ownsQueueVideo?.(v) === true) &&
      !shownModal() && !competingPlayback(v);
  }
  function canRestoreQueue(v) {
    return matchesQueuePlayback(v) && queuePlayer(v) && !v.paused && !v.ended && !v.error &&
      !v.seeking && !document.hidden && youtubeContentKey(location.href) === activeYoutubeKey &&
      !document.pictureInPictureElement && !document.fullscreenElement && !shownModal() &&
      !competingPlayback(v);
  }
  if (['m.youtube.com','www.youtube.com','youtube.com'].includes(location.hostname)) {
    // A queued WKNavigation commits a fresh document. Once the user has chosen
    // a presentation, a late native callback must never reopen fullscreen here.
    restoreKey = youtubeContentKey(location.href);
    restoreAllowed = location.pathname === '/watch' && !!restoreKey;
    // Stop the completed video's countdown without blocking a future
    // presentation requested by a different queued navigation.
    document.addEventListener('yt-navigate-start', cancelCountdown, true);
    document.addEventListener('quietfeed-timeline-press', e => {
      const owner = queueEnd?.owner.deref();
      if (owner && queueEnd.fullscreen && owner.closest('.quietfeed-in-window-fullscreen') === e.target)
        cancelCountdown();
    }, true);
    document.addEventListener('seeking', e => {
      if (queueEnd?.owner.deref() === e.target) cancelCountdown();
    }, true);
    document.addEventListener('play', e => {
      if (!queueEnd) return;
      const owner = queueEnd.owner.deref();
      const next = e.target;
      const player = owner?.closest('#movie_player, #player, ytm-player');
      if (next === owner || (player?.contains(next) && next.tagName === 'VIDEO' &&
          !markedPreview(next) && !next.closest('[hidden],[inert],[aria-hidden="true"]'))) {
        cancelCountdown();
      }
    }, true);
    window.addEventListener('popstate', checkQueueRoute);
    document.addEventListener('yt-navigate-finish', checkQueueRoute, true);
    for (const event of ['fullscreenchange', 'webkitfullscreenchange', 'webkitbeginfullscreen',
                         'webkitendfullscreen', 'enterpictureinpicture', 'leavepictureinpicture'])
      document.addEventListener(event, revokeQueuePresentation, true);
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) revokeQueuePresentation();
    }, true);
    window.addEventListener('pagehide', revokeQueuePresentation);
    window.__quietfeedRestoreQueueFullscreen = function (page) {
      if (!restoreAllowed) return false;
      restoreAllowed = false;
      const v = activeMedia?.deref();
      if (location.href !== page || !canRestoreQueue(v)) return false;
      return window.__quietfeedInWindowFullscreen?.enterQueuedVideo?.(v) === true;
    };
    window.__quietfeedQueueReady = function (id) {
      const end = queueEnd;
      const video = activeMedia?.deref();
      return !!end && end.id === id && end.page === location.href && video &&
        end.fullscreen === document.fullscreenElement && end.owner === activeMedia && end.source === video.currentSrc && !!queueEligible(video);
    };
    window.__quietfeedReplayEnded = async function (id) {
      if (!window.__quietfeedQueueReady(id) || document.hidden) return false;
      const video = activeMedia.deref();
      if (!video.seekable.length || video.seekable.start(0) > 0 || video.seekable.end(0) <= 0) return false;
      queueEnd = null;
      try {
        video.currentTime = 0;
        await video.play();
        return true;
      } catch (_) { return false; }
    };
  }
  var youtubeHost = /(^|\.)youtube\.com$/.test(location.hostname);
  // Match the ID-after-marker form used by WatchLaterHandoff. The
  // last marker and its kind are significant; the trailing display slug is not.
  function contentAfter(path, markers, kind) {
    var parts;
    try { parts = path.split('/').filter(Boolean).map(decodeURIComponent); }
    catch (_) { return null; }
    for (var i = parts.length - 1; i >= 0; i--) {
      if (markers.indexOf(parts[i]) === -1) continue;
      var id = parts[i + 1];
      return validID(id) ? (kind || parts[i]) + ':' + id : null;
    }
    return null;
  }
  // Some providers reuse episode slugs within different parent series.
  // Keep the entire validated tail after the first marker, like the library.
  function contentTail(parts, markers) {
    var start = parts.findIndex(part => markers.includes(part));
    if (start === -1 || start + 1 >= parts.length) return null;
    var tail = parts.slice(start+1);
    return tail.every(validID) ? parts[start] + ':' + tail.join('/') : null;
  }
  // Catalog identity is evidence about page descriptions, not the track
  // currently playing in a retained music dock. Do not route-bind music.
  function musicCatalogKey(value) {
    try {
      var url = secureContentURL(value);
      if (!url) return null;
      var provider = musicCatalogProvider(url.hostname);
      var key = null;
      if (provider === 'spotify') key = contentAfter(url.pathname, ['track','episode','show','album','playlist']);
      if (provider === 'pandora') key = contentTail(url.pathname.split('/').filter(Boolean).map(decodeURIComponent),
        ['track','station','podcast','artist']);
      if (provider === 'amazon_music') {
        var ids = url.searchParams.getAll('trackAsin');
        if (ids.length) {
          if (ids.length !== 1 || !validID(ids[0])) return null;
          key = 'tracks:' + ids[0];
        } else key = contentAfter(url.pathname, ['albums','tracks','playlists','podcasts']);
      }
      return key ? provider + ':' + key : null;
    } catch (_) { return null; }
  }
  // Align these known route shapes with SharedWatchLaterValidator. Slugs,
  // author names and tracking do not define identity; distinct kinds do.
  function socialContentKey(value) {
    try {
      var url = secureContentURL(value);
      if (!url) return null;
      var provider = socialProvider(url.hostname);
      var key = null;
      switch (provider) {
        case 'facebook':
          var first = decodeURIComponent(url.pathname.split('/').filter(Boolean)[0] || '');
          if (first === 'watch' || first === 'video.php') {
            var ids = url.searchParams.getAll('v');
            key = ids.length === 1 && validID(ids[0]) ? 'video:' + ids[0] : null;
          } else {
            key = contentAfter(url.pathname, ['videos','reel'], 'video') || contentAfter(url.pathname, ['posts']);
          }
          break;
        case 'instagram':
          key = contentAfter(url.pathname, ['p','reel','tv']);
          break;
        case 'x':
          key = contentAfter(url.pathname, ['status','statuses'], 'status');
          break;
        case 'threads':
          key = contentAfter(url.pathname, ['post']);
          break;
        case 'reddit':
          if (url.hostname === 'redd.it') {
            var post = decodeURIComponent(url.pathname.split('/').filter(Boolean)[0] || '');
            key = validID(post) ? 'post:' + post : null;
          } else key = contentAfter(url.pathname, ['comments'], 'post');
          break;
        case 'tiktok':
          key = contentAfter(url.pathname, ['video','photo']);
          break;
        case 'linkedin':
          var parts = url.pathname.split('/').filter(Boolean).map(decodeURIComponent);
          var last = parts[parts.length - 1] || '';
          var prefix = 'urn:li:activity:';
          if (last.startsWith(prefix)) {
            var activity = last.slice(prefix.length);
            key = validID(activity) ? 'activity:' + activity : null;
          } else key = contentAfter(url.pathname, ['posts']);
          break;
      }
      return key ? provider + ':' + key : null;
    } catch (_) { return null; }
  }
  // Recognize the same content shapes as SharedWatchLaterValidator. These
  // keys stay in the page; never expose query values or IDs in diagnostics.
  function streamingContentKey(value) {
    try {
      var url = secureContentURL(value);
      if (!url) return null;
      var provider = episodeProvider(url.hostname);
      var parts = url.pathname.split('/').filter(Boolean).map(decodeURIComponent);
      var key = null;
      if (provider === 'netflix') key = contentAfter(url.pathname, ['watch', 'title'], 'watch');
      if (provider === 'amazon_prime') {
        var episodes = url.searchParams.getAll('episodeId'), asins = url.searchParams.getAll('asin');
        // Duplicates or malformed IDs are ambiguous, not proof of identity.
        if (episodes.length > 1 || asins.length > 1) return null;
        if (episodes.length) key = validID(episodes[0]) ? 'episode:' + episodes[0] : null;
        else if (asins.length) key = validID(asins[0]) ? 'title:' + asins[0] : null;
        else {
          var i = parts.findIndex(part => part === 'detail' || part === 'dp');
          if (i !== -1) {
            var id = parts[i+1];
            if (parts[i] === 'detail' && parts[i+2]?.length >= 10) id = parts[i+2];
            if (validID(id)) key = 'title:' + id;
          }
        }
      }
      if (provider === 'disney_plus') key = contentTail(parts, ['play','video','movies','series']);
      if (provider === 'hulu') key = contentAfter(url.pathname, ['watch','movie','series']);
      if (provider === 'hbo_max') key = contentTail(parts, ['video','movie','episode','feature']);
      if (provider === 'paramount_plus') key = contentAfter(url.pathname, ['video','movies']);
      if (provider === 'peacock') key = contentTail(parts, ['watch','playback']);
      if (provider === 'aha') key = contentTail(parts, ['movie','episode','webseries']);
      if (provider === 'etv_win') key = contentTail(parts, ['movies','episodes','shows']);
      if (provider === 'sun_nxt') key = contentTail(parts, ['movie','episode','detail']);
      if (provider === 'zee5') key = contentTail(parts, ['movies','tv-shows','web-series','videos']);
      if (provider === 'apple_tv') key = contentTail(parts, ['movie','episode','show']);
      if (provider === 'crunchyroll') key = contentAfter(url.pathname, ['watch','series']);
      if (provider === 'tubi') key = contentAfter(url.pathname, ['movies','tv-shows']);
      if (provider === 'pluto_tv') key = contentAfter(url.pathname, ['live-tv','movies','episodes']);
      if (provider === 'twitch') key = url.hostname === 'clips.twitch.tv' ?
        (validID(parts[0]) ? 'clip:' + parts[0] : null) : contentAfter(url.pathname, ['videos','clip']);
      return provider && key ? provider + ':' + key : null;
    } catch (_) { return null; }
  }
  function routeKey() {
    var path = location.pathname.replace(/\/+$/, '') || '/';
    if (socialPostHost) return socialContentKey(location.href) || path;
    if (episodeMetadataHost && !liveGuideHost && !twitchHost) {
      var content = streamingContentKey(location.href);
      if (content) return content;
    }
    if (liveGuideHost) {
      // A guide or catalogue without a known media ID need not replace a live player.
      return contentAfter(path, tubiHost ? ['movies', 'tv-shows'] : ['live-tv', 'movies', 'episodes']);
    }
    // A watch/series slug change is not a new title; an unrecognized catalog
    // still changes the route and must not inherit stale episode events.
    if (crunchyrollHost) return contentAfter(path, ['watch', 'series']) || path;
    // Twitch's recognized VOD and channel-clip IDs are independent of display
    // slugs. Live channels, standalone clip URLs and browse pages use the path;
    // same-page chat, tracking and fragment changes do not replace a stream.
    if (twitchHost) return location.hostname === 'clips.twitch.tv' ? path :
      contentAfter(path, ['videos', 'clip']) || path;
    if (!primeHost) return path;
    var query = new URLSearchParams(location.search);
    // Preserve the full ambiguous identity-query shape instead of trusting
    // the first duplicate. Ordinary tracking queries remain irrelevant.
    return JSON.stringify([path, query.getAll('episodeId'), query.getAll('asin')]);
  }
  function changedRoute(key) {
    return routeOwnedHost && activeRouteKey !== null && activeRouteKey !== key &&
      (!liveGuideHost || key !== null);
  }
  function markedPreview(media) {
    return !!media.closest('[data-preview="true"],[data-testid="preview"]');
  }
  function eligiblePostPlayer(media) {
    if (media.closest('[hidden],[inert],[aria-hidden="true"]')) return false;
    for (var node = media; node; node = node.parentElement) {
      var style = getComputedStyle(node);
      if (style.display === 'none' || style.visibility === 'hidden' ||
          style.visibility === 'collapse' || style.opacity === '0') return false;
    }
    return true;
  }
  // Only describe an actual routed video. A video element alone (including an
  // audio-only music player or a preview) does not establish video support.
  function availableVideo(media) {
    return !!(media?.isConnected && media.tagName === 'VIDEO' && media.videoWidth > 0 &&
      media.videoHeight > 0 && !media.ended && !media.error && !media.disableRemotePlayback &&
      media.webkitWirelessVideoPlaybackDisabled !== true &&
      !media.closest('.ad-showing,.ad-interrupting,[data-preview="true"],[data-testid="preview"]'));
  }
  function routedVideo(media) {
    return availableVideo(media) && media.webkitCurrentPlaybackTargetIsWireless === true;
  }
  function reportRoute(media, reset) {
    if (!media || activeMedia?.deref() !== media) return;
    if (changedRoute(routeKey()) && !reset) return;
    try {
      window.webkit.messageHandlers.stillfeed.postMessage({
        type: 'airPlayVideoStatus', available: !reset && availableVideo(media), routed: !reset && routedVideo(media)
      });
    } catch (_) {}
  }
  function send(status, media, progress) {
    if (!(media instanceof HTMLMediaElement) || !media.isConnected) return;
    var pin = window.__quietFeedMiniVideo;
    var pinned = pin?.element?.deref?.();
    // The mini-player bridge invalidates its pin on a reload. It may still be
    // present while native recovery expands the page; do not let it block a
    // new playback owner after its source or document route changes.
    if (!pinned?.isConnected || pin.invalidated || pin.url !== location.href ||
        pin.source !== pinned.currentSrc || ((streamingHost || musicCatalogHost) && markedPreview(pinned))) pinned = null;
    var active = activeMedia?.deref();
    // The provider may recycle our old player into a marked preview without
    // emitting any events on it. Check the owner before considering a
    // replacement, even when its mini-player pin has not yet been cleared.
    if ((streamingHost || musicCatalogHost) && active && markedPreview(active)) {
      reportRoute(active, true);
      activeMedia = undefined;
      active = undefined;
      activeYoutubeKey = null;
      lastTime = 0;
      lastMetadataSignature = '';
      lastCompletionPosition = null;
    }
    if (pinned && pinned !== media) return;
    // A feed preview can start while the main watch/music player is retained.
    // Keep it from taking over status without altering provider playback.
    if ((streamingHost || musicCatalogHost) && markedPreview(media)) return;
    if (youtubeHost && media !== active && media !== pinned && markedPreview(media)) return;
    // A delayed pause or playing event can arrive after media failure as
    // well as a late timeupdate. Only a cleared error permits resumed/paused
    // playback; an errored contender must not establish ownership either.
    if (media.error && (status === 'playing' || status === 'paused')) return;
    // Terminal media cannot be buffering.
    if (status === 'buffering' && (media.error || media.ended)) return;
    // Failure/buffering events can arrive before any player has established
    // ownership. With competing elements, don't attribute a startup failure
    // to the programme; keep the sole-player and valid pinned-player paths.
    if (status === 'buffering' || status === 'error') {
      if (markedPreview(media) || media.closest('.ad-showing,.ad-interrupting')) return;
      if (!active?.isConnected && media !== pinned &&
          document.querySelectorAll('video,audio').length !== 1) return;
    }
    var currentRouteKey = routeOwnedHost ? routeKey() : null;
    var pathChanged = changedRoute(currentRouteKey);
    // An ended event may follow a throttled timeupdate and media.paused can
    // still be false. Report the observed final position as stopped, only for
    // the established owner on the same route; never adopt media at its end.
    var completion = media.ended && !media.error &&
      (status === 'ended' || status === 'playing' || status === 'paused');
    // Shorts can retain multiple mounted players while swiping. A delayed
    // pause or progress event from the previous clip must not update the new one.
    var shorts = youtubeHost && location.pathname.startsWith('/shorts/');
    if (shorts && (media.closest('[hidden],[inert],[aria-hidden="true"]') ||
        (status === 'playing' && !progress && !eligiblePostPlayer(media)))) return;
    // Avoid reparsing the watch URL on each ordinary retained-owner timeupdate.
    var currentYoutubeKey = youtubeHost && (shorts || completion || active !== media ||
      (!progress && status === 'playing')) ? youtubeContentKey(location.href) : null;
    if (shorts && activeYoutubeKey && currentYoutubeKey && activeYoutubeKey !== currentYoutubeKey) {
      if (status !== 'playing' || progress || completion) return;
      lastTime = 0;
      lastMetadataSignature = '';
      lastCompletionPosition = null;
    }
    if (status === 'ended' && !completion) return;
    if (completion) {
      if (active !== media || pathChanged ||
          (activeYoutubeKey && currentYoutubeKey && activeYoutubeKey !== currentYoutubeKey) || markedPreview(media) ||
          media.closest('.ad-showing,.ad-interrupting') ||
          !Number.isFinite(media.currentTime) || media.currentTime < 0 ||
          lastCompletionPosition === media.currentTime) return;
      status = 'paused';
      progress = false;
    }
    // Preserve the existing sole-replacement startup diagnostics when the
    // old streaming player is detached. While it is retained, require a new
    // actual playing event rather than relabel its late progress as a new title.
    if (pathChanged && (socialPostHost || active?.isConnected) &&
        (status !== 'playing' || progress)) return;
    if (active !== media || pathChanged) {
      // An actual playing event can take over; progress can recover ownership
      // only when the previous owner is no longer running. A sibling's pause,
      // buffering or error must not overwrite even a paused owner's state.
      var ownerRunning = active?.isConnected && !active.paused && !active.ended && !active.error;
      var mayTakeOver = status === 'playing' &&
        (!progress || (!ownerRunning && !media.paused && !media.ended && !media.error));
      if (media === pinned || mayTakeOver) {
        // Check visibility only on potential takeover, not on every retained
        // player's progress event. Never displace a visible dialog with a hidden player.
        var checkVisibility = socialPostHost || (streamingHost && active !== media &&
          (active?.isConnected || document.querySelectorAll('video,audio').length > 1));
        if (checkVisibility && media !== pinned && !eligiblePostPlayer(media)) return;
        activeMedia = new WeakRef(media);
        activeYoutubeKey = currentYoutubeKey;
        if (routeOwnedHost) activeRouteKey = currentRouteKey;
        lastTime = 0;
        lastMetadataSignature = '';
        lastCompletionPosition = null;
      } else if (activeMedia) {
        // Preserve startup diagnostics for a sole replacement after removal of
        // the original. With multiple retained players, wait for real playback.
        if (active?.isConnected || progress || status === 'paused' ||
            document.querySelectorAll('video,audio').length !== 1) return;
      } else if (progress && document.querySelectorAll('video,audio').length !== 1) {
        return;
      }
    }
    // Continuous watch/music progress must still work during browsing. Only a
    // new actual playing event (or a replacement owner) confirms a new known
    // video identity for subsequent terminal history reporting.
    if (!completion && !progress && status === 'playing' && currentYoutubeKey &&
        activeMedia?.deref() === media) activeYoutubeKey = currentYoutubeKey;
    // Replaying or seeking away from the ended state starts a fresh interval.
    if (!completion && !media.ended && activeMedia?.deref() === media &&
        lastCompletionPosition !== null) {
      lastCompletionPosition = null;
      lastTime = 0;
    }
    // Rejected updates must not consume the current player's reporting interval.
    if (progress) {
      var now = Date.now();
      if (now - lastTime < 5000) return;
      lastTime = now;
    }
    if (routeOwnedHost && activeRouteKey === null) activeRouteKey = currentRouteKey;
    try {
      var pageMetadata = metadata(media);
      var queueFullscreenReady = false;
      if (window.__quietfeedQueueReady && status === 'playing' && !progress && activeMedia?.deref() === media) {
        queuePlaying = queuePlayer(media) && !media.paused && !media.error && !media.ended
          ? {owner: activeMedia, source: media.currentSrc, key: activeYoutubeKey} : null;
        if (restoreAllowed && activeYoutubeKey !== restoreKey) revokeQueuePresentation();
        if (queuePlaying) {
          programmeStarted = true;
          preRollProgress = null;
        }
        queueFullscreenReady = restoreAllowed && window.__qfInWindowVideo === true && canRestoreQueue(media);
      }
      var errorCode = status === 'error' ? media.error?.code : 0;
      queueEnd = null;
      if (completion && window.__quietfeedQueueReady && queueEligible(media) && window.crypto?.randomUUID) {
        queueEnd = {id: window.crypto.randomUUID(), owner: activeMedia, fullscreen: document.fullscreenElement, source: media.currentSrc, page: location.href};
      }
      window.webkit.messageHandlers.stillfeed.postMessage({
        type: 'playbackStatus', status: status,
        ...(status === 'playing' && advancingPreRoll(media, progress) ? {queuePreRoll:true} : {}),
        ...(queueFullscreenReady ? {queueFullscreenReady:true} : {}),
        ...(queueEnd ? {queueCompletion:queueEnd.id} : {}),
        position: media && isFinite(media.currentTime) ? media.currentTime : 0,
        duration: media && isFinite(media.duration) && media.duration > 0 ? media.duration : 0,
        paused: completion || media.paused,
        airPlayVideoAvailable: activeMedia?.deref() === media && availableVideo(media),
        airPlayVideoRouted: activeMedia?.deref() === media && routedVideo(media),
        // Standard MediaError code (1-4) only; never the message, which can carry URLs.
        errorCode: [1, 2, 3, 4].includes(errorCode) ? errorCode : 0,
        metadata: pageMetadata?.value ?? null
      });
      // A transient delivery failure must not consume a fresh snapshot.
      if (pageMetadata) lastMetadataSignature = pageMetadata.signature;
      if (completion) lastCompletionPosition = media.currentTime;
    } catch (e) {}
  }
  document.addEventListener('webkitcurrentplaybacktargetiswirelesschanged', function (e) {
    reportRoute(e.target, false);
  }, true);
  ['loadstart', 'emptied', 'ended'].forEach(function (name) {
    document.addEventListener(name, function (e) {
      if (activeMedia?.deref() === e.target && name !== 'ended') {
        cancelCountdown();
        queuePlaying = null;
        preRollProgress = null;
        // Reused elements get a fresh reporting interval and metadata even if
        // the provider keeps the same page URL and title.
        lastTime = 0;
        lastMetadataSignature = '';
        lastCompletionPosition = null;
      }
      if (name === 'ended') send('ended', e.target);
      reportRoute(e.target, true);
    }, true);
  });
  window.addEventListener('pagehide', function () { queueEnd = null; reportRoute(activeMedia?.deref(), true); });
  document.addEventListener('waiting', function (e) { send('buffering', e.target); }, true);
  document.addEventListener('stalled', function (e) { send('buffering', e.target); }, true);
  document.addEventListener('playing', function (e) { send('playing', e.target); }, true);
  document.addEventListener('pause', function (e) { send('paused', e.target); }, true);
  document.addEventListener('error', function (e) {
    if (e.target && /^(VIDEO|AUDIO)$/.test(e.target.tagName || '')) send('error', e.target);
  }, true);
  document.addEventListener('timeupdate', function (e) {
    send(e.target.paused ? 'paused' : 'playing', e.target, true);
  }, true);
})();
