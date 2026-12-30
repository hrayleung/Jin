import AppKit
import ImageIO
import SceneKit

/// Builds a SceneKit scene from a binary glTF 2.0 file (`.glb`), which macOS can't open itself.
///
/// It covers what generated models contain: triangle meshes with textures or vertex colors. Rigged models show their
/// rest pose. A file that needs more, such as Draco-compressed geometry, throws, and the chat shows it as a plain file.
///
/// Files come from the web, so every offset and index is checked before it is used.
enum GLBSceneLoader {
    enum Failure: Error, Equatable {
        case notGLB
        case malformed
        case unsupported(String)
        case empty
    }

    static func scene(from data: Data) throws -> SCNScene {
        let builder = try GLBSceneBuilder(file: GLBFile(data))
        return try builder.scene()
    }

    /// Lit so that a plain mesh reads as plaster. glTF's own default is a rough metal, which looks almost black.
    static func plainMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(white: 0.8, alpha: 1)
        material.metalness.contents = 0.0
        material.roughness.contents = 0.8
        material.isDoubleSided = true
        return material
    }
}

// MARK: - File

/// The two chunks of a GLB file: a JSON document and the bytes it points into.
private struct GLBFile {
    let document: GLTFDocument
    let binary: Data

    init(_ data: Data) throws {
        func word(at offset: Int) throws -> Int {
            guard offset + 4 <= data.count else { throw GLBSceneLoader.Failure.malformed }
            return data.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self))) }
        }
        guard data.prefix(4) == Data("glTF".utf8), try word(at: 4) == 2 else { throw GLBSceneLoader.Failure.notGLB }

        var chunks: [Int: Data] = [:]
        var offset = 12
        while offset + 8 <= data.count {
            let length = try word(at: offset)
            let type = try word(at: offset + 4)
            let start = offset + 8
            guard length <= data.count - start else { throw GLBSceneLoader.Failure.malformed }
            let range = data.index(data.startIndex, offsetBy: start)..<data.index(data.startIndex, offsetBy: start + length)
            if chunks[type] == nil { chunks[type] = data[range] }
            offset = start + length
        }
        guard let json = chunks[0x4E4F_534A] else { throw GLBSceneLoader.Failure.malformed }
        document = try JSONDecoder().decode(GLTFDocument.self, from: json)
        binary = chunks[0x004E_4942] ?? Data()
    }

    func bytes(ofView index: Int) throws -> (data: Data, stride: Int?) {
        let view = try document.bufferViews.at(index)
        let offset = view.byteOffset ?? 0
        guard view.buffer == 0, offset >= 0, view.byteLength >= 0,
              offset <= binary.count, view.byteLength <= binary.count - offset else { throw GLBSceneLoader.Failure.malformed }
        let start = binary.index(binary.startIndex, offsetBy: offset)
        return (binary[start..<binary.index(start, offsetBy: view.byteLength)], view.byteStride)
    }

    /// How many elements an accessor has. Checked before anything is allocated for them, since a negative count would
    /// stop the app instead of throwing.
    private func elementCount(of accessor: GLTFDocument.Accessor) throws -> Int {
        guard accessor.count > 0, accessor.count <= binary.count else { throw GLBSceneLoader.Failure.malformed }
        return accessor.count
    }

    /// Calls `body` with each element's bytes, after checking that all of them are there.
    private func forEachElement(
        of accessor: GLTFDocument.Accessor,
        size: Int,
        _ body: (_ index: Int, _ bytes: UnsafeRawBufferPointer, _ offset: Int) -> Void
    ) throws {
        guard accessor.sparse == nil else { throw GLBSceneLoader.Failure.unsupported("sparse accessors") }
        guard let viewIndex = accessor.bufferView else { throw GLBSceneLoader.Failure.malformed }
        let (data, viewStride) = try bytes(ofView: viewIndex)
        let stride = viewStride ?? size
        let first = accessor.byteOffset ?? 0
        let count = try elementCount(of: accessor)
        // Compared this way round so that a huge offset can't overflow.
        guard first >= 0, stride >= size, first <= data.count - size,
              count - 1 <= (data.count - size - first) / stride else { throw GLBSceneLoader.Failure.malformed }
        data.withUnsafeBytes { bytes in
            for index in 0..<count { body(index, bytes, first + index * stride) }
        }
    }

    /// An attribute as packed floats, whatever type it is stored as.
    func floats(at index: Int) throws -> (values: [Float], width: Int) {
        let accessor = try document.accessors.at(index)
        guard let width = ["SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4][accessor.type],
              let component = GLTFComponent(rawValue: accessor.componentType) else { throw GLBSceneLoader.Failure.malformed }
        let normalized = accessor.normalized ?? false
        var values = [Float](repeating: 0, count: try elementCount(of: accessor) * width)
        try values.withUnsafeMutableBufferPointer { output in
            try forEachElement(of: accessor, size: width * component.size) { element, bytes, offset in
                for part in 0..<width {
                    output[element * width + part] = component.float(in: bytes, at: offset + part * component.size, normalized: normalized)
                }
            }
        }
        return (values, width)
    }

    func indices(at index: Int) throws -> [UInt32] {
        let accessor = try document.accessors.at(index)
        guard accessor.type == "SCALAR",
              let component = GLTFComponent(rawValue: accessor.componentType), component.isUnsignedInteger else {
            throw GLBSceneLoader.Failure.malformed
        }
        var values = [UInt32](repeating: 0, count: try elementCount(of: accessor))
        try values.withUnsafeMutableBufferPointer { output in
            try forEachElement(of: accessor, size: component.size) { element, bytes, offset in
                output[element] = component.unsigned(in: bytes, at: offset)
            }
        }
        return values
    }
}

