import SceneKit
import XCTest
@testable import Jin

final class GLBSceneLoaderTests: XCTestCase {
    private func scene(
        _ fixture: GLBFixture,
        _ primitive: [String: Any],
        node: [String: Any] = ["mesh": 0],
        extra: [String: Any] = [:]
    ) throws -> SCNScene {
        let document: [String: Any] = ["scene": 0, "scenes": [["nodes": [0]]], "nodes": [node], "meshes": [["primitives": [primitive]]]]
        return try GLBSceneLoader.scene(from: fixture.file(document.merging(extra) { $1 }))
    }

    private func geometry(in scene: SCNScene) throws -> SCNGeometry {
        try XCTUnwrap(scene.rootNode.childNodes(passingTest: { node, _ in node.geometry != nil }).first?.geometry)
    }

    private func values(_ semantic: SCNGeometrySource.Semantic, in geometry: SCNGeometry) throws -> [[Float]] {
        let source = try XCTUnwrap(geometry.sources(for: semantic).first, semantic.rawValue)
        return source.data.withUnsafeBytes { bytes in
            (0..<source.vectorCount).map { vector in
                (0..<source.componentsPerVector).map { component in
                    bytes.loadUnaligned(fromByteOffset: vector * source.dataStride + component * 4, as: Float.self)
                }
            }
        }
    }

    func testAMeshWithoutNormalsOrMaterialGetsBoth() throws {
        let (fixture, primitive) = GLBFixture.square()
        let geometry = try geometry(in: scene(fixture, primitive))
        XCTAssertEqual(try values(.vertex, in: geometry), [[-1, -1, 0], [1, -1, 0], [1, 1, 0], [-1, 1, 0]])
        XCTAssertEqual(try values(.normal, in: geometry), Array(repeating: [0, 0, 1], count: 4))
        XCTAssertEqual(geometry.elements.first?.primitiveCount, 2)
        // glTF's own default is a rough metal, which looks almost black.
        XCTAssertEqual(geometry.firstMaterial?.metalness.contents as? Double, 0)
    }

    func testCompactAttributesAreReadAsTheFractionsTheyStandFor() throws {
        var (fixture, primitive) = GLBFixture.square()
        // Padded to eight bytes per vertex, as quantized files are.
        let position = fixture.add(
            [Int16]([-32767, 0, 0, 0, 32767, 0, 0, 0, 0, 32767, 0, 0]), as: 5122, "VEC3", count: 3, normalized: true, stride: 8
        )
        let color = fixture.add([UInt8]([255, 0, 0, 255, 0, 255, 0, 0, 0, 0, 255, 9]), as: 5121, "VEC4", count: 3, normalized: true)
        primitive = ["attributes": ["POSITION": position, "COLOR_0": color]]
        let geometry = try geometry(in: scene(fixture, primitive, extra: ["extensionsRequired": ["KHR_mesh_quantization"]]))
        XCTAssertEqual(try values(.vertex, in: geometry), [[-1, 0, 0], [1, 0, 0], [0, 1, 0]])
        XCTAssertEqual(try values(.color, in: geometry), [[1, 0, 0], [0, 1, 0], [0, 0, 1]])
    }

