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
/// Debug-only measurement of the reported bug: does the presented web view itself move on screen
/// while fullscreen is showing? Page-side geometry can't see this, because WebKit's fullscreen
/// window moves the whole web view natively. Samples once per frame only while fullscreen is active,
/// and re-baselines when the size changes (rotation), so deliberate rotation isn't counted.
@MainActor
final class FullscreenDisplacementProbe: NSObject {
    private weak var view: WKWebView?
    private var link: CADisplayLink?
    private var baseline: CGRect?
    private var windowSize: CGSize = .zero
    private var settleUntil: CFTimeInterval = 0
    private(set) var maxDisplacement: CGFloat = 0
    var onDisplaced: ((CGFloat) -> Void)?

    func start(_ view: WKWebView) {
        stop()
        self.view = view
        maxDisplacement = 0
        baseline = nil
        // WebKit animates into fullscreen; measure only once the presentation has settled.
        settleUntil = CACurrentMediaTime() + 0.8
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        if maxDisplacement > 1 {
            print("[QF-FULLSCREEN] unexpected container displacement max=\(Int(maxDisplacement.rounded()))pt")
        }
        baseline = nil
    }

    @objc private func tick() {
        guard let view, let window = view.window, CACurrentMediaTime() >= settleUntil else { return }
        let frame = view.convert(view.bounds, to: nil)
        // Only a new window size (rotation) resets the baseline; a scaled or shifted
        // web view inside the same window is exactly the movement being measured.
        guard let start = baseline, windowSize == window.bounds.size else {
            baseline = frame
            windowSize = window.bounds.size
            return
        }
        let moved = max(abs(frame.minX - start.minX), abs(frame.minY - start.minY),
                        abs(frame.maxX - start.maxX), abs(frame.maxY - start.maxY))
        guard moved > maxDisplacement else { return }
        let first = maxDisplacement <= 1 && moved > 1
        maxDisplacement = moved
        if first { onDisplaced?(moved) }
    }
}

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
      const pageMoved=moved, seeked=bar.value!==value;
      start=null;
      // The app reports native movement of the whole web view (WebKit's fullscreen window)
      // within a frame or two; wait briefly so it is included.
      setTimeout(()=>{
        statusNode.textContent=pageMoved?'Moved':window.__qfNativeDisplaced?'Native moved':seeked?'Stable seek':'No seek';
      },400);
    };
    document.onpointercancel=()=>{cancelAnimationFrame(frame);start=null;statusNode.textContent='Cancelled'};
    </script>
    """
}
#endif