private enum GLTFComponent: Int {
    case int8 = 5120, uint8 = 5121, int16 = 5122, uint16 = 5123, uint32 = 5125, float = 5126

    var size: Int {
        switch self {
        case .int8, .uint8: return 1
        case .int16, .uint16: return 2
        case .uint32, .float: return 4
        }
    }

    var isUnsignedInteger: Bool { self == .uint8 || self == .uint16 || self == .uint32 }

    func unsigned(in bytes: UnsafeRawBufferPointer, at offset: Int) -> UInt32 {
        switch self {
        case .uint8: return UInt32(bytes[offset])
        case .uint16: return UInt32(UInt16(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt16.self)))
        default: return UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
        }
    }

    func float(in bytes: UnsafeRawBufferPointer, at offset: Int, normalized: Bool) -> Float {
        let value: Float
        let limit: Float
        switch self {
        case .float:
            return Float(bitPattern: UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)))
        case .int8: (value, limit) = (Float(Int8(bitPattern: bytes[offset])), 127)
        case .int16: (value, limit) = (Float(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: Int16.self))), 32767)
        case .uint8: (value, limit) = (Float(unsigned(in: bytes, at: offset)), 255)
        case .uint16: (value, limit) = (Float(unsigned(in: bytes, at: offset)), 65535)
        case .uint32: (value, limit) = (Float(unsigned(in: bytes, at: offset)), Float(UInt32.max))
        }
        return normalized ? max(value / limit, -1) : value
    }
}

// MARK: - Document

/// The parts of a glTF document that a still preview needs.
private struct GLTFDocument: Decodable {
    struct Scene: Decodable { let nodes: [Int]? }

    struct Node: Decodable {
        let children: [Int]?
        let mesh: Int?
        let matrix: [Float]?
        let translation: [Float]?
        let rotation: [Float]?
        let scale: [Float]?
    }

    struct Mesh: Decodable {
        struct Primitive: Decodable {
            let attributes: [String: Int]
            let indices: Int?
            let material: Int?
            let mode: Int?
        }

        let primitives: [Primitive]
    }

    struct Accessor: Decodable {
        struct Sparse: Decodable {}

        let bufferView: Int?
        let byteOffset: Int?
        let componentType: Int
        let count: Int
        let type: String
        let normalized: Bool?
        let sparse: Sparse?
    }

