import Foundation

/// Page scripts shipped as bundle resources (`QuietFeed/Web/Scripts/*.js`) instead of Swift string
/// literals, so the Node tests in `Tests/js` run the exact file WebKit receives.
///
/// The `QuietFeed` folder is synchronised into the app target, so every `.js` file under it is copied
/// into the bundle root; names must stay unique across the target (`FilterEngine.js` included).
/// Each file holds exactly the text its former literal produced: no Swift escapes or indentation.
enum BundledScript {
    /// The script's text. A missing resource is a packaging bug: it stops DEBUG builds and yields an
    /// empty script in release, so a page loses one enhancement rather than the app crashing.
    static func source(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "js"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            assertionFailure("Scripts/\(name).js missing from the app bundle")
            return ""
        }
        return text
    }
}
