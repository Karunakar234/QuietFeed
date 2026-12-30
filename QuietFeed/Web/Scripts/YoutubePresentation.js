(() => {
  if (location.origin !== 'https://m.youtube.com' || window.__qfPresentationInstalled) return;
  window.__qfPresentationInstalled=true;
  let nativeVideo=null, previous=false, pausedAt=0, resumeVideo=null, resumeUntil=0;
  let nativePage, nativeSource, resumePage, resumeSource;
  const sameClip=(video,page,source)=>location.pathname===page && video.currentSrc===source &&
    (!page.startsWith('/shorts/') || (!video.closest('[hidden],[inert],[aria-hidden="true"]') &&
     !Array.from(document.querySelectorAll('video')).some(v=>v!==video && !v.paused && !v.ended)));
  // iOS pauses the video as its full-screen player closes (just before or just after the exit event); the YouTube
  // app keeps playing. A video that was playing when full screen closed is resumed once if that pause arrives within
  // about a second. A pause the person chose earlier in full screen is kept.
  const resume=video=>{
    resumeVideo=null;
    if (!video.isConnected || !video.paused || video.ended || !sameClip(video,resumePage,resumeSource)) return;
    const started=video.play(); if (started && started.catch) started.catch(()=>{});
  };
  const notePause=e=>{
    if (e.target===nativeVideo) pausedAt=Date.now();
    else if (e.target===resumeVideo && Date.now()<resumeUntil) resume(resumeVideo);
  };
  const notePlay=e=>{ if (e.target===nativeVideo) pausedAt=0; };
  const leaveNative=video=>{
    const now=Date.now();
    const wasPlaying=!video.ended && (!video.paused || (pausedAt && now-pausedAt<1000));
    nativeVideo=null; pausedAt=0;
    report();
    if (!wasPlaying || !sameClip(video,nativePage,nativeSource)) return;
    resumePage=nativePage; resumeSource=nativeSource;
    resumeVideo=video; resumeUntil=now+1200;
    if (video.paused) resume(video);
  };
  // A detached player cannot bubble its exit to document. Watch only during
  // native fullscreen and allow synchronous DOM moves to finish first.
  const removalObserver=new MutationObserver(()=>{
    if (nativeVideo && !nativeVideo.isConnected) report();
  });
  const report=()=>{
    if (nativeVideo && !nativeVideo.isConnected) nativeVideo=null;
    if (!nativeVideo) removalObserver.disconnect();
    const active=!!(nativeVideo || document.fullscreenElement || document.webkitFullscreenElement);
    if (active===previous) return;
    previous=active;
    window.webkit.messageHandlers.stillfeed.postMessage({type:'videoFullscreen',active});
  };
  document.addEventListener('webkitbeginfullscreen',e=>{
    if(e.target.tagName!=='VIDEO') return;
    resumeVideo=null;
    nativeVideo=e.target; pausedAt=0;
    nativePage=location.pathname; nativeSource=nativeVideo.currentSrc;
    removalObserver.observe(document,{childList:true,subtree:true});
    report();
  },true);
  document.addEventListener('webkitendfullscreen',e=>{
    if(nativeVideo===e.target) leaveNative(e.target);
  },true);
  document.addEventListener('webkitpresentationmodechanged',e=>{
    if (nativeVideo!==e.target) return;
    const mode=nativeVideo.webkitPresentationMode;
    if (mode==='inline') leaveNative(nativeVideo);
    else if (mode==='picture-in-picture') { nativeVideo=null; pausedAt=0; report(); }
  },true);
  document.addEventListener('pause',notePause,true);
  document.addEventListener('play',notePlay,true);
  for(const event of ['fullscreenchange','webkitfullscreenchange']) document.addEventListener(event,report,true);
  document.addEventListener('emptied',e=>{
    if(nativeVideo===e.target && !e.target.webkitDisplayingFullscreen) { nativeVideo=null; report(); }
  },true);
  window.addEventListener('pagehide',()=>{ resumeVideo=null; });
  window.addEventListener('pageshow',report);
})();