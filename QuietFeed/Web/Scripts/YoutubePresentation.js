(() => {
  if (location.origin !== 'https://m.youtube.com' || window.__qfPresentationInstalled) return;
  window.__qfPresentationInstalled=true;
  let nativeVideo=null, previous=false;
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
    nativeVideo=e.target;
    removalObserver.observe(document,{childList:true,subtree:true});
    report();
  },true);
  document.addEventListener('webkitendfullscreen',e=>{
    if(nativeVideo===e.target) { nativeVideo=null; report(); }
  },true);
  document.addEventListener('webkitpresentationmodechanged',e=>{
    if (nativeVideo!==e.target) return;
    const mode=nativeVideo.webkitPresentationMode;
    if (mode==='inline' || mode==='picture-in-picture') { nativeVideo=null; report(); }
  },true);
  for(const event of ['fullscreenchange','webkitfullscreenchange']) document.addEventListener(event,report,true);
  document.addEventListener('emptied',e=>{
    if(nativeVideo===e.target && !e.target.webkitDisplayingFullscreen) { nativeVideo=null; report(); }
  },true);
  window.addEventListener('pageshow',report);
})();