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
// A callback for a different provider must not invalidate this document's dock.
if (!Object.hasOwn(hosts,service) || location.origin !== 'https://' + hosts[service]) return null;
if (restrictedPage() || shownModal()) return invalidate();
const visible = el => {
  if (!el || el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
  const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
  if (!(rect.width>0 && rect.height>0 && style.visibility==='visible' && style.display!=='none' && style.opacity!=='0')) return false;
  // Retained transparent panels must not win over visible controls, even if
  // pointer events remain enabled. Include hosts of open shadow transports.
  for (let n=el; n; n=n.parentElement || n.getRootNode().host) {
    if (n.matches('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
    const outer=getComputedStyle(n);
    if (outer.display==='none' || outer.opacity==='0') return false;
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
  if (button.getAttribute('aria-selected')!=='true' && button.getAttribute('aria-expanded')!=='true') {
    // The player can reuse its video and metadata during a skip. Retire the
    // previous slider token before dispatching the provider click.
    if (service==='youtube_music' && (action==='previous' || action==='next')) invalidate();
    button.click();
  }
  return 'ok';
};
// Navigation can discard a playlist edit. Some providers expose only a dialog
// role, without aria-modal. Keep ordinary transport and inspection independent.
if (['spotify','amazon_music','pandora'].includes(service) &&
    ['queue','library','playlists','stations'].includes(action) &&
    Array.from(document.querySelectorAll('[role="dialog"],[role="alertdialog"]')).some(shownDialog)) return null;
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
// A retained player or toolbar can contain another visible copy of the
// same action. Prefer the existing button tier, but never guess within it.
const youtubePanel = (buttons, tabLabel) => {
  const eligible = el => shown(el) && !el.closest('form,[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting') && !el.form;
  const matches=Array.from(document.querySelectorAll(buttons)).filter(eligible);
  if (matches.length) return matches.length===1 ? press(matches[0]) : null;
  if (!tabLabel) return null;
  const tabs=Array.from(document.querySelectorAll('ytmusic-player-page [role="tab"],ytmusic-player-page tp-yt-paper-tab'))
    .filter(el=>eligible(el) && tabLabel.test(el.textContent.trim()));
  return tabs.length===1 ? press(tabs[0]) : null;
};
if (action==='queue') {
  if (spotify) return press(find('button[data-testid="control-button-queue"],button[aria-label="Queue" i]'));
  if (service==='youtube') return youtubePanel('button[aria-label="Show queue" i],button[aria-label="Show playlist" i],button[aria-label="Queue" i]');
  return youtubePanel('button[aria-label="Up next" i],button[aria-label="Queue" i]',/^up next$/i);
}
if (action==='lyrics' && service==='youtube_music') {
  return youtubePanel('button[aria-label="Lyrics" i]',/^lyrics$/i);
}
if (spotify && action==='library') return press(find('a[href="/collection"],a[href="/collection/playlists"],button[aria-label="Your Library" i]'));
if (spotify && action==='playlists') return press(find('a[href="/collection/playlists"],button[aria-label="Playlists" i]') ||
  Array.from(document.querySelectorAll('[data-testid="your-library"] button,nav button'))
    .find(el=>shown(el) && /^playlists$/i.test(el.textContent.trim())));
if (service==='youtube') {
  if (!['inspect','speed','seek'].includes(action)) return null;
  if (action==='speed' && ![0.25,0.5,0.75,1,1.25,1.5,1.75,2].includes(value)) return null;
  // A feed card can precede the watch player during same-document navigation.
  // Same-document navigation can also leave duplicate watch-player IDs.
  // Query all of them, deduplicating nested roots, before choosing a target.
  const selector=document.querySelector('#movie_player') ? '#movie_player video' : '.html5-video-player video';
  const candidates=Array.from(document.querySelectorAll(selector))
    .filter(v=>visible(v) && !v.closest('[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting'));
  const primary=candidates.filter(v=>v.matches('.html5-main-video'));
  const targets=primary.length ? primary : candidates;
  if (targets.length!==1) return null;
  const video=targets[0];
  if (!video || video.readyState<2 || video.ended || video.error || !Number.isFinite(video.duration) ||
      video.duration<=0 || video.closest('.ytp-live')) return null;
  // The watch sheet binds each edit to the last inspected player. Keep source and URL in the page.
  if (action!=='speed' || token) {
    if (location.pathname!=='/watch' || !video.currentSrc || !Number.isFinite(video.currentTime) ||
        document.pictureInPictureElement || document.fullscreenElement || video.seeking) return null;
    const key=Symbol.for('quietfeed.watchControls');
    let start=0, end=0;
    for (let i=0; i<video.seekable.length; i++) {
      const a=video.seekable.start(i), b=Math.min(video.duration,video.seekable.end(i));
      if (a>=0 && a<=video.currentTime && video.currentTime<=b && b>a) {
        start=a; end=b; break;
      }
    }
    if (action==='inspect') {
      // A bookmark refresh must still refer to the player shown in the sheet.
      const previous=document[key];
      if (token && (previous?.id!==token || previous.player.deref()!==video ||
          previous.page!==location.href || previous.source!==video.currentSrc)) return null;
      const id=crypto.randomUUID();
      document[key]={id,player:new WeakRef(video),source:video.currentSrc,page:location.href};
      const times=new Map();
      const add=(seconds,text)=>{
        const title=String(text || '').replace(/\s+/g,' ').trim().slice(0,96).replace(/[\uD800-\uDBFF]$/,'');
        const second=Math.floor(seconds);
        if (title && Number.isSafeInteger(second) && second>=0 && second<video.duration &&
            times.size<50 && !times.has(second)) times.set(second,title);
      };
      // Read loaded cues only. Never enable a disabled track or follow a link.
      try {
        for (const track of Array.from(video.textTracks || [])) {
          if (track.kind!=='chapters' || !track.cues) continue;
          for (let i=0; i<Math.min(100,track.cues.length); i++) {
            const cue=track.cues[i];
            add(cue.startTime,cue.text);
          }
          if (times.size) break;
        }
        const ids=new URL(location.href).searchParams.getAll('v');
        if (!times.size && ids.length===1 && /^[\w-]+$/.test(ids[0])) {
          const cards=document.querySelectorAll('ytm-macro-markers-list-item-renderer,ytd-macro-markers-list-item-renderer,ytm-macro-markers-list-item-view-model');
          for (const card of Array.from(cards).slice(0,100)) {
            if (card.closest('[hidden],[inert],[aria-hidden="true"],[data-ad]')) continue;
            const link=card.querySelector('a[href*="/watch?"]');
            if (!link) continue;
            let url;
            try { url=new URL(link.href); } catch { continue; }
            if (!['https://m.youtube.com','https://www.youtube.com','https://youtube.com'].includes(url.origin) ||
                url.username || url.password || url.pathname!=='/watch' ||
                url.searchParams.getAll('v').length!==1 || url.searchParams.get('v')!==ids[0] ||
                url.searchParams.getAll('t').length!==1) continue;
            const match=/^(\d{1,6})s?$/.exec(url.searchParams.get('t'));
            const label=card.querySelector('#title,.macro-markers-list-item-title,[role="heading"],h3');
            if (match) add(Number(match[1]),label?.textContent);
          }
        }
      } catch { /* A missing chapter list must not disable playback controls. */ }
      const chapters=Array.from(times,([second,title])=>({second,title})).sort((a,b)=>a.second-b.second);
      return JSON.stringify({token:id,position:video.currentTime,rate:video.playbackRate,start,end,
        ...(chapters.length ? {chapters} : {})});
    }
    const prior=document[key];
    if (!token || prior?.id!==token || prior.player.deref()!==video ||
        prior.source!==video.currentSrc || prior.page!==location.href) return null;
    document[key]=null;
    if (action==='seek') {
      if (!Number.isFinite(value) || end<=start || value<start || value>end || value>=video.duration) return null;
      try { video.currentTime=value; return 'ok'; } catch { return null; }
    }
  }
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
// A transition can temporarily retain two mounted player bars. Do not select
// a transport based on DOM order, even if title and artist look identical.
const excludedTransport=el=>{
  for(let n=el; n; n=n.parentElement || n.getRootNode().host) {
    if(n.matches('form,[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting')) return true;
  }
  return !!el.form;
};
const dockControls=(root,sel)=>{
  const matches=Array.from(root.querySelectorAll(sel));
  if(root.shadowRoot) matches.push(...root.shadowRoot.querySelectorAll(sel));
  return matches.filter(el=>shown(el) && !excludedTransport(el));
};
const owners=new Map();
for(const root of document.querySelectorAll(spec.root)) {
  if(root.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled],form')) continue;
  for(const toggle of dockControls(root,spec.toggle)) {
    // Nested selector aliases can describe the very same physical control.
    if(!owners.has(toggle)) owners.set(toggle,root);
  }
}
if(owners.size!==1) return invalidate();
const [[toggle,bar]]=owners;
const control=sel=>{
  const matches=dockControls(bar,sel);
  return matches.length===1 ? matches[0] : null;
};
const detail=sel=>{
  const matches=Array.from(bar.querySelectorAll(sel));
  if (bar.shadowRoot) matches.push(...bar.shadowRoot.querySelectorAll(sel));
  // A track transition can leave the old row mounted ahead of the current one.
  // Keep a single metadata node usable even when the compact layout hides it,
  // but never assign a track by DOM order while two identities are visible.
  if (matches.length<=1) return matches[0];
  const displayed=matches.filter(visible);
  return displayed.length===1 ? displayed[0] : null;
};
const previous=control(spec.previous), next=control(spec.next);
const metadata=navigator.mediaSession?.metadata;
const text=sel=>detail(sel)?.textContent?.trim() || '';
const titleNode=detail(spec.title);
// Missing metadata may use Media Session, but competing DOM titles must not.
// A matching session title can be stale too and cannot establish ownership.
if (titleNode===null) return invalidate();
// DOM and Media Session can update at different times during a track change.
// Prefer the player title and only supplement its details when the session
// agrees; if the player has no title, use the session as a coherent fallback.
const clean=value=>typeof value==='string' ? value.trim() : '';
const domTitle=clean(titleNode?.textContent), sessionTitle=clean(metadata?.title);
const domArtist=text(spec.artist), sessionArtist=clean(metadata?.artist);
const matchingSession=!!domTitle && domTitle===sessionTitle &&
  (!domArtist || !sessionArtist || domArtist===sessionArtist);
const useSession=!domTitle || matchingSession;
const title=(domTitle || sessionTitle).slice(0,200);
if (!title) return invalidate();
const sessionArtwork=useSession ?
  Array.from(metadata?.artwork || []).map(item=>clean(item?.src)).find(Boolean) || '' : '';
const artist=((domTitle ? domArtist : '') || (useSession ? sessionArtist : '')).slice(0,200);
const artwork=((domTitle ? clean(detail('img')?.src) : '') || sessionArtwork).slice(0,2000);
// YouTube Music can retain the old video under the same player while a track
// changes. Never seek the first DOM match when ownership is ambiguous. A sole
// hidden video is valid for audio mode, so visibility only breaks a tie.
function musicVideo() {
  let candidates=Array.from(document.querySelectorAll('#movie_player video.html5-main-video,ytmusic-player video'))
    .filter(v=>!v.closest('[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting'));
  if (candidates.length===1) return candidates[0];
  const running=candidates.filter(v=>!v.paused && !v.ended && !v.error);
  const rendered=candidates.filter(visible);
  const runningRendered=running.filter(v=>rendered.includes(v));
  // A hidden running video and a different visible paused video can both
  // represent the current track in audio mode. Do not guess which to seek.
  if (running.length && rendered.length && !runningRendered.length) return null;
  const preferred=runningRendered.length ? runningRendered : running.length ? running : rendered;
  return preferred.length===1 ? preferred[0] : null;
}
const media=service==='youtube_music' ? musicVideo() : null;
// Provider controls remain authoritative. Observe exposed audio only as an
// additional local ownership signal; some sites use detached or opaque players.
const audio=media ? [] : Array.from(document.querySelectorAll('audio'))
  .filter(el=>!el.closest('[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting'));
const activeAudio=audio.filter(el=>!el.paused && !el.ended && !el.error);
const observed=media ? [media] : activeAudio.length ? activeAudio : audio.length===1 ? audio : [];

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
const trackLink=titleNode?.closest('a[href]') || titleNode?.querySelector('a[href]');
const identity=JSON.stringify([service,title,artist,detail('a[href]')?.pathname || '',
  // YouTube Music can reuse the video before its displayed metadata changes.
  trackLink?.getAttribute('href') || '',media?.currentSrc || '',duration || 0,playing]);
const snapshot=document[dockKey]?.snapshot;
const current=snapshot && snapshot.identity===identity && snapshot.bar.deref()===bar &&
  snapshot.previous?.deref()===(previous || undefined) && snapshot.next?.deref()===(next || undefined) &&
  snapshot.toggle.deref()===toggle && (snapshot.media ? snapshot.media.deref() : null)===media &&
  snapshot.observed?.length===observed.length && observed.every((el,i)=>
    snapshot.observed[i].element.deref()===el && snapshot.observed[i].source===el.currentSrc);
if (action==='inspect') {
  if (!current) {
    if (!document[dockKey]) {
      document[dockKey]={snapshot:null};
      window.addEventListener('pagehide',invalidate);
      window.addEventListener('popstate',invalidate);
      // loadstart/emptied can reuse both the element and its URL before the
      // provider's track title catches up. Ignore unrelated/preload media.
      for (const name of ['loadstart','emptied']) document.addEventListener(name,event=>{
        const current=document[dockKey]?.snapshot;
        if (current?.observed?.some(item=>item.element.deref()===event.target)) invalidate();
      },true);
    }
    document[dockKey].snapshot={identity,token:crypto.randomUUID(),bar:new WeakRef(bar),
      previous:previous ? new WeakRef(previous) : null, next:next ? new WeakRef(next) : null,
      toggle:new WeakRef(toggle),media:media ? new WeakRef(media) : null,
      observed:observed.map(el=>({element:new WeakRef(el),source:el.currentSrc}))};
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
