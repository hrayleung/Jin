import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// A file in the chat, with the name it goes by. On disk its name is a UUID.
struct MediaFile: Equatable {
    let url: URL
    let name: String

    /// - Parameter title: What the chat calls it. It gets the file's extension unless it has it already.
    init(url: URL, title: String) {
        self.url = url
        let safe = title.map { "/:".contains($0) ? "-" : $0 }.reduce(into: "") { $0.append($1) }
        let fileExtension = url.pathExtension
        let hasExtension = fileExtension.isEmpty || safe.lowercased().hasSuffix(".\(fileExtension.lowercased())")
        name = hasExtension ? safe : "\(safe).\(fileExtension)"
    }
}

/// What the menus of a file in the chat do.
@MainActor
enum MediaFileActions {
    struct DownloadFailure: LocalizedError {
        var errorDescription: String? { "The file couldn't be downloaded. Its link may have expired." }
    }

    /// Nothing on a Mac opens GLB or FBX by default. Trying would only bring up an error.
    static func canOpen(_ url: URL) -> Bool {
        guard url.isFileURL else { return true }
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return NSWorkspace.shared.urlForApplication(toOpen: type) != nil
    }

    static func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    /// Asks where to put a copy.
    static func save(_ file: MediaFile) {
        let panel = NSSavePanel()
        panel.prompt = "Save"
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = file.name
        if let type = UTType(filenameExtension: file.url.pathExtension) { panel.allowedContentTypes = [type] }
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        Task {
            do {
                try await copy(file.url, to: destination)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    /// Copies a file, downloading one that is only a link so far. A file already there is replaced only once the copy is
    /// complete.
    static func copy(_ url: URL, to destination: URL) async throws {
        guard let source = url.isFileURL ? url : await MessageMediaAssetPersistenceSupport.persistRemoteVideoToDisk(from: url) else {
            throw DownloadFailure()
        }
        try await Task.detached(priority: .userInitiated) {
            let files = FileManager.default
            let folder = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: destination, create: true)
            defer { try? files.removeItem(at: folder) }
            let copy = folder.appendingPathComponent(destination.lastPathComponent)
            try files.copyItem(at: source, to: copy)
            if files.fileExists(atPath: destination.path) {
                _ = try files.replaceItemAt(destination, withItemAt: copy)
            } else {
                try files.moveItem(at: copy, to: destination)
            }
        }.value
    }

    /// A file that is only a link so far is saved first.
    static func revealInFinder(_ url: URL) {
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

    static func copyLocation(_ url: URL) {
        PasteboardSupport.writeString(url.isFileURL ? url.path : url.absoluteString)
    }

    static func copyLocationTitle(for url: URL) -> String {
        url.isFileURL ? "Copy Path" : "Copy URL"
    }

    static func dragProvider(for url: URL) -> NSItemProvider {
        (url.isFileURL ? NSItemProvider(contentsOf: url) : nil) ?? NSItemProvider(object: url as NSURL)
    }
}

/// The items of a file's menu in SwiftUI.
struct MediaFileMenuItems: View {
    let file: MediaFile
    /// Off beside a button that saves.
    var showsSave = true

    var body: some View {
        if MediaFileActions.canOpen(file.url) {
            Button { MediaFileActions.open(file.url) } label: { Label("Open", systemImage: "arrow.up.right.square") }
        }
        if showsSave {
            Button { MediaFileActions.save(file) } label: { Label("Save As…", systemImage: "square.and.arrow.down") }
        }
        Button { MediaFileActions.revealInFinder(file.url) } label: { Label("Reveal in Finder", systemImage: "folder") }
        Divider()
        Button { MediaFileActions.copyLocation(file.url) } label: {
            Label(MediaFileActions.copyLocationTitle(for: file.url), systemImage: "doc.on.doc")
        }
    }
}

/// The same menu for media shown in an AppKit view. SwiftUI's `.contextMenu` never sees clicks there.
@MainActor
final class MediaFileMenu: NSObject {
    var file: MediaFile?

    func makeMenu() -> NSMenu? {
        guard let file else { return nil }
        let menu = NSMenu()
        if MediaFileActions.canOpen(file.url) {
            menu.addItem(item("Open", symbol: "arrow.up.right.square", action: #selector(open)))
        }
        menu.addItem(item("Save As…", symbol: "square.and.arrow.down", action: #selector(save)))
        menu.addItem(item("Reveal in Finder", symbol: "folder", action: #selector(revealInFinder)))
        menu.addItem(.separator())
        menu.addItem(item(MediaFileActions.copyLocationTitle(for: file.url), symbol: "doc.on.doc", action: #selector(copyLocation)))
        return menu
    }

    private func item(_ title: String, symbol: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }

    @objc private func open() {
        (file?.url).map(MediaFileActions.open)
    }

    @objc private func save() {
        file.map(MediaFileActions.save)
    }

    @objc private func revealInFinder() {
        (file?.url).map(MediaFileActions.revealInFinder)
    }

    @objc private func copyLocation() {
        (file?.url).map(MediaFileActions.copyLocation)
    }
}
