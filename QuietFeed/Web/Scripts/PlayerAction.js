function shownModal() {
  // Sites may hide a dismissed dialog instead of removing it.
  const mini = document.documentElement.classList.contains('quietfeed-mini-player');
  return Array.from(document.querySelectorAll('dialog[open],[aria-modal="true"]')).some(m => {
    if (m.closest('[hidden],[inert],[aria-hidden="true"]')) return false;
    if (getComputedStyle(m).visibility === 'hidden' &&
        // Mini mode hides the page with visibility too, so there it only closes a dialog
        // that was already hidden, and unchanged, when mini mode began.
        (!mini || window.__quietFeedMiniClosedModals?.get(m) === m.className + '|' + (m.getAttribute('style') || ''))) return false;
    for (let n = m; n; n = n.parentElement) {
      const style = getComputedStyle(n);
      // A faded-out sheet that no longer takes taps is closed; one fading in still takes them.
      if (style.display === 'none' || (style.opacity === '0' && style.pointerEvents === 'none')) return false;
    }
    // A drawer moved fully offscreen is closed; a zero-size wrapper is not.
    const r = m.getBoundingClientRect();
    if ((r.width > 0 && (r.right <= 0 || r.left >= innerWidth)) ||
        (r.height > 0 && (r.bottom <= 0 || r.top >= innerHeight))) return false;
    return true;
  });
}
const hosts = { youtube:'m.youtube.com', youtube_music:'music.youtube.com', spotify:'open.spotify.com',
                amazon_music:'music.amazon.com', pandora:'www.pandora.com' };
// Keep only the latest inspection for this document. A token sent to Swift must
// not identify a track by its metadata alone or survive a player replacement.
const dockKey=Symbol.for('quietfeed.musicDock');
const invalidate=()=>{
  if (document[dockKey]) document[dockKey].snapshot=null;
  return null;
};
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
if (!Object.hasOwn(hosts,service) || location.origin !== 'https://' + hosts[service] || restrictedPage() ||
    shownModal()) return invalidate();
const visible = el => {
  if (!el || el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  if (!(rect.width>0 && rect.height>0 && style.visibility==='visible' && style.display!=='none' && style.opacity!=='0')) return false;
  // A closed panel may keep a copy of the player faded out and untappable on a wrapper.
  for (let n=el.parentElement; n; n=n.parentElement) {
    const outer=getComputedStyle(n);
    if (outer.display==='none' || (outer.opacity==='0' && outer.pointerEvents==='none')) return false;
  }
  return true;
};
// Controls must also be on screen: a closed player page or sheet can slide out of view.
// Videos skip this check, because a watch page can scroll its player away.
const shown = el => {
  if (!visible(el)) return false;
  const rect=el.getBoundingClientRect();
  return rect.right>0 && rect.bottom>0 && rect.left<innerWidth && rect.top<innerHeight;
};
const find = (selector, root=document) => Array.from(root.querySelectorAll(selector)).find(shown);
const press = button => {
  if (!shown(button) || button.closest('form') || button.form) return null;
  if (button.matches('a') && (button.origin!==location.origin || button.hasAttribute('download') ||
      (button.target && button.target!=='_self'))) return null;
  if (button.getAttribute('aria-selected')!=='true' && button.getAttribute('aria-expanded')!=='true') button.click();
  return 'ok';
};
const spotify = service==='spotify';
if (service==='amazon_music' || service==='pandora') {
  const destinations=service==='pandora' ? {
    library:'a[href="/collection"],a[href="/collection/"],nav button[aria-label="My Collection" i]',
    stations:'a[href="/collection/stations"],nav button[aria-label="Stations" i],[role="tab"][aria-label="Stations" i]'
  } : {
    library:'a[href="/library"],a[href="/my/library"],nav button[aria-label="Library" i]',
    playlists:'a[href="/library/playlists"],a[href="/my/playlists"],nav button[aria-label="Playlists" i]',
    queue:'#transport #queueButton,#transport [aria-label="Play Queue" i],music-player [aria-label="Queue" i]'
  };
  if (Object.hasOwn(destinations,action)) return press(find(destinations[action]));
  if (!['inspect','toggle','previous','next'].includes(action)) return null;
}
if (action==='queue') {
  if (spotify) return press(find('button[data-testid="control-button-queue"],button[aria-label="Queue" i]'));
  if (service==='youtube') return press(find('button[aria-label="Show queue" i],button[aria-label="Show playlist" i],button[aria-label="Queue" i]'));
  return press(find('button[aria-label="Up next" i],button[aria-label="Queue" i]') ||
    Array.from(document.querySelectorAll('ytmusic-player-page [role="tab"],ytmusic-player-page tp-yt-paper-tab'))
      .find(el=>shown(el) && /^up next$/i.test(el.textContent.trim())));
}
if (action==='lyrics' && service==='youtube_music') {
  return press(find('button[aria-label="Lyrics" i]') ||
    Array.from(document.querySelectorAll('ytmusic-player-page [role="tab"],ytmusic-player-page tp-yt-paper-tab'))
      .find(el=>shown(el) && /^lyrics$/i.test(el.textContent.trim())));
}
if (spotify && action==='library') return press(find('a[href="/collection"],a[href="/collection/playlists"],button[aria-label="Your Library" i]'));
if (spotify && action==='playlists') return press(find('a[href="/collection/playlists"],button[aria-label="Playlists" i]') ||
  Array.from(document.querySelectorAll('[data-testid="your-library"] button,nav button'))
    .find(el=>shown(el) && /^playlists$/i.test(el.textContent.trim())));
if (service==='youtube') {
  if (action!=='speed' || ![0.5,0.75,1,1.25,1.5,1.75,2].includes(value)) return null;
  // A feed card can precede the watch player during same-document navigation.
  const player=document.getElementById('movie_player');
  const candidates=Array.from((player || document).querySelectorAll(player ? 'video' : '.html5-video-player video'))
    .filter(v=>visible(v) && !v.closest('[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting'));
  const primary=candidates.filter(v=>v.matches('.html5-main-video'));
  const targets=primary.length ? primary : candidates;
  if (targets.length!==1) return null;
  const video=targets[0];
  if (!video || video.readyState<2 || video.ended || video.error || !Number.isFinite(video.duration)) return null;
  try { video.playbackRate=value; return video.playbackRate===value ? 'ok' : null; } catch { return null; }
}
// Only read controls inside a provider player. A catalog card may also have a Play button.
const players = {
  spotify: {
    root:'[data-testid="now-playing-bar"],footer[aria-label="Now playing" i]',
    toggle:'[data-testid="control-button-playpause"]',
    previous:'[data-testid="control-button-skip-back"]', next:'[data-testid="control-button-skip-forward"]',
    title:'[data-testid="context-item-info-title"]', artist:'[data-testid="context-item-info-subtitles"]',
    position:'[data-testid="playback-position"]', duration:'[data-testid="playback-duration"]'
  },
  youtube_music: {
    root:'ytmusic-player-bar', toggle:'#play-pause-button,button.play-pause-button',
    previous:'.previous-button,button[aria-label="Previous song" i]', next:'.next-button,button[aria-label="Next song" i]',
    title:'.title', artist:'.byline'
  },
  pandora: {
    root:'.Tuner,[data-qa="tuner"],[data-testid="player-bar"],.PlayerBar',
    toggle:'button[data-qa="play_button"],button[data-qa="pause_button"],button.PlayButton,button.PauseButton,button[aria-label="Play" i],button[aria-label="Pause" i]',
    previous:'button[data-qa="previous_button"],button[aria-label="Previous track" i]',
    next:'button[data-qa="skip_button"],button.SkipButton,button[aria-label="Skip" i],button[aria-label="Next track" i]',
    title:'[data-qa="playing_track_title"],.Tuner__Audio__TrackDetail__title,.Tuner__Audio__TrackDetail__titleLink',
    artist:'[data-qa="playing_artist_name"],.Tuner__Audio__TrackDetail__artist,.Tuner__Audio__TrackDetail__artistLink',
    position:'[data-qa="elapsed_time"],.VolumeDurationControl__Duration__current',
    duration:'[data-qa="total_time"],.VolumeDurationControl__Duration__total'
  },
  amazon_music: {
    root:'#transport, music-player, music-transport, [data-testid="player-bar"]',
    toggle:'#playPauseButton,button[aria-label="Play" i],button[aria-label="Pause" i],music-button[icon-name="play"],music-button[icon-name="pause"]',
    previous:'#previousButton,button[aria-label="Previous" i],music-button[icon-name="previous"]',
    next:'#nextButton,button[aria-label="Next" i],music-button[icon-name="next"]',
    title:'#nowPlayingTitle,[data-testid="track-title"],[slot="title"]',
    artist:'#nowPlayingSubtitle,[data-testid="track-artist"],[slot="subtitle"]',
    position:'#currentTime,[data-testid="elapsed-time"]', duration:'#totalTime,[data-testid="duration"]'
  }
};
const spec=players[service];
if (!spec) return null;
// Some providers render transport controls inside an open custom element.
const bar=Array.from(document.querySelectorAll(spec.root)).find(root=>
  !root.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled],form') &&
  (find(spec.toggle,root) || (root.shadowRoot && find(spec.toggle,root.shadowRoot))));
if (!bar) return invalidate();
const control=sel=>find(sel,bar) || (bar.shadowRoot && find(sel,bar.shadowRoot));
const detail=sel=>bar.querySelector(sel) || bar.shadowRoot?.querySelector(sel);
const toggle=control(spec.toggle);
const previous=control(spec.previous), next=control(spec.next);
const metadata=navigator.mediaSession?.metadata;
const text=sel=>detail(sel)?.textContent?.trim() || '';
const title=(text(spec.title) || metadata?.title || '').slice(0,200);
const artist=(text(spec.artist) || metadata?.artist || '').slice(0,200);
if (!title) return invalidate();
const artwork=(detail('img')?.src || metadata?.artwork?.[0]?.src || '').slice(0,2000);
const media=service==='youtube_music' ? document.querySelector('#movie_player video.html5-main-video,ytmusic-player video') : null;
const clock=sel=>{
  const str=text(sel);
  return /^\d{1,3}(:[0-5]\d){1,2}$/.test(str) ? str.split(':').reduce((s,n)=>60*s+Number(n),0) : 0;
};
const position=spec.position ? clock(spec.position) : media?.currentTime;
const duration=spec.duration ? clock(spec.duration) : media?.duration;
const seekable=!!(media && !media.ended && !media.error && !media.closest('.ad-showing,.ad-interrupting') &&
  Number.isFinite(duration) && duration>0 && media.seekable?.length);
const transportLabel=toggle.getAttribute('aria-label') || toggle.getAttribute('icon-name') ||
  toggle.getAttribute('data-qa') || toggle.title || (toggle.matches('.PauseButton') ? 'Pause' : '');
const playing=media ? !media.paused : /pause/i.test(transportLabel) ? true :
  /^play(?:$|[ _])/i.test(transportLabel) ? false : navigator.mediaSession?.playbackState==='playing';
// A persistent album link can precede the song. Compare the title destination
// locally, including query and hash routes, without returning it to Swift.
const titleNode=detail(spec.title);
const trackLink=titleNode?.closest('a[href]') || titleNode?.querySelector('a[href]');
const identity=JSON.stringify([service,title,artist,detail('a[href]')?.pathname || '',
  trackLink?.getAttribute('href') || '',duration || 0,playing]);
const snapshot=document[dockKey]?.snapshot;
const current=snapshot && snapshot.identity===identity && snapshot.bar.deref()===bar &&
  snapshot.previous?.deref()===(previous || undefined) && snapshot.next?.deref()===(next || undefined) &&
  snapshot.toggle.deref()===toggle && (snapshot.media ? snapshot.media.deref() : null)===media;
if (action==='inspect') {
  if (!current) {
    if (!document[dockKey]) {
      document[dockKey]={snapshot:null};
      window.addEventListener('pagehide',invalidate);
    }
    document[dockKey].snapshot={identity,token:crypto.randomUUID(),bar:new WeakRef(bar),
      previous:previous ? new WeakRef(previous) : null, next:next ? new WeakRef(next) : null,
      toggle:new WeakRef(toggle),media:media ? new WeakRef(media) : null};
  }
  return JSON.stringify({title,artist,artwork,token:document[dockKey].snapshot.token,
    playing,
    position:Number.isFinite(position)?Math.max(0,position):0,duration:Number.isFinite(duration)?Math.max(0,duration):0,
    seekable,previous:!!previous,next:!!next});
}
if (!current) return invalidate();
if (!token || token!==snapshot.token) return null;
if (action==='toggle') return press(toggle);
if (action==='previous') return press(previous);
if (action==='next') return press(next);
if (action==='seek' && seekable && Number.isFinite(value) && value>=0 && value<=duration) {
  for (let i=0;i<media.seekable.length;i++) {
    if (value>=media.seekable.start(i) && value<=media.seekable.end(i)) {
      media.currentTime=value;
      return 'ok';
    }
  }
}
return null;