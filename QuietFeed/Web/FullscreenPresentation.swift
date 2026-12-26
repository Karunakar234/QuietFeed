import WebKit

/// WebKit and the document can leave fullscreen in either order. A seek is
/// independent of both. The current document alone can answer a pending read.
struct FullscreenPresentation {
    enum Mode: String { case inline, provider, html, native }
    private(set) var mode: Mode = .inline
    private(set) var seeking = false
    var systemActive = false
    private var revision: UInt64 = 0
    var active: Bool { systemActive || mode != .inline }

    mutating func beginRead() -> UInt64 {
        revision &+= 1
        return revision
    }

    @discardableResult
    mutating func receive(_ mode: Mode, seeking: Bool, revision: UInt64) -> Bool {
        guard revision == self.revision else { return false }
        self.mode = mode
        self.seeking = mode != .inline && seeking
        return true
    }

    mutating func reset() {
        _ = beginRead()
        mode = .inline
        systemActive = false
        seeking = false
    }
}

#if canImport(UIKit)
import UIKit

/// One reversible lease per mounted web view. Never touch AVKit's player,
/// the page's event handlers or the delegates of WebKit recognizers.
@MainActor
final class FullscreenScrollLock {
    private struct Snapshot {
        let scroll, bounce, horizontal, vertical, top, navigation: Bool
        let refresh, pinch: Bool?
    }
    private var saved: Snapshot?
    private weak var owner: WKWebView?
    var active: Bool { saved != nil }

    func acquire(_ view: WKWebView) {
        if owner === view, active { return }
        release()
        let scroll = view.scrollView
        owner = view
        saved = Snapshot(scroll: scroll.isScrollEnabled, bounce: scroll.bounces,
                         horizontal: scroll.alwaysBounceHorizontal, vertical: scroll.alwaysBounceVertical,
                         top: scroll.scrollsToTop, navigation: view.allowsBackForwardNavigationGestures,
                         refresh: scroll.refreshControl?.isEnabled, pinch: scroll.pinchGestureRecognizer?.isEnabled)
        view.allowsBackForwardNavigationGestures = false
        scroll.scrollsToTop = false
        scroll.refreshControl?.isEnabled = false
        scroll.bounces = false
        scroll.alwaysBounceVertical = false
        scroll.alwaysBounceHorizontal = false
        scroll.isScrollEnabled = false
        scroll.pinchGestureRecognizer?.isEnabled = false
        #if DEBUG
        print("[QF-SCROLL-LOCK] acquired")
        #endif
    }

    func release() {
        defer { owner = nil; saved = nil }
        guard let view = owner, let saved else { return }
        let scroll = view.scrollView
        scroll.isScrollEnabled = saved.scroll
        scroll.bounces = saved.bounce
        scroll.alwaysBounceHorizontal = saved.horizontal
        scroll.alwaysBounceVertical = saved.vertical
        scroll.scrollsToTop = saved.top
        if let refresh = saved.refresh { scroll.refreshControl?.isEnabled = refresh }
        if let pinch = saved.pinch { scroll.pinchGestureRecognizer?.isEnabled = pinch }
        view.allowsBackForwardNavigationGestures = saved.navigation
        #if DEBUG
        print("[QF-SCROLL-LOCK] restored")
        #endif
    }
}
#endif

#if DEBUG && os(iOS)
/// Offline UI test. The reserved .example domain never receives a request.
enum FullscreenFixture {
    static let platform = Platform(id: "qf_fixture", name: "Scrub fixture",
                                   baseUrl: URL(string: "https://fullscreen.example")!,
                                   allowedHosts: ["fullscreen.example"], symbol: "play",
                                   tagline: nil, isPro: false)
    static let html = """
    <!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
    <style>body{height:180vh}section{background:#182942;color:white;padding:15vh 5vw}
    input{width:90%;height:48px}video{display:block;width:100%;height:22vh}</style>
    <section><video muted playsinline></video>
    <input type="range" aria-label="Seek" value="20">
    <button>Enter fullscreen</button><p>Ready</p></section>
    <script>
    const player=document.querySelector('section'),video=document.querySelector('video'),
          button=document.querySelector('button'),bar=document.querySelector('input'),
          statusNode=document.querySelector('p');
    button.onclick=()=>document.fullscreenElement?document.exitFullscreen():player.requestFullscreen();
    document.onfullscreenchange=()=>button.textContent=document.fullscreenElement?'Exit fullscreen':'Enter fullscreen';
    let start, value, moved, frame;
    function sample(){
      const box=video.getBoundingClientRect();
      moved ||= box.x!==start.x || box.y!==start.y || scrollX!==start.sx || scrollY!==start.sy;
      frame=requestAnimationFrame(sample);
    }
    bar.onpointerdown=()=>{
      const box=video.getBoundingClientRect();
      start={x:box.x,y:box.y,sx:scrollX,sy:scrollY};
      value=bar.value; moved=false; sample();
    };
    document.onpointerup=()=>{
      if(!start)return;
      cancelAnimationFrame(frame);
      statusNode.textContent=moved?'Moved':bar.value===value?'No seek':'Stable seek';
      start=null;
    };
    document.onpointercancel=()=>{cancelAnimationFrame(frame);start=null;statusNode.textContent='Cancelled'};
    </script>
    """
}
#endif
