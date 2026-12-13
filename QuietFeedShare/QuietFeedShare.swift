import UIKit
import UniformTypeIdentifiers

@MainActor
final class ShareViewController: UIViewController {
    private let symbol = UIImageView(image: UIImage(systemName: "bookmark.fill"))
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let doneButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        configureView()
        Task { await importSharedLink() }
    }

    private func configureView() {
        view.backgroundColor = .systemBackground
        symbol.tintColor = .systemTeal
        symbol.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 34, weight: .semibold)
        titleLabel.font = .preferredFont(forTextStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.text = "Save to QuietFeed"
        detailLabel.font = .preferredFont(forTextStyle: .body)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = .secondaryLabel
        detailLabel.textAlignment = .center
        detailLabel.numberOfLines = 0
        detailLabel.text = "Checking this link…"
        var configuration = UIButton.Configuration.filled()
        configuration.title = "Done"
        configuration.cornerStyle = .large
        doneButton.configuration = configuration
        doneButton.isHidden = true
        doneButton.addTarget(self, action: #selector(finish), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [symbol, titleLabel, detailLabel, doneButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            doneButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 140),
            doneButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    private func importSharedLink() async {
        guard let url = await sharedURL(),
              let validated = SharedWatchLaterValidator.validate(url, providers: SharedWatchLaterValidator.defaultProviders) else {
            showResult("Unsupported link", detail: "Share an HTTPS media link from a supported platform. Sign-in and checkout links cannot be saved.", symbol: "exclamationmark.triangle.fill")
            return
        }
        if WatchLaterInbox.isKnownSaved(validated.canonicalKey) {
            showResult("Already saved", detail: "This item is already in your QuietFeed Saved Library.", symbol: "checkmark.circle.fill")
            return
        }
        let suggestedTitle = extensionContext?.inputItems
            .compactMap { ($0 as? NSExtensionItem)?.attributedContentText?.string }
            .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        switch WatchLaterInbox.enqueue(validated.url, suggestedTitle: suggestedTitle) {
        case .queued:
            showResult("Queued for Watch Later", detail: "Open QuietFeed to finish saving this link to your shared library.", symbol: "checkmark.circle.fill")
        case .duplicate:
            showResult("Already queued", detail: "QuietFeed will save this item when the app next opens.", symbol: "clock.badge.checkmark")
        case .failed:
            showResult("Couldn’t queue this link", detail: "The link was not removed. Try sharing it again.", symbol: "exclamationmark.triangle.fill")
        }
    }

    private func sharedURL() async -> URL? {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem])?
            .flatMap { $0.attachments ?? [] } ?? []
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            if let url = await loadURL(from: provider) {
                return url
            }
        }
        return nil
    }

    private func loadURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadObject(ofClass: NSURL.self) { object, _ in
                continuation.resume(returning: object as? URL)
            }
        }
    }

    private func showResult(_ title: String, detail: String, symbol name: String) {
        titleLabel.text = title
        detailLabel.text = detail
        symbol.image = UIImage(systemName: name)
        doneButton.isHidden = false
        UIAccessibility.post(notification: .screenChanged, argument: titleLabel)
    }

    @objc private func finish() {
        extensionContext?.completeRequest(returningItems: nil)
    }
}
