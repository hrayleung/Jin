import SwiftUI
import XCTest
@testable import Jin

/// What can be done with a song or 3D model in the chat.
@MainActor
final class MediaFileActionsTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func model(_ name: String) -> RenderedFileContent {
        RenderedFileContent(
            mimeType: "model/x", filename: name, url: URL(fileURLWithPath: "/tmp/\(name)"), extractedText: nil, hasDeferredExtractedText: false,
            deferredSource: nil
        )
    }

    func testMenusMatchWhereTheFileIs() {
        let menu = MediaFileMenu()
        XCTAssertNil(menu.makeMenu())
        menu.file = MediaFile(url: URL(fileURLWithPath: "/tmp/1.txt"), title: "Notes")
        XCTAssertEqual(menu.makeMenu()?.items.map(\.title), ["Open", "Save As…", "Reveal in Finder", "", "Copy Path"])
        menu.file = MediaFile(url: URL(string: "https://files.test/clip.mp4")!, title: "Video")
        XCTAssertEqual(menu.makeMenu()?.items.map(\.title), ["Open", "Save As…", "Reveal in Finder", "", "Copy URL"])
        // Opening what no app reads would only bring up an error.
        menu.file = MediaFile(url: URL(fileURLWithPath: "/tmp/1.no-app-reads-this"), title: "Model")
        XCTAssertEqual(menu.makeMenu()?.items.first?.title, "Save As…")
    }

    func testSavedFilesGetTheNameTheChatShows() {
        func name(_ path: String, _ title: String) -> String { MediaFile(url: URL(fileURLWithPath: path), title: title).name }
        XCTAssertEqual(name("/a/6F1C.mp3", "Lead Vocal"), "Lead Vocal.mp3")
        XCTAssertEqual(name("/a/6F1C.m4a", "Rough mix.M4A"), "Rough mix.M4A")
        XCTAssertEqual(name("/a/6F1C.glb", "model.glb"), "model.glb")
        XCTAssertEqual(name("/a/6F1C.wav", "Verse 1/2: quiet"), "Verse 1-2- quiet.wav")
        XCTAssertEqual(name("/a/6F1C", "Audio"), "Audio")
    }

    func testSavingCopiesAndReplaces() async throws {
        let source = folder.appendingPathComponent("6F1C.glb"), destination = folder.appendingPathComponent("robot.glb")
        try Data("new".utf8).write(to: source)
        try await MediaFileActions.copy(source, to: destination)
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "new")
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path), "The chat keeps its own")

        try Data("newer".utf8).write(to: source)
        try await MediaFileActions.copy(source, to: destination)
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "newer")

        // A copy that fails leaves alone what was there.
        do {
            try await MediaFileActions.copy(folder.appendingPathComponent("gone.glb"), to: destination)
            XCTFail("Copied nothing")
        } catch {}
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "newer")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(), ["6F1C.glb", "robot.glb"])
    }

    func testFormatsSayWhatTheyAreFor() {
        let robot = ["robot.glb", "robot.fbx", "robot.stl"].map(model)
        XCTAssertEqual(
            robot.map { Model3DCardView.saveTitle(for: $0, among: robot) }, ["GLB (Blender, web)", "FBX (Unity, Unreal)", "STL (3D printing)"]
        )
        XCTAssertEqual(Model3DCardView.separateModels(in: robot), [], "One model, so there is nothing to switch between")

        // A rigged character comes in several poses.
        let poses = ["standing.glb", "standing.fbx", "walking.glb"].map(model)
        XCTAssertEqual(poses.map { Model3DCardView.saveTitle(for: $0, among: poses) }, ["standing.glb", "FBX (Unity, Unreal)", "walking.glb"])
        XCTAssertEqual(Model3DCardView.separateModels(in: poses), [0, 2])
    }

    /// The three dots are 14 by 5 points. When only they reacted, most clicks missed.
    func testTheDotsAreEasyToHit() {
        let menu = NSHostingView(rootView: MediaCardMenu { Button("Open") {} })
        XCTAssertGreaterThanOrEqual(menu.fittingSize.width, JinControlMetrics.iconButtonHitSize)
        XCTAssertGreaterThanOrEqual(menu.fittingSize.height, JinControlMetrics.iconButtonHitSize)
    }
}
