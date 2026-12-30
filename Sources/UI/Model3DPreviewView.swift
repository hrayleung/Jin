import SceneKit
import SwiftUI

/// A 3D model in the chat. Drag to turn it, pinch to zoom.
///
/// Its size is fixed so that the chat doesn't jump when a model finishes loading. A file that turns out to be
/// unreadable leaves nothing behind, and the file row below it remains.
struct Model3DPreviewView: View {
    let url: URL

    @State private var preview: Model3DPreviewScene?
    @State private var loadFailed = false

    var body: some View {
        if !loadFailed {
            ZStack {
                if let preview {
                    Model3DSceneView(preview: preview, url: url)
                        .help("Drag to turn, pinch to zoom")
                } else {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .frame(maxWidth: 560)
            .frame(height: 320)
            .jinSurface(.neutral, cornerRadius: JinRadius.small)
            .clipShape(RoundedRectangle(cornerRadius: JinRadius.small, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel("3D model")
            .task(id: url) { await load() }
        }
    }

    private func load() async {
        if let cached = Model3DPreviewCache.scene(for: url) {
            preview = cached
            return
        }
        let url = url
        let loaded = await Task.detached(priority: .userInitiated) {
            try? Model3DSceneLoader.preview(for: url)
        }.value
        guard !Task.isCancelled else { return }
        if let loaded { Model3DPreviewCache.store(loaded, for: url) }
        preview = loaded
        loadFailed = loaded == nil
    }
}

/// The last few models shown, so that scrolling back to one doesn't load it again.
@MainActor
private enum Model3DPreviewCache {
    private final class Entry {
        let preview: Model3DPreviewScene
        init(_ preview: Model3DPreviewScene) { self.preview = preview }
    }

    private static let cache: NSCache<NSURL, Entry> = {
        let cache = NSCache<NSURL, Entry>()
        cache.countLimit = 4
        return cache
    }()

    static func scene(for url: URL) -> Model3DPreviewScene? {
        cache.object(forKey: url as NSURL)?.preview
    }

    static func store(_ preview: Model3DPreviewScene, for url: URL) {
        cache.setObject(Entry(preview), forKey: url as NSURL)
    }
}

private struct Model3DSceneView: NSViewRepresentable {
    let preview: Model3DPreviewScene
    let url: URL

    func makeNSView(context: Context) -> Model3DOrbitView {
        let view = Model3DOrbitView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = true
        show(in: view)
        return view
    }

    func updateNSView(_ view: Model3DOrbitView, context: Context) {
        if view.scene !== preview.scene { show(in: view) }
    }

    private func show(in view: Model3DOrbitView) {
        view.scene = preview.scene
        view.pointOfView = preview.camera
        view.defaultCameraController.interactionMode = .orbitTurntable
        view.defaultCameraController.target = preview.center
        view.fileMenu.url = url
    }
}

final class Model3DOrbitView: SCNView {
    let fileMenu = MediaFileMenu()

    /// The composer keeps the keyboard while a model is turned.
    override var acceptsFirstResponder: Bool { false }

    /// Jin's windows move by their background, which a see-through view counts as.
    override var mouseDownCanMoveWindow: Bool { false }

    /// The wheel scrolls the chat. SceneKit would zoom with it and trap the page under the pointer.
    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        fileMenu.makeMenu()
    }
}
