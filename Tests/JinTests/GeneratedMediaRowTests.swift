import AppKit
import AVFoundation
import SwiftUI
import XCTest
@testable import Jin

/// Songs and 3D models in the rows of the chat, in windows that are never shown.
@MainActor
final class GeneratedMediaRowTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func song() throws -> URL {
        let url = folder.appendingPathComponent("song.wav")
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8_000, channels: 1))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8_000))
        buffer.frameLength = 8_000
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return url
    }

    private func model() throws -> URL {
        let url = folder.appendingPathComponent("model.glb")
        let (fixture, primitive) = GLBFixture.square()
        try fixture.file(["nodes": [["mesh": 0]], "meshes": [["primitives": [primitive]]]]).write(to: url)
        return url
    }

    private func audio(_ url: URL, _ title: String? = nil) -> RenderedContentPart { .audio(AudioContent(mimeType: "audio/wav", url: url, title: title)) }

    private func file(_ url: URL) -> RenderedFileContent {
        RenderedFileContent(
            mimeType: "model/gltf-binary", filename: url.lastPathComponent, url: url, extractedText: nil, hasDeferredExtractedText: false,
            deferredSource: nil
        )
    }

    private func host(_ view: some View) -> (window: NSWindow, host: NSHostingView<AnyView>) {
        let host = NSHostingView(rootView: AnyView(view))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 500), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return (window, host)
    }

    private func has<T: NSView>(_ type: T.Type, in view: NSView) -> Bool {
        view is T || view.subviews.contains { has(type, in: $0) }
    }

    private func wait(_ what: String, until condition: () -> Bool) async throws {
        for _ in 0..<200 where !condition() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(condition(), what)
    }

    /// The timeline puts new content into rows it already has. A broken song used to leave its message to the next one.
    func testAReusedRowForgetsWhatItShowedBefore() async throws {
        // Seen before, so they are shown without being read again. That is when the old state stayed.
        let (song, model) = (try song(), try model())
        _ = await AudioWaveformCache.read(song)
        _ = await Model3DPreviewCache.read(model)

        let (window, host) = host(AudioClipView(audio: AudioContent(mimeType: "audio/wav", url: folder.appendingPathComponent("gone.wav"))))
        try await wait("says that the file is missing") { !has(WaveformScrubberView.self, in: host) }
        host.rootView = AnyView(AudioClipView(audio: AudioContent(mimeType: "audio/wav", url: song)))
        try await wait("shows the next song") { has(WaveformScrubberView.self, in: host) }

        let broken = folder.appendingPathComponent("broken.glb")
        try Data("not a model".utf8).write(to: broken)
        host.rootView = AnyView(Model3DCardView(files: [file(broken)]))
        try await wait("leaves out the stage") { !has(Model3DOrbitView.self, in: host) && !has(NSProgressIndicator.self, in: host) }
        host.rootView = AnyView(Model3DCardView(files: [file(model)]))
        try await wait("shows the next model") { has(Model3DOrbitView.self, in: host) }
        XCTAssertFalse(window.isVisible)
    }

    /// A row that hasn't been on screen has to guess its height, and the chat jumps by whatever the guess is off.
    func testRowsAreAboutAsTallAsExpected() throws {
        let (song, model) = (try song(), try model())
        func check(_ name: String, _ role: String, _ parts: [RenderedContentPart], width: CGFloat = 800) {
            let shared = TimelineRowFixtures.shared(columnWidth: width)
            let item = MessageRenderItem(
                id: UUID(), role: role, timestamp: Date(), renderedBlocks: parts.map { .content(anchorID: "a", part: $0) }, toolCalls: [],
                searchActivities: [], codeExecutionActivities: [], assistantModelLabel: "Model", assistantProviderIconID: nil, responseMetrics: nil,
                copyText: "", preferredRenderMode: .fullWeb, isMemoryIntensiveAssistantContent: false, collapsedPreview: nil,
                canEditUserMessage: false, canDeleteResponse: false, perMessageMCPServerNames: []
            )
            let row = NSHostingView(rootView: ChatTimelineMessageContent(item: item, index: 0, shared: shared).frame(width: width))
            let guess = ChatTimelineHeightEstimator.estimate(
                text: "", columnWidth: width, isUser: item.isUser, mediaHeight: GeneratedMediaMetrics.height(of: item, columnWidth: width)
            )
            XCTAssertEqual(guess, row.fittingSize.height, accuracy: 36, name)
        }
        check("song", "assistant", [audio(song)])
        check("stems", "assistant", ["Vocals", "Drums", "Bass", "Other"].map { audio(song, $0) })
        check("model", "assistant", [.file(file(model)), .file(file(folder.appendingPathComponent("model.fbx")))])
        check("model in a narrow window", "assistant", [.file(file(model))], width: 380)
        check("attached model", "user", [.file(file(model))])
        check("attached model in a narrow window", "user", [.file(file(model))], width: 380)
        check("attached song", "user", [audio(song, "song.wav")])
    }
}
