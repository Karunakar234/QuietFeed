(() => {
  if (location.origin !== 'https://m.youtube.com' || window.__qfPresentationInstalled) return;
  window.__qfPresentationInstalled=true;
  let nativeVideo=null, previous=false;
  const report=()=>{
    if (nativeVideo && !nativeVideo.isConnected) nativeVideo=null;
    const active=!!(nativeVideo || document.fullscreenElement || document.webkitFullscreenElement);
    if (active===previous) return;
    previous=active;
    window.webkit.messageHandlers.stillfeed.postMessage({type:'videoFullscreen',active});
  };
  document.addEventListener('webkitbeginfullscreen',e=>{
    if(e.target.tagName==='VIDEO') { nativeVideo=e.target; report(); }
  },true);
  document.addEventListener('webkitendfullscreen',e=>{
    if(nativeVideo===e.target) { nativeVideo=null; report(); }
  },true);
  for(const event of ['fullscreenchange','webkitfullscreenchange']) document.addEventListener(event,report,true);
  document.addEventListener('emptied',e=>{
    if(nativeVideo===e.target && !e.target.webkitDisplayingFullscreen) { nativeVideo=null; report(); }
  },true);
  window.addEventListener('pageshow',report);
})();