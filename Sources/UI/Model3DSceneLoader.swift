import AppKit
import SceneKit

/// A model ready to show. Built off the main thread, then only touched on it.
struct Model3DPreviewScene: @unchecked Sendable {
    let scene: SCNScene
    let camera: SCNNode
    let triangleCount: Int
}

/// Opens a 3D file and puts it on a stage: centered, scaled to one size, lit, and standing on its own shadow.
enum Model3DSceneLoader {
    /// Width over height of the view that a model is framed for.
    static let aspectRatio: CGFloat = 1.5

    /// Formats Jin can show. macOS can't read FBX, and a `.gltf` file keeps its textures in other files.
    private static let previewableExtensions: Set<String> = ["glb", "usdz", "obj", "stl", "ply"]

    static func canPreview(_ url: URL?) -> Bool {
        guard let url, url.isFileURL else { return false }
        return previewableExtensions.contains(url.pathExtension.lowercased())
    }

    static func preview(for url: URL) throws -> Model3DPreviewScene {
        let scene: SCNScene
        switch url.pathExtension.lowercased() {
        case "glb":
            scene = try GLBSceneLoader.scene(from: Data(contentsOf: url, options: .mappedIfSafe))
        case "usdz":
            scene = try SCNScene(url: url)
        default:
            scene = try SCNScene(url: url)
            finishPlainMeshes(in: scene.rootNode)
        }
        let triangleCount = triangleCount(in: scene.rootNode)
        let (outline, floor) = try putOnStage(scene)
        light(scene, floor: floor)
        return Model3DPreviewScene(scene: scene, camera: addCamera(to: scene, framing: outline), triangleCount: triangleCount)
    }

    // MARK: - Model