    func testTexturesLandOnTheRightPartOfTheMaterial() throws {
        var (fixture, primitive) = GLBFixture.square()
        let uv = fixture.add([0, 1, 1, 1, 1, 0, 0, 0], "VEC2", width: 2)
        let image = fixture.addView(GLBFixture.png())
        primitive["attributes"] = ["POSITION": 0, "TEXCOORD_0": uv]
        primitive["material"] = 0
        let material: [String: Any] = [
            "doubleSided": true,
            "pbrMetallicRoughness": [
                "baseColorTexture": ["index": 0, "texCoord": 1], "metallicRoughnessTexture": ["index": 0],
                "metallicFactor": 0.5, "roughnessFactor": 0.25,
            ] as [String: Any],
            "normalTexture": ["index": 0, "scale": 2, "texCoord": 1 << 31],
        ]
        let result = try XCTUnwrap(geometry(in: scene(fixture, primitive, extra: [
            "materials": [material],
            // Trellis writes its textures as WebP this way.
            "textures": [["sampler": 0, "extensions": ["EXT_texture_webp": ["source": 0]]] as [String: Any]],
            "images": [["bufferView": image, "mimeType": "image/png"] as [String: Any]],
            "samplers": [["wrapS": 33071, "wrapT": 33648]],
            "extensionsRequired": ["EXT_texture_webp"],
        ])).firstMaterial)

        XCTAssertTrue(result.isDoubleSided)
        XCTAssertEqual(result.diffuse.wrapS, .clamp)
        XCTAssertEqual(result.diffuse.wrapT, .mirror)
        // An opaque material stays opaque where its texture has unused, transparent areas.
        let base = result.diffuse.contents as! CGImage
        XCTAssertTrue([.noneSkipLast, .noneSkipFirst].contains(base.alphaInfo))
        XCTAssertEqual(result.metalness.textureComponents, .blue)
        XCTAssertEqual(result.metalness.intensity, 0.5)
        XCTAssertEqual(result.roughness.textureComponents, .green)
        XCTAssertEqual(result.roughness.intensity, 0.25)
        XCTAssertNotNil(result.normal.contents)
        XCTAssertEqual(result.normal.intensity, 2)
        XCTAssertEqual(result.diffuse.mappingChannel, 1)
        XCTAssertEqual(result.normal.mappingChannel, 0, "SceneKit would throw while drawing")
    }

    func testNodesPlaceTheirMeshes() throws {
        let (fixture, primitive) = GLBFixture.square()
        let half = Float(0.5).squareRoot()
        let turned = try scene(fixture, primitive, node: [
            "mesh": 0, "translation": [10, 0, 0], "rotation": [0, half, 0, half], "scale": [2, 2, 2],
        ])
        // Scaled, turned a quarter to face +X, then moved.
        let box = turned.rootNode.boundingBox
        XCTAssertEqual(box.min.x, 10, accuracy: 1e-4)
        XCTAssertEqual(box.max.y, 2, accuracy: 1e-4)
        XCTAssertEqual(box.max.z, 2, accuracy: 1e-4)

        let moved = try scene(fixture, primitive, node: ["mesh": 0, "matrix": [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 5, 0, 1]])
        XCTAssertEqual(moved.rootNode.boundingBox.max.y, 6, accuracy: 1e-4)
    }

    func testNoNumberInAFileCanStopTheApp() {
        var (fixture, primitive) = GLBFixture.square()
        let normal = fixture.add([Float](repeating: 0.5, count: 12), "VEC3", width: 3)
        let uv = fixture.add([0, 1, 1, 1, 1, 0, 0, 0], "VEC2", width: 2)
        let color = fixture.add([UInt8](repeating: 128, count: 16), as: 5121, "VEC4", count: 4, normalized: true, stride: 4)
        let image = fixture.addView(GLBFixture.png())
        primitive["attributes"] = ["POSITION": 0, "NORMAL": normal, "TEXCOORD_0": uv, "TEXCOORD_1": uv, "COLOR_0": color]
        primitive["material"] = 0
        let material: [String: Any] = [
            "alphaMode": "MASK", "alphaCutoff": 0.4, "emissiveFactor": [1, 0.5, 0],
            "pbrMetallicRoughness": [
                "baseColorFactor": [1, 0.5, 0, 1], "baseColorTexture": ["index": 0, "texCoord": 1],
                "metallicRoughnessTexture": ["index": 0], "metallicFactor": 0.5, "roughnessFactor": 0.25,
            ] as [String: Any],
            "normalTexture": ["index": 0, "scale": 2], "occlusionTexture": ["index": 0, "strength": 1], "emissiveTexture": ["index": 0],
            "extensions": ["KHR_materials_emissive_strength": ["emissiveStrength": 2]],
        ]
        let document: [String: Any] = [
            "scene": 0, "scenes": [["nodes": [0]]], "meshes": [["primitives": [primitive]]],
            "nodes": [
                ["children": [1], "translation": [0, 1, 0], "rotation": [0, 0, 0, 1], "scale": [1, 2, 1]] as [String: Any],
                ["mesh": 0, "matrix": [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 5, 0, 1]],
            ],
            "accessors": fixture.accessors, "bufferViews": fixture.views, "materials": [material],
            "textures": [["sampler": 0, "source": 0]], "images": [["bufferView": image]], "samplers": [["wrapS": 33071, "wrapT": 33648]],
        ]
        XCTAssertNoThrow(try GLBSceneLoader.scene(from: fixture.file(document)))

        let files = ExtremeNumbers.variants(of: document).map(fixture.file)
        let opened = files.filter { (try? GLBSceneLoader.scene(from: $0)) != nil }.count
        XCTAssertGreaterThan(files.count, 500)
        XCTAssertGreaterThan(opened, 0, "Some of these numbers do no harm")
        XCTAssertLessThan(opened, files.count)
    }

    /// These come from the web, so a broken one has to fail cleanly instead of reading out of bounds.
    func testBrokenFilesThrow() throws {
        let (fixture, primitive) = GLBFixture.square()
        func failure(_ file: Data) -> GLBSceneLoader.Failure? {
            do {
                _ = try GLBSceneLoader.scene(from: file)
                return nil
            } catch let failure as GLBSceneLoader.Failure {
                return failure
            } catch {
                return .malformed
            }
        }
        func document(_ changes: [String: Any]) -> Data {
            fixture.file(["nodes": [["mesh": 0]], "meshes": [["primitives": [primitive]]]].merging(changes) { $1 })
        }
        func accessor(_ index: Int, _ changes: [String: Any]) -> Data {
            var accessors = fixture.accessors
            accessors[index].merge(changes) { $1 }
            return document(["accessors": accessors])
        }

        let good = document([:])
        XCTAssertNil(failure(good), "A file without a scene list shows its root nodes")
        XCTAssertEqual(failure(Data("solid cube".utf8)), .notGLB)
        XCTAssertEqual(failure(Data()), .notGLB)
        XCTAssertEqual(failure(good.prefix(40)), .malformed)
        XCTAssertEqual(failure(accessor(0, ["count": 5])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["count": Int.max])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["count": 0])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["count": -1])), .malformed)
        XCTAssertEqual(failure(accessor(1, ["count": -1])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["count": Int.min])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["byteOffset": -4])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["byteOffset": Int.max])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["componentType": 1])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["bufferView": 9])), .malformed)
        XCTAssertEqual(failure(accessor(0, ["sparse": [:] as [String: Any]])), .unsupported("sparse accessors"))
        XCTAssertEqual(failure(document(["bufferViews": [["buffer": 0, "byteLength": 1 << 40]]])), .malformed)
        XCTAssertEqual(failure(document(["nodes": [["children": [1]], ["children": [0], "mesh": 0]], "scenes": [["nodes": [0]]]])), .malformed)
        XCTAssertEqual(failure(document(["extensionsRequired": ["KHR_draco_mesh_compression"]])), .unsupported("KHR_draco_mesh_compression"))
        XCTAssertEqual(failure(document(["meshes": [["primitives": [["attributes": ["POSITION": 0], "mode": 0]]]]])), .empty, "Points only")

        // An index past the last vertex.
        var outOfRange = GLBFixture()
        let position = outOfRange.add([0, 0, 0, 1, 0, 0, 0, 1, 0], "VEC3", width: 3)
        let indices = outOfRange.add([UInt16]([0, 1, 3]), as: 5123, "SCALAR", count: 3)
        XCTAssertEqual(failure(outOfRange.file([
            "nodes": [["mesh": 0]],
            "meshes": [["primitives": [["attributes": ["POSITION": position], "indices": indices] as [String: Any]]]],
        ])), .malformed)
    }
}
