import AppKit

/// The right-click menu of media shown in an AppKit view. SwiftUI's `.contextMenu` never sees clicks there.
@MainActor
final class MediaFileMenu: NSObject {
    var url: URL?

    func makeMenu() -> NSMenu? {
        guard let url else { return nil }
        let menu = NSMenu()
        menu.addItem(item("Open", symbol: "arrow.up.right.square", action: #selector(open)))
        menu.addItem(item("Reveal in Finder", symbol: "folder", action: #selector(revealInFinder)))
        menu.addItem(.separator())
        menu.addItem(item(url.isFileURL ? "Copy Path" : "Copy URL", symbol: "doc.on.doc", action: #selector(copyPathOrURL)))
        return menu
    }

    private func item(_ title: String, symbol: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }

    @objc private func open() {
        guard let url else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func revealInFinder() {
        guard let url else { return }
        guard !url.isFileURL else {
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return
        }
        Task {
            if let localURL = await MessageMediaAssetPersistenceSupport.persistRemoteVideoToDisk(from: url) {
                NSWorkspace.shared.activateFileViewerSelecting([localURL])
            }
        }
    }

    @objc private func copyPathOrURL() {
        guard let url else { return }
        PasteboardSupport.writeString(url.isFileURL ? url.path : url.absoluteString)
    }
}