    /// Models come in any unit, from millimeters to meters, so each one is scaled to fit a sphere of radius 1 around
    /// the origin. Everything else on the stage can then have a fixed size.
    private static func putOnStage(_ scene: SCNScene) throws -> (outline: Model3DOutline, floor: Float) {
        let model = SCNNode()
        scene.rootNode.childNodes.forEach(model.addChildNode)
        let box = model.boundingBox
        let (low, high) = (simd_float3(box.min), simd_float3(box.max))
        let radius = simd_length(high - low) / 2
        guard radius.isFinite, radius > 0 else { throw GLBSceneLoader.Failure.empty }
        model.simdScale = simd_float3(repeating: 1 / radius)
        model.simdPosition = -(low + high) / 2 / radius
        scene.rootNode.addChildNode(model)

        let halfHeight = (high.y - low.y) / 2 / radius
        var outline = Model3DOutline(halfHeight: halfHeight)
        let toStage = scene.rootNode.simdWorldTransform.inverse
        model.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry else { return }
            let transform = toStage * node.simdWorldTransform
            geometry.forEachVertex(.vertex) { vertex in
                let point = transform * simd_float4(vertex, 1)
                outline.insert(simd_float3(point.x, point.y, point.z))
            }
        }
        return (outline, -halfHeight)
    }

    /// OBJ, STL and PLY files arrive without their materials, and often without usable normals. STL allows them to be
    /// zero, which would show the model as one flat shape.
    private static func finishPlainMeshes(in root: SCNNode) {
        root.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry else { return }
            var hasNormals = false
            geometry.forEachVertex(.normal) { hasNormals = hasNormals || $0 != .zero }
            let finished = hasNormals ? geometry : geometry.withSmoothNormals()
            finished.materials = [GLBSceneLoader.plainMaterial()]
            node.geometry = finished
        }
    }

    private static func triangleCount(in root: SCNNode) -> Int {
        var count = 0
        root.enumerateHierarchy { node, _ in
            for element in node.geometry?.elements ?? [] where [.triangles, .triangleStrip].contains(element.primitiveType) {
                count += element.primitiveCount
            }
        }
        return count
    }

    // MARK: - Camera

    private static func addCamera(to scene: SCNScene, framing outline: Model3DOutline) -> SCNNode {
        let camera = SCNCamera()
        camera.fieldOfView = 28
        camera.projectionDirection = .vertical
        camera.zNear = 0.05
        camera.zFar = 60
        let node = SCNNode()
        node.camera = camera
        // glTF models face +Z, so this looks at their front from slightly above and to the side.
        let direction = simd_normalize(simd_float3(0.5, 0.26, 1))
        node.simdPosition = direction * outline.distance(
            toFitFrom: direction, fieldOfView: Float(camera.fieldOfView), aspectRatio: Float(aspectRatio)
        )
        node.simdLook(at: .zero)
        scene.rootNode.addChildNode(node)
        return node
    }

    // MARK: - Light

    private static func light(_ scene: SCNScene, floor: Float) {
        // Physically based materials get most of their look from what surrounds them. Without it they are black.
        scene.lightingEnvironment.contents = studio
        scene.lightingEnvironment.intensity = 1.3
        addLight(to: scene, from: simd_float3(0.9, 1.1, 1.6), intensity: 430)

        // Close to straight overhead, so that the shadow stays under the model from every side.
        let ceiling = addLight(to: scene, from: simd_float3(0.25, 4, 0.35), intensity: 200)
        ceiling.castsShadow = true
        ceiling.shadowMode = .forward
        ceiling.shadowColor = NSColor(white: 0, alpha: 0.34)
        // Few, large texels blur into a soft edge. A sharper map shows rings in it.
        ceiling.shadowMapSize = CGSize(width: 128, height: 128)
        ceiling.shadowRadius = 3.2
        ceiling.shadowSampleCount = 64
        ceiling.automaticallyAdjustsShadowProjection = false
        ceiling.orthographicScale = 1.7
        ceiling.zNear = 0.1
        ceiling.zFar = 8

        let ground = SCNPlane(width: 12, height: 12)
        let shadowCatcher = SCNMaterial()
        shadowCatcher.lightingModel = .shadowOnly
        ground.materials = [shadowCatcher]
        let node = SCNNode(geometry: ground)
        node.simdEulerAngles.x = -.pi / 2
        // Just below the model, whose flat parts would flicker on a floor at the same height.
        node.simdPosition.y = floor - 0.005
        node.castsShadow = false
        scene.rootNode.addChildNode(node)
    }

    @discardableResult
    private static func addLight(to scene: SCNScene, from position: simd_float3, intensity: CGFloat) -> SCNLight {
        let light = SCNLight()
        light.type = .directional
        light.intensity = intensity
        let node = SCNNode()
        node.light = light
        node.simdPosition = position
        node.simdLook(at: .zero)
        scene.rootNode.addChildNode(node)
        return light
    }

    /// The room around the model, as a panorama: a bright ceiling, soft boxes to reflect in glossy surfaces, and a dim
    /// floor to give them contrast.
    private static let studio: CGImage? = {
        let (width, height) = (512.0, 256.0)
        let gray = CGColorSpaceCreateDeviceGray()
        guard let context = CGContext(
            data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0, space: gray,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ), let room = CGGradient(
            colorSpace: gray, colorComponents: [0.66, 1, 0.46, 1, 0.3, 1, 0.2, 1], locations: [0, 0.42, 0.56, 1], count: 4
        ) else { return nil }
        context.drawLinearGradient(room, start: CGPoint(x: 0, y: height), end: .zero, options: [])

        let softBoxes: [(frame: CGRect, brightness: CGFloat, blur: CGFloat)] = [
            (CGRect(x: 0, y: 0.86, width: 1, height: 0.14), 1, 40),
            (CGRect(x: 0.1, y: 0.5, width: 0.1, height: 0.3), 1, 14),
            (CGRect(x: 0.6, y: 0.48, width: 0.13, height: 0.34), 0.95, 18),
            (CGRect(x: 0.86, y: 0.52, width: 0.06, height: 0.24), 0.8, 12),
        ]
        for (frame, brightness, blur) in softBoxes {
            let color = CGColor(gray: brightness, alpha: 1)
            context.setShadow(offset: .zero, blur: blur, color: color)
            context.setFillColor(color)
            context.fill(frame.applying(CGAffineTransform(scaleX: width, y: height)))
        }
        return context.makeImage()
    }()
}

/// How far a model reaches at each height, which is the shape it sweeps as it turns.
struct Model3DOutline {
    private static let levels = 64

    private let halfHeight: Float
    private var reach = [Float](repeating: 0, count: levels)

    init(halfHeight: Float) {
        self.halfHeight = halfHeight
    }

