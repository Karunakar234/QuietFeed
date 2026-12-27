// QuietFeed history for YouTube's TV interface (Fire TV only).
//
// Reports which video is playing and how far along it is, so Home can show Continue and the menu can
// save a video to Watch Later. It only reads: the address (#/watch?v=…), the <video> element, and the
// title and channel in YouTube's own player data. The one thing it changes is the start position of a
// video opened from Continue: window.__qfResume = { v, t, token }, applied once.
//
// Messages: { type: 'playback', v, title, author, t, d } while watching, { type: 'idle' } after.
(function () {
  if (window.__qfHistory || window.top !== window) return;
  window.__qfHistory = true;

  var EVERY_MS = 5000;
  var ID = /^[A-Za-z0-9_-]{11}$/;
  var details = {};            // video id -> { title, author }
  var order = [];
  var watching = null;

  function post(message) {
    try { window.webkit.messageHandlers.stillfeed.postMessage(message); } catch (e) {}
  }

  // MARK: Titles, from the player response YouTube loads for each video

  function note(data) {
    try {
      var d = data && typeof data === 'object' && data.videoDetails;
      if (d && ID.test(d.videoId) && typeof d.title === 'string' && !details[d.videoId]) {
        details[d.videoId] = { title: d.title, author: String(d.author || '') };
        order.push(d.videoId);
        if (order.length > 60) delete details[order.shift()];
      }
    } catch (e) {}
    return data;
  }

  var parse = JSON.parse;
  JSON.parse = function () { return note(parse.apply(this, arguments)); };
  if (window.Response && Response.prototype.json) {
    var json = Response.prototype.json;
    Response.prototype.json = function () { return json.apply(this, arguments).then(note); };
  }

  function describe(id) {
    if (details[id]) return details[id];
    try {
      var data = document.querySelector('.html5-video-player').getVideoData();
      if (data.video_id === id && data.title) return { title: data.title, author: data.author || '' };
    } catch (e) {}
    return { title: '', author: '' };
  }

  // MARK: What is playing

  function currentId() {
    try {
      var url = new URL(location.hash.slice(1), location.origin);
      var id = url.searchParams.get('v');
      return url.pathname === '/watch' && ID.test(id) ? id : null;
    } catch (e) { return null; }
  }

  // Just after switching videos the address is already the new one while the player still holds the old.
  function playerIsOn(id) {
    try {
      var loaded = document.querySelector('.html5-video-player').getVideoData().video_id;
      return !loaded || loaded === id;
    } catch (e) { return true; }
  }

  function showingAd() {
    return !!document.querySelector('.html5-video-player.ad-showing, .html5-video-player.ad-interrupting');
  }

  function report() {
    var id = currentId();
    if (!id) {
      if (watching) { watching = null; post({ type: 'idle' }); }
      return;
    }
    watching = id;
    var video = document.querySelector('video');
    if (!video || showingAd() || !playerIsOn(id) || !(video.currentTime > 0)) return;
    resume(id, video);
    var info = describe(id);
    post({
      type: 'playback', v: id, title: info.title, author: info.author,
      t: Math.floor(video.currentTime),
      d: isFinite(video.duration) ? Math.floor(video.duration) : 0   // a live stream has no end
    });
  }

  // MARK: Resume, once per open, and only if the video really started from the beginning

  function resumed(token) {
    try {
      if (sessionStorage.getItem('__qfResumed') === token) return true;
      sessionStorage.setItem('__qfResumed', token);
      return false;
    } catch (e) { return false; }
  }

  function resume(id, video) {
    var want = window.__qfResume;
    if (!want || want.v !== id || !isFinite(video.duration)) return;
    window.__qfResume = null;
    if (resumed(want.token) || video.currentTime > 20 || want.t < 10 || want.t > video.duration - 5) return;
    video.currentTime = want.t;
  }

  setInterval(report, EVERY_MS);
  ['playing', 'pause', 'seeked'].forEach(function (name) {
    document.addEventListener(name, function () { setTimeout(report, 50); }, true);
  });
  window.addEventListener('hashchange', function () { setTimeout(report, 300); });
})();
