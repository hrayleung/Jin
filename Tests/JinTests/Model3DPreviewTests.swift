import SceneKit
import XCTest
@testable import Jin

@MainActor
final class Model3DPreviewTests: XCTestCase {
    private final class Chat: NSView {
        var wheelEvents = 0
        override func scrollWheel(with event: NSEvent) { wheelEvents += 1 }
    }

    private func preview(_ data: Data, as fileExtension: String = "glb") throws -> Model3DPreviewScene {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).\(fileExtension)")
        try data.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        return try Model3DSceneLoader.preview(for: file)
    }

    private func square(at position: [Double], scale: Double = 1) throws -> Data {
        let (fixture, primitive) = GLBFixture.square()
        return try fixture.file([
            "nodes": [["mesh": 0, "translation": position, "scale": [scale, scale, scale]]], "meshes": [["primitives": [primitive]]],
        ])
    }

    func testTheWholeModelStaysInViewHoweverItIsTurned() throws {
        let preview = try preview(square(at: [100, 0, 0]))
        let view = SCNView(frame: NSRect(x: 0, y: 0, width: 300 * Model3DSceneLoader.aspectRatio, height: 300))
        view.scene = preview.scene
        view.pointOfView = preview.camera
        let start = preview.camera.simdPosition
        for turn in 0..<12 {
            preview.camera.simdPosition = simd_quatf(angle: Float(turn) * .pi / 6, axis: [0, 1, 0]).act(start)
            preview.camera.simdLook(at: .zero)
            // The square's corners, in the unit sphere around the origin it was moved and scaled into.
            let half = Float(0.5).squareRoot()
            let points = [(-half, -half), (half, -half), (half, half), (-half, half)].map { view.projectPoint(SCNVector3($0.0, $0.1, 0)) }
            XCTAssertTrue(points.allSatisfy { view.bounds.contains(CGPoint(x: $0.x, y: $0.y)) }, "\(turn): \(points)")
            if turn == 0 {
                let height = points.map(\.y).max()! - points.map(\.y).min()!
                XCTAssertGreaterThan(height, view.bounds.height * 0.6, "Lost in an empty stage")
            }
        }
        XCTAssertEqual(preview.triangleCount, 2)
        XCTAssertNotNil(preview.scene.lightingEnvironment.contents, "Physically based materials are black without surroundings")
    }

    /// One tool exports in millimeters and the next in meters.
    func testModelsOfEverySizeLookTheSame() throws {
        let distances = try [0.001, 1, 5_000].map { simd_length(try preview(square(at: [3, 2, 1], scale: $0)).camera.simdPosition) }
        XCTAssertEqual(distances[0], distances[1], accuracy: 1e-2)
        XCTAssertEqual(distances[2], distances[1], accuracy: 1e-2)
    }

    /// STL files may leave their normals at zero. Unlit, such a model is one flat shape.
    func testAFileWithoutNormalsIsShaded() throws {
        func words(_ values: [Float]) -> Data { values.withUnsafeBytes { Data($0) } }
        var stl = Data(count: 80) + withUnsafeBytes(of: UInt32(1).littleEndian) { Data($0) }
        stl += words([0, 0, 0] + [0, 0, 0] + [1, 0, 0] + [0, 1, 0]) + Data(count: 2)

        var normals: [simd_float3] = []
        try preview(stl, as: "stl").scene.rootNode.enumerateHierarchy { node, _ in
            guard node.geometry?.firstMaterial?.lightingModel == .physicallyBased,
                  let source = node.geometry?.sources(for: .normal).first else { return }
            source.data.withUnsafeBytes { bytes in
                for index in 0..<source.vectorCount {
                    let offset = source.dataOffset + index * source.dataStride
                    let parts = (0..<3).map { part -> Float in
                        source.bytesPerComponent == 8
                            ? Float(bytes.loadUnaligned(fromByteOffset: offset + part * 8, as: Double.self))
                            : bytes.loadUnaligned(fromByteOffset: offset + part * 4, as: Float.self)
                    }
                    normals.append(simd_float3(parts[0], parts[1], parts[2]))
                }
            }
        }
        XCTAssertEqual(normals.count, 3)
        XCTAssertTrue(normals.allSatisfy { simd_distance($0, [0, 0, 1]) < 1e-3 }, "\(normals)")
    }

    func testCoordinatesThatAreNotNumbersAreIgnored() {
        var outline = Model3DOutline(halfHeight: 0.5)
        outline.insert(simd_float3(.nan, 0, 0))
        outline.insert(simd_float3(0, .infinity, 0))
        outline.insert(simd_float3(0.5, 9, 0))
        let distance = outline.distance(toFitFrom: [0, 0, 1], fieldOfView: 28, aspectRatio: 1.5)
        XCTAssertTrue(distance.isFinite && distance > 1, "\(distance)")
        let empty = Model3DOutline(halfHeight: 0).distance(toFitFrom: [0, 0, 1], fieldOfView: 28, aspectRatio: 1.5)
        XCTAssertTrue(empty.isFinite && empty > 1, "\(empty)")
    }

    func testOnlyReadableLocalFilesArePreviewed() {
        func canPreview(_ path: String) -> Bool { Model3DSceneLoader.canPreview(URL(fileURLWithPath: path)) }
        XCTAssertTrue(canPreview("/a/robot.glb"))
        XCTAssertTrue(canPreview("/a/robot.USDZ"))
        XCTAssertFalse(canPreview("/a/robot.fbx"))
        XCTAssertFalse(canPreview("/a/notes.txt"))
        XCTAssertFalse(Model3DSceneLoader.canPreview(URL(string: "https://files.test/robot.glb")))
        XCTAssertFalse(Model3DSceneLoader.canPreview(nil))
    }

    /// A model in the chat may only take the drag. The wheel, the keyboard and the window belong to the chat.
    func testTurningAModelDoesNotDisturbTheChat() throws {
        let chat = Chat(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        let view = Model3DOrbitView(frame: chat.bounds)
        view.allowsCameraControl = true
        view.backgroundColor = .clear
        chat.addSubview(view)

        let wheel = try XCTUnwrap(
            CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: -20, wheel2: 0, wheel3: 0)
                .flatMap(NSEvent.init(cgEvent:))
        )
        view.scrollWheel(with: wheel)
        XCTAssertEqual(chat.wheelEvents, 1)
        XCTAssertFalse(view.acceptsFirstResponder)
        XCTAssertFalse(view.mouseDownCanMoveWindow)
    }
}