    mutating func insert(_ point: simd_float3) {
        // Files come from the web, and a coordinate that isn't a number would stop the app here.
        guard simd_length(point).isFinite else { return }
        let height = halfHeight > 0 ? (point.y / halfHeight + 1) / 2 : 0
        let level = Int(min(max(height, 0), 1) * Float(Self.levels - 1))
        reach[level] = max(reach[level], simd_length(simd_float2(point.x, point.z)))
    }

    /// The nearest distance from which no part of the model leaves the frame, however far it is turned. The margin
    /// leaves room for its shadow.
    func distance(toFitFrom direction: simd_float3, fieldOfView: Float, aspectRatio: Float) -> Float {
        let right = simd_normalize(simd_cross(simd_float3(0, 1, 0), direction))
        let up = simd_cross(direction, right)
        let slope = tan(fieldOfView * .pi / 360)
        let (tall, wide) = (slope * 0.8, slope * aspectRatio * 0.88)
        let turns = 48

        var distance: Float = 0
        for (level, radius) in reach.enumerated() where radius > 0 {
            for edge in [level, level + 1] {
                let height = halfHeight * (min(Float(edge) / Float(Self.levels - 1), 1) * 2 - 1)
                for turn in 0..<turns {
                    let angle = Float(turn) / Float(turns) * 2 * .pi
                    let point = simd_float3(cos(angle) * radius, height, sin(angle) * radius)
                    let needed = max(abs(simd_dot(point, up)) / tall, abs(simd_dot(point, right)) / wide)
                    distance = max(distance, simd_dot(point, direction) + needed)
                }
            }
        }
        // A file SceneKit read without plain vertex data still fits in the unit sphere it was scaled to.
        return distance > 0 ? distance : 1 / sin(atan(tall))
    }
}

private extension SCNGeometry {
    func forEachVertex(_ semantic: SCNGeometrySource.Semantic, _ body: (simd_float3) -> Void) {
        let size = MemoryLayout<Float>.size
        guard let source = sources(for: semantic).first, source.usesFloatComponents, source.bytesPerComponent == size,
              source.componentsPerVector >= 3, source.vectorCount > 0,
              source.dataOffset + (source.vectorCount - 1) * source.dataStride + 3 * size <= source.data.count else { return }
        source.data.withUnsafeBytes { bytes in
            for index in 0..<source.vectorCount {
                let offset = source.dataOffset + index * source.dataStride
                body(simd_float3(
                    bytes.loadUnaligned(fromByteOffset: offset, as: Float.self),
                    bytes.loadUnaligned(fromByteOffset: offset + size, as: Float.self),
                    bytes.loadUnaligned(fromByteOffset: offset + 2 * size, as: Float.self)
                ))
            }
        }
    }

    func withSmoothNormals() -> SCNGeometry {
        var positions: [simd_float3] = []
        forEachVertex(.vertex) { positions.append($0) }
        guard !positions.isEmpty else { return self }
        var normals = [simd_float3](repeating: .zero, count: positions.count)
        for element in elements where element.primitiveType == .triangles {
            let corners = element.vertexIndices
            for corner in stride(from: 0, to: corners.count - 2, by: 3) {
                let (a, b, c) = (corners[corner], corners[corner + 1], corners[corner + 2])
                guard max(a, b, c) < positions.count else { continue }
                // Longer for larger triangles, so they count for more.
                let normal = simd_cross(positions[b] - positions[a], positions[c] - positions[a])
                for index in [a, b, c] { normals[index] += normal }
            }
        }
        let source = SCNGeometrySource(normals: normals.map { normal in
            let length = simd_length(normal)
            return SCNVector3(length > 0 ? normal / length : simd_float3(0, 1, 0))
        })
        return SCNGeometry(sources: sources.filter { $0.semantic != .normal } + [source], elements: elements)
    }
}

private extension SCNGeometryElement {
    var vertexIndices: [Int] {
        let count = min(primitiveCount * 3, bytesPerIndex > 0 ? data.count / bytesPerIndex : 0)
        return data.withUnsafeBytes { bytes in
            (0..<count).map { index in
                switch bytesPerIndex {
                case 1: return Int(bytes[index])
                case 2: return Int(bytes.loadUnaligned(fromByteOffset: index * 2, as: UInt16.self))
                default: return Int(bytes.loadUnaligned(fromByteOffset: index * bytesPerIndex, as: UInt32.self))
                }
            }
        }
    }
}