    struct BufferView: Decodable {
        let buffer: Int
        let byteOffset: Int?
        let byteLength: Int
        let byteStride: Int?
    }

    struct Image: Decodable { let bufferView: Int? }

    struct Sampler: Decodable {
        let wrapS: Int?
        let wrapT: Int?
    }

    struct Texture: Decodable {
        struct Extensions: Decodable {
            struct WebP: Decodable { let source: Int? }

            enum CodingKeys: String, CodingKey { case webP = "EXT_texture_webp" }

            let webP: WebP?
        }

        let source: Int?
        let sampler: Int?
        let extensions: Extensions?
    }

    struct TextureReference: Decodable {
        let index: Int
        let texCoord: Int?
        /// Normal maps only.
        let scale: Double?
        /// Occlusion maps only.
        let strength: Double?
    }

    struct Material: Decodable {
        struct Surface: Decodable {
            let baseColorFactor: [Double]?
            let baseColorTexture: TextureReference?
            let metallicFactor: Double?
            let roughnessFactor: Double?
            let metallicRoughnessTexture: TextureReference?
        }

        struct Extensions: Decodable {
            struct Unlit: Decodable {}
            struct EmissiveStrength: Decodable { let emissiveStrength: Double? }

            enum CodingKeys: String, CodingKey {
                case unlit = "KHR_materials_unlit"
                case emissiveStrength = "KHR_materials_emissive_strength"
            }

            let unlit: Unlit?
            let emissiveStrength: EmissiveStrength?
        }

        let pbrMetallicRoughness: Surface?
        let normalTexture: TextureReference?
        let occlusionTexture: TextureReference?
        let emissiveTexture: TextureReference?
        let emissiveFactor: [Double]?
        let alphaMode: String?
        let alphaCutoff: Double?
        let doubleSided: Bool?
        let extensions: Extensions?
    }

    let scene: Int?
    let scenes: [Scene]?
    let nodes: [Node]?
    let meshes: [Mesh]?
    let accessors: [Accessor]?
    let bufferViews: [BufferView]?
    let materials: [Material]?
    let textures: [Texture]?
    let images: [Image]?
    let samplers: [Sampler]?
    let extensionsRequired: [String]?
}

private extension Optional where Wrapped: RandomAccessCollection, Wrapped.Index == Int {
    func at(_ index: Int) throws -> Wrapped.Element {
        guard let self, self.indices.contains(index) else { throw GLBSceneLoader.Failure.malformed }
        return self[index]
    }
}

// MARK: - Scene

private final class GLBSceneBuilder {
    /// Extensions a file may insist on. The material ones only change how a surface shines.
    private static func isSupported(_ requiredExtension: String) -> Bool {
        requiredExtension == "EXT_texture_webp" || requiredExtension == "KHR_mesh_quantization"
            || requiredExtension.hasPrefix("KHR_materials_")
    }

    /// Generated textures run to 8K, which would take 256 MB each for a preview a few hundred points wide.
    private static let maximumTexturePixels = 2048
    private static let maximumDepth = 64

    private let file: GLBFile
    private var document: GLTFDocument { file.document }
    private var materials: [Int: SCNMaterial] = [:]
    private var images: [String: CGImage] = [:]
    private var geometries: [Int: [SCNGeometry]] = [:]
    private var visitedNodes = Set<Int>()

    init(file: GLBFile) throws {
        self.file = file
        if let missing = file.document.extensionsRequired?.first(where: { !Self.isSupported($0) }) {
            throw GLBSceneLoader.Failure.unsupported(missing)
        }
    }

    func scene() throws -> SCNScene {
        let scene = SCNScene()
        for index in try rootNodes() {
            scene.rootNode.addChildNode(try node(at: index))
        }
        guard geometries.values.contains(where: { !$0.isEmpty }) else { throw GLBSceneLoader.Failure.empty }
        return scene
    }

    private func rootNodes() throws -> [Int] {
        if document.scenes?.isEmpty == false {
            return try document.scenes.at(document.scene ?? 0).nodes ?? []
        }
        let children = Set((document.nodes ?? []).flatMap { $0.children ?? [] })
        return (document.nodes ?? []).indices.filter { !children.contains($0) }
    }

    private func node(at index: Int, depth: Int = 0) throws -> SCNNode {
        // A node has one parent at most, so meeting one twice means the file loops.
        guard depth < Self.maximumDepth, visitedNodes.insert(index).inserted else { throw GLBSceneLoader.Failure.malformed }
        let source = try document.nodes.at(index)
        let node = SCNNode()
        if let matrix = source.matrix {
            guard matrix.count == 16 else { throw GLBSceneLoader.Failure.malformed }
            node.simdTransform = simd_float4x4(columns: (
                simd_float4(matrix[0], matrix[1], matrix[2], matrix[3]), simd_float4(matrix[4], matrix[5], matrix[6], matrix[7]),
                simd_float4(matrix[8], matrix[9], matrix[10], matrix[11]), simd_float4(matrix[12], matrix[13], matrix[14], matrix[15])
            ))
        } else {
            if let translation = source.translation, translation.count == 3 {
                node.simdPosition = simd_float3(translation[0], translation[1], translation[2])
            }
            if let rotation = source.rotation, rotation.count == 4 {
                node.simdOrientation = simd_quatf(ix: rotation[0], iy: rotation[1], iz: rotation[2], r: rotation[3])
            }
            if let scale = source.scale, scale.count == 3 {
                node.simdScale = simd_float3(scale[0], scale[1], scale[2])
            }
        }
        if let mesh = source.mesh {
            for geometry in try geometries(ofMesh: mesh) {
                node.addChildNode(SCNNode(geometry: geometry))
            }
        }
        for child in source.children ?? [] {
            node.addChildNode(try self.node(at: child, depth: depth + 1))
        }
        return node
    }

    // MARK: Meshes

    private func geometries(ofMesh index: Int) throws -> [SCNGeometry] {
        if let built = geometries[index] { return built }
        let built = try document.meshes.at(index).primitives.compactMap(geometry)
        geometries[index] = built
        return built
    }

    private func geometry(for primitive: GLTFDocument.Mesh.Primitive) throws -> SCNGeometry? {
        let mode = primitive.mode ?? 4
        // Points and lines have no surface to show.
        guard mode == 4 || mode == 5, let position = primitive.attributes["POSITION"] else { return nil }
        let (positions, width) = try file.floats(at: position)
        guard width == 3, positions.allSatisfy(\.isFinite) else { throw GLBSceneLoader.Failure.malformed }
        let vertexCount = positions.count / 3
        let indices = try primitive.indices.map(file.indices) ?? Array(0..<UInt32(vertexCount))
        let triangleCount = mode == 4 ? indices.count / 3 : indices.count - 2
        guard triangleCount > 0, indices.allSatisfy({ $0 < vertexCount }) else { throw GLBSceneLoader.Failure.malformed }

        func attribute(_ name: String, widths: ClosedRange<Int>) throws -> (values: [Float], width: Int)? {
            guard let index = primitive.attributes[name] else { return nil }
            let found = try file.floats(at: index)
            guard widths.contains(found.width), found.values.count == vertexCount * found.width else {
                throw GLBSceneLoader.Failure.malformed
            }
            return found
        }

        var sources = [Self.source(positions, semantic: .vertex, width: 3)]
        if let normals = try attribute("NORMAL", widths: 3...3) {
            sources.append(Self.source(normals.values, semantic: .normal, width: 3))
        } else if mode == 4 {
            sources.append(Self.source(Self.smoothNormals(positions, indices), semantic: .normal, width: 3))
        }
        for name in ["TEXCOORD_0", "TEXCOORD_1"] {
            guard let coordinates = try attribute(name, widths: 2...2) else { break }
            sources.append(Self.source(coordinates.values, semantic: .texcoord, width: 2))
        }
        if let colors = try attribute("COLOR_0", widths: 3...4) {
            // Alpha is left out. Generated meshes store it without meaning it.
            sources.append(Self.source(colors.values, semantic: .color, width: 3, stride: colors.width))
        }

        let element = SCNGeometryElement(
            data: indices.withUnsafeBytes { Data($0) },
            primitiveType: mode == 4 ? .triangles : .triangleStrip,
            primitiveCount: triangleCount,
            bytesPerIndex: MemoryLayout<UInt32>.size
        )
        let geometry = SCNGeometry(sources: sources, elements: [element])
        geometry.materials = [try primitive.material.map(material) ?? GLBSceneLoader.plainMaterial()]
        return geometry
    }

    private static func source(
        _ values: [Float],
        semantic: SCNGeometrySource.Semantic,
        width: Int,
        stride: Int? = nil
    ) -> SCNGeometrySource {
        let size = MemoryLayout<Float>.size
        return SCNGeometrySource(
            data: values.withUnsafeBytes { Data($0) },
            semantic: semantic,
            vectorCount: values.count / (stride ?? width),
            usesFloatComponents: true,
            componentsPerVector: width,
            bytesPerComponent: size,
            dataOffset: 0,
            dataStride: size * (stride ?? width)
        )
    }

    /// Each vertex's normal averaged from its triangles, weighted by their size.
    private static func smoothNormals(_ positions: [Float], _ indices: [UInt32]) -> [Float] {
        func corner(_ index: UInt32) -> simd_float3 {
            let start = Int(index) * 3
            return simd_float3(positions[start], positions[start + 1], positions[start + 2])
        }
        var sums = [simd_float3](repeating: .zero, count: positions.count / 3)
        for triangle in stride(from: 0, to: indices.count - 2, by: 3) {
            let (a, b, c) = (indices[triangle], indices[triangle + 1], indices[triangle + 2])
            let origin = corner(a)
            let normal = simd_cross(corner(b) - origin, corner(c) - origin)
            for index in [a, b, c] { sums[Int(index)] += normal }
        }
        return sums.flatMap { sum -> [Float] in
            let length = simd_length(sum)
            let normal = length > 0 ? sum / length : simd_float3(0, 1, 0)
            return [normal.x, normal.y, normal.z]
        }
    }

    // MARK: Materials

    private func material(at index: Int) throws -> SCNMaterial {
        if let built = materials[index] { return built }
        let source = try document.materials.at(index)
        let surface = source.pbrMetallicRoughness
        let material = SCNMaterial()
        material.lightingModel = source.extensions?.unlit == nil ? .physicallyBased : .constant
        material.isDoubleSided = source.doubleSided ?? false

        let isOpaque = (source.alphaMode ?? "OPAQUE") == "OPAQUE"
        let color = surface?.baseColorFactor ?? [1, 1, 1, 1]
        if try !apply(surface?.baseColorTexture, to: material.diffuse, dropsAlpha: isOpaque) {
            material.diffuse.contents = Self.color(color, alpha: isOpaque ? 1 : color.last ?? 1)
        } else if color.prefix(3).contains(where: { $0 != 1 }) {
            material.multiply.contents = Self.color(color, alpha: 1)
        }
        if source.alphaMode == "MASK" {
            material.shaderModifiers = [.fragment: "if (_output.color.a < \(source.alphaCutoff ?? 0.5)) { discard_fragment(); }"]
        }

        // One texture holds both: roughness in green, metalness in blue.
        let metalness = surface?.metallicFactor ?? 1
        let roughness = surface?.roughnessFactor ?? 1
        if try apply(surface?.metallicRoughnessTexture, to: material.metalness, component: .blue) {
            material.metalness.intensity = metalness
            _ = try apply(surface?.metallicRoughnessTexture, to: material.roughness, component: .green)
            material.roughness.intensity = roughness
        } else {
            material.metalness.contents = metalness
            material.roughness.contents = roughness
        }
        if try apply(source.normalTexture, to: material.normal) {
            material.normal.intensity = source.normalTexture?.scale ?? 1
        }
        if try apply(source.occlusionTexture, to: material.ambientOcclusion, component: .red) {
            material.ambientOcclusion.intensity = source.occlusionTexture?.strength ?? 1
        }
        let glow = source.emissiveFactor ?? [0, 0, 0]
        if let brightest = glow.max(), brightest > 0 {
            if try apply(source.emissiveTexture, to: material.emission, dropsAlpha: true) {
                material.emission.intensity = brightest
            } else {
                material.emission.contents = Self.color(glow, alpha: 1)
            }
            material.emission.intensity *= source.extensions?.emissiveStrength?.emissiveStrength ?? 1
        }
        materials[index] = material
        return material
    }

    /// Returns `false` when there is no texture to apply.
    private func apply(
        _ reference: GLTFDocument.TextureReference?,
        to property: SCNMaterialProperty,
        component: SCNColorMask = .all,
        dropsAlpha: Bool = false
    ) throws -> Bool {
        guard let reference else { return false }
        let texture = try document.textures.at(reference.index)
        guard let imageIndex = texture.extensions?.webP?.source ?? texture.source,
              let image = try image(at: imageIndex, dropsAlpha: dropsAlpha) else { return false }
        property.contents = image
        property.textureComponents = component
        // Only two sets of coordinates are loaded, and SceneKit throws while drawing when a channel is far out of range.
        property.mappingChannel = reference.texCoord == 1 ? 1 : 0
        property.mipFilter = .linear
        property.maxAnisotropy = 8
        let sampler = try texture.sampler.map { try document.samplers.at($0) }
        property.wrapS = Self.wrapMode(sampler?.wrapS)
        property.wrapT = Self.wrapMode(sampler?.wrapT)
        return true
    }

    private static func wrapMode(_ code: Int?) -> SCNWrapMode {
        switch code {
        case 33071: return .clamp
        case 33648: return .mirror
        default: return .repeat
        }
    }

    private static func color(_ linear: [Double], alpha: Double) -> NSColor {
        guard linear.count >= 3, let space = CGColorSpace(name: CGColorSpace.linearSRGB),
              let color = CGColor(colorSpace: space, components: [linear[0], linear[1], linear[2], alpha].map { CGFloat($0) }) else {
            return .white
        }
        return NSColor(cgColor: color) ?? .white
    }

    private func image(at index: Int, dropsAlpha: Bool) throws -> CGImage? {
        let key = "\(index)|\(dropsAlpha)"
        if let decoded = images[key] { return decoded }
        guard let view = try document.images.at(index).bufferView else { return nil }
        guard let source = CGImageSourceCreateWithData(Data(try file.bytes(ofView: view).data) as CFData, nil) else { return nil }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let longestSide = [kCGImagePropertyPixelWidth, kCGImagePropertyPixelHeight].compactMap { properties?[$0] as? Int }.max() ?? 0
        let decoded = longestSide > Self.maximumTexturePixels
            ? CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: Self.maximumTexturePixels,
            ] as CFDictionary)
            : CGImageSourceCreateImageAtIndex(source, 0, nil)
        let image = dropsAlpha ? decoded.map(Self.ignoringAlpha) : decoded
        images[key] = image
        return image
    }

    /// The same pixels read as opaque. SceneKit would otherwise make an opaque material see-through wherever its
    /// texture has unused areas.
    private static func ignoringAlpha(_ image: CGImage) -> CGImage {
        let opaque: CGImageAlphaInfo
        switch image.alphaInfo {
        case .last, .premultipliedLast: opaque = .noneSkipLast
        case .first, .premultipliedFirst: opaque = .noneSkipFirst
        default: return image
        }
        guard let space = image.colorSpace, let provider = image.dataProvider else { return image }
        let layout = image.bitmapInfo.subtracting(.alphaInfoMask).union(CGBitmapInfo(rawValue: opaque.rawValue))
        return CGImage(
            width: image.width, height: image.height, bitsPerComponent: image.bitsPerComponent, bitsPerPixel: image.bitsPerPixel,
            bytesPerRow: image.bytesPerRow, space: space, bitmapInfo: layout, provider: provider, decode: nil,
            shouldInterpolate: true, intent: .defaultIntent
        ) ?? image
    }
}
