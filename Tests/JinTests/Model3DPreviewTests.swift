import SceneKit
import XCTest
@testable import Jin

@MainActor
final class Model3DPreviewTests: XCTestCase {
    private final class Chat: NSView {
        var wheelEvents = 0
        override func scrollWheel(with event: NSEvent) { wheelEvents += 1 }
    }

    func testTheCameraSeesTheWholeModel() throws {
        let (fixture, primitive) = GLBFixture.square()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).glb")
        try fixture.file(["nodes": [["mesh": 0, "translation": [100, 0, 0]]], "meshes": [["primitives": [primitive]]]]).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        let preview = try Model3DSceneLoader.preview(for: file)
        XCTAssertEqual(preview.center.x, 100, accuracy: 1e-3)
        let view = SCNView(frame: NSRect(x: 0, y: 0, width: 480, height: 320))
        view.scene = preview.scene
        view.pointOfView = preview.camera
        for corner in [SCNVector3(99, -1, 0), SCNVector3(101, -1, 0), SCNVector3(101, 1, 0), SCNVector3(99, 1, 0)] {
            let point = view.projectPoint(corner)
            XCTAssertTrue(view.bounds.contains(CGPoint(x: point.x, y: point.y)), "\(point)")
        }
        XCTAssertNotNil(preview.scene.lightingEnvironment.contents, "Physically based materials are black without surroundings")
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

    func testMediaMenusMatchWhereTheFileIs() {
        let menu = MediaFileMenu()
        XCTAssertNil(menu.makeMenu())
        menu.url = URL(fileURLWithPath: "/tmp/song.mp3")
        XCTAssertEqual(menu.makeMenu()?.items.map(\.title), ["Open", "Reveal in Finder", "", "Copy Path"])
        menu.url = URL(string: "https://files.test/clip.mp4")
        XCTAssertEqual(menu.makeMenu()?.items.last?.title, "Copy URL")
    }
}
