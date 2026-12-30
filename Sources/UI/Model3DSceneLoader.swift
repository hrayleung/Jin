import AppKit
import SceneKit

/// A model ready to show. Built off the main thread, then only touched on it.
struct Model3DPreviewScene: @unchecked Sendable {
    let scene: SCNScene
    let camera: SCNNode
    /// The point the camera turns around.
    let center: SCNVector3
}

/// Opens a 3D file as a lit scene with a camera that frames the model.
enum Model3DSceneLoader {
    /// Formats Jin can show. macOS can't read FBX, and a `.gltf` file keeps its textures in other files.
    private static let previewableExtensions: Set<String> = ["glb", "usdz", "obj", "stl", "ply"]
    private static let fieldOfView = 32.0

    static func canPreview(_ url: URL?) -> Bool {
        guard let url, url.isFileURL else { return false }
        return previewableExtensions.contains(url.pathExtension.lowercased())
    }

    static func preview(for url: URL) throws -> Model3DPreviewScene {
        let scene: SCNScene
        if url.pathExtension.lowercased() == "glb" {
            scene = try GLBSceneLoader.scene(from: Data(contentsOf: url, options: .mappedIfSafe))
        } else {
            scene = try SCNScene(url: url)
            if url.pathExtension.lowercased() != "usdz" { usePlainMaterial(in: scene.rootNode) }
        }

        let box = scene.rootNode.boundingBox
        let (low, high) = (simd_float3(box.min), simd_float3(box.max))
        let center = (low + high) / 2
        let radius = simd_length(high - low) / 2
        guard radius.isFinite, radius > 0 else { throw GLBSceneLoader.Failure.empty }
        light(scene)
        return Model3DPreviewScene(
            scene: scene, camera: addCamera(to: scene, center: center, radius: radius), center: SCNVector3(center)
        )
    }

    private static func addCamera(to scene: SCNScene, center: simd_float3, radius: Float) -> SCNNode {
        let camera = SCNCamera()
        camera.fieldOfView = fieldOfView
        camera.automaticallyAdjustsZRange = true
        let node = SCNNode()
        node.camera = camera
        // glTF models face +Z, so this looks at their front from slightly above and to the side.
        let direction = simd_normalize(simd_float3(0.45, 0.3, 1))
        node.simdPosition = center + direction * radius / Float(sin(fieldOfView * .pi / 360))
        node.simdLook(at: center)
        scene.rootNode.addChildNode(node)
        return node
    }

    /// Physically based materials get most of their look from what surrounds them, so an empty scene renders black.
    private static func light(_ scene: SCNScene) {
        scene.lightingEnvironment.contents = studio
        scene.lightingEnvironment.intensity = 0.9
        let key = SCNLight()
        key.type = .directional
        key.intensity = 450
        let node = SCNNode()
        node.light = key
        node.simdLook(at: simd_float3(-0.6, -0.8, -1))
        scene.rootNode.addChildNode(node)
    }

    /// A soft white room, brightest overhead, as a panorama.
    private static let studio: CGImage? = {
        let size = (width: 256, height: 128)
        guard let context = CGContext(
            data: nil, width: size.width, height: size.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ), let gradient = CGGradient(
            colorSpace: CGColorSpaceCreateDeviceGray(), colorComponents: [1, 1, 0.7, 1, 0.3, 1], locations: [0, 0.5, 1], count: 3
        ) else { return nil }
        context.drawLinearGradient(
            gradient, start: CGPoint(x: 0, y: size.height), end: .zero, options: []
        )
        return context.makeImage()
    }()

    /// OBJ, STL and PLY files arrive without their materials.
    private static func usePlainMaterial(in root: SCNNode) {
        root.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry else { return }
            geometry.materials = [GLBSceneLoader.plainMaterial()]
        }
    }
}
