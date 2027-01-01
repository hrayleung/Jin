import SceneKit
import SwiftUI

/// A 3D model on its stage. Drag to turn it, pinch to zoom.
struct Model3DStageView: View {
    let file: MediaFile
    let preview: Model3DPreviewScene?
    /// Counts up to put the model back the way it was.
    let resets: Int
    let onMove: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Its shape doesn't depend on the model, so the chat doesn't jump when one finishes loading.
        Color.clear
            .aspectRatio(Model3DSceneLoader.aspectRatio, contentMode: .fit)
            .overlay {
                if let preview {
                    Model3DSceneView(preview: preview, file: file, resets: resets, onMove: onMove)
                        .help("Drag to turn, pinch to zoom")
                        .transition(.opacity)
                } else {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: preview == nil)
            .background(backdrop)
            .accessibilityElement()
            .accessibilityLabel("3D model")
    }

    /// Light behind the model, falling off toward the edges.
    private var backdrop: some View {
        GeometryReader { proxy in
            RadialGradient(
                colors: [JinSemanticColor.stageCenter, JinSemanticColor.stageEdge],
                center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: proxy.size.width * 0.62
            )
        }
    }
}

private struct Model3DSceneView: NSViewRepresentable {
    let preview: Model3DPreviewScene
    let file: MediaFile
    let resets: Int
    let onMove: () -> Void

    func makeNSView(context: Context) -> Model3DOrbitView {
        let view = Model3DOrbitView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = true
        show(in: view)
        return view
    }

    func updateNSView(_ view: Model3DOrbitView, context: Context) {
        view.onMove = onMove
        if view.scene !== preview.scene { show(in: view) }
        if view.resets != resets {
            view.resets = resets
            SCNTransaction.begin()
            SCNTransaction.animationDuration = context.environment.accessibilityReduceMotion ? 0 : 0.35
            view.pointOfView = preview.camera
            SCNTransaction.commit()
        }
    }

    private func show(in view: Model3DOrbitView) {
        view.scene = preview.scene
        view.pointOfView = preview.camera
        view.defaultCameraController.interactionMode = .orbitTurntable
        view.defaultCameraController.target = SCNVector3Zero
        view.fileMenu.file = file
        view.resets = resets
    }
}

final class Model3DOrbitView: SCNView {
    let fileMenu = MediaFileMenu()
    var onMove: () -> Void = {}
    fileprivate var resets = 0

    /// The composer keeps the keyboard while a model is turned.
    override var acceptsFirstResponder: Bool { false }

    /// Jin's windows move by their background, which a see-through view counts as.
    override var mouseDownCanMoveWindow: Bool { false }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
        onMove()
    }

    override func magnify(with event: NSEvent) {
        super.magnify(with: event)
        onMove()
    }

    override func rotate(with event: NSEvent) {
        super.rotate(with: event)
        onMove()
    }

    /// The wheel scrolls the chat. SceneKit would zoom with it and trap the page under the pointer.
    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        fileMenu.makeMenu()
    }
}

/// The last few models shown, so that scrolling back to one doesn't load it again.
@MainActor
enum Model3DPreviewCache {
    private final class Entry {
        let preview: Model3DPreviewScene
        init(_ preview: Model3DPreviewScene) { self.preview = preview }
    }

    private static let cache: NSCache<NSURL, Entry> = {
        let cache = NSCache<NSURL, Entry>()
        cache.countLimit = 4
        return cache
    }()

    static func preview(of url: URL) -> Model3DPreviewScene? {
        cache.object(forKey: url as NSURL)?.preview
    }

    static func read(_ url: URL) async -> Model3DPreviewScene? {
        let preview = await Task.detached(priority: .userInitiated) {
            try? Model3DSceneLoader.preview(for: url)
        }.value
        if let preview { cache.setObject(Entry(preview), forKey: url as NSURL) }
        return preview
    }
}
