(function () {
  if (window.__quietfeedPlaybackStatus) return;
  window.__quietfeedPlaybackStatus = true;
  var lastTime = 0;
  var lastMetadataSignature = '';
  function metadata(media) {
    // YouTube Music keeps its document title as "YouTube Music" while a track plays, so the
    // track comes from the page's Media Session there. Other sites keep the page metadata.
    var session = location.hostname === 'music.youtube.com' && navigator.mediaSession && navigator.mediaSession.metadata;
    var art = session && session.artwork && session.artwork.length ? session.artwork[session.artwork.length - 1].src : '';
    var title = (session && session.title) || document.querySelector('meta[property="og:title"]')?.content || document.title || '';
    var thumbnail = art || document.querySelector('meta[property="og:image"]')?.content || '';
    var creator = (session && session.artist) || document.querySelector('meta[name="author"]')?.content || '';
    // Album is shown only in the transient now-playing state; the page's metadata never carries it.
    var album = session && typeof session.album === 'string' ? session.album.trim().slice(0, 180) : '';
    var duration = media && isFinite(media.duration) && media.duration > 0 ? media.duration : 0;
    var type = media && media.tagName === 'AUDIO' ? 'audio' : 'video';
    var signature = [location.href, title, thumbnail, creator, album, Math.round(duration), type].join('|');
    if (signature === lastMetadataSignature) return null;
    lastMetadataSignature = signature;
    return { url: location.href, title: title, thumbnail: thumbnail,
      creator: creator, album: album, duration: duration, mediaType: type };
  }
  // A feed can keep the previous video in the DOM after the next one starts.
  // Only a real playing event can take over from a still-playing element.
  var activeMedia;
  function send(status, media, progress) {
    if (!(media instanceof HTMLMediaElement)) return;
    var pinned = window.__quietFeedMiniVideo?.element?.deref?.();
    if (pinned?.isConnected && pinned !== media) return;
    var active = activeMedia?.deref();
    if (active !== media) {
      if (!pinned?.isConnected && active?.isConnected && !active.paused && !active.ended && !active.error &&
          (progress || status !== 'playing')) return;
      if (status === 'playing' || media === pinned) {
        activeMedia = new WeakRef(media);
        lastTime = 0;
      }
    }
    // Rejected updates must not consume the current player's reporting interval.
    if (progress) {
      var now = Date.now();
      if (now - lastTime < 5000) return;
      lastTime = now;
    }
    try {
      var pageMetadata = metadata(media);
      window.webkit.messageHandlers.stillfeed.postMessage({
        type: 'playbackStatus', status: status,
        position: media && isFinite(media.currentTime) ? media.currentTime : 0,
        duration: media && isFinite(media.duration) && media.duration > 0 ? media.duration : 0,
        paused: media ? media.paused : true,
        // Standard MediaError code (1-4) only; never the message, which can carry URLs.
        errorCode: status === 'error' && media && media.error ? media.error.code : 0,
        metadata: pageMetadata
      });
    } catch (e) {}
  }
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