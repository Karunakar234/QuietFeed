import Foundation
import Testing
import UIKit
import WebKit

/// TEMPORARY diagnostic: lists pinned elements on YouTube's watch page. Delete after use.
@MainActor
struct TempWatchStickyProbe {
    @Test func dumpStickyElements() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 440, height: 956)
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: window.bounds, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
        window.addSubview(webView)
        window.isHidden = false
        webView.load(URLRequest(url: URL(string: "https://m.youtube.com/watch?v=jNQXAC9IVRw")!))
        try await Task.sleep(for: .seconds(12))
        _ = try? await webView.evaluateJavaScript("window.scrollTo(0, 900)")
        try await Task.sleep(for: .seconds(3))
        let script = """
        (function(){
          var out = [];
          document.querySelectorAll('*').forEach(function(el){
            var cs = getComputedStyle(el);
            if (cs.position !== 'sticky' && cs.position !== 'fixed') return;
            var r = el.getBoundingClientRect();
            if (r.height === 0) return;
            out.push(el.tagName.toLowerCase() + '.' + (el.className && el.className.baseVal === undefined ? String(el.className).slice(0,80) : '') +
              ' pos=' + cs.position + ' top=' + cs.top + ' rect=' + Math.round(r.top) + '..' + Math.round(r.bottom) +
              ' styleAttr=' + (el.getAttribute('style')||'').slice(0,120) + ' parent=' + el.parentElement.tagName.toLowerCase() + '.' + String(el.parentElement.className).slice(0,60));
          });
          var root = getComputedStyle(document.documentElement);
          var vars = [];
          for (var i = 0; i < root.length; i++) { var n = root[i]; if (/header|topbar|player|sticky|chip/i.test(n)) vars.push(n + ':' + root.getPropertyValue(n).trim()); }
          return location.href + '\\n' + out.join('\\n') + '\\nVARS ' + vars.join(' | ');
        })()
        """
        let result = (try? await webView.evaluateJavaScript(script) as? String) ?? "unavailable"
        print("QFPROBE-BEGIN\n\(result)\nQFPROBE-END")
        window.isHidden = true
    }
}
