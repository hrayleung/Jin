import XCTest
@testable import Jin

/// Songs and 3D models on their way through a chat: from the stream into the saved message, back onto the screen, and
/// into the next request.
final class GeneratedMediaInChatTests: XCTestCase {
    private let song = URL(fileURLWithPath: "/tmp/song.mp3")
    private let robot = URL(fileURLWithPath: "/tmp/robot.glb")
    private var reply: [ContentPart] {
        [
            .text("Vocals"),
            .audio(AudioContent(mimeType: "audio/mpeg", url: song, title: "Lead")),
            .file(FileContent(mimeType: "model/gltf-binary", filename: "robot.glb", url: robot)),
        ]
    }

    private func context(_ provider: ProviderType, _ modelID: String, history: [Message] = []) -> ChatStreamingOrchestrator.SessionContext {
        ChatStreamingOrchestrator.SessionContext(
            conversationID: UUID(), diagnosticRunID: "test", providerID: provider.rawValue, providerConfig: nil, providerType: provider,
            modelID: modelID, modelNameSnapshot: modelID, resolvedModelSettings: nil, messageSnapshots: [], prebuiltHistory: history,
            systemPrompt: nil, controlsToUse: GenerationControls(), shouldTruncateMessages: false, maxHistoryMessages: nil,
            modelContextWindow: 128_000, reservedOutputTokens: 4_096, mcpServerConfigs: [], chatNamingTarget: nil,
            shouldOfferBuiltinSearch: false, triggeredByUserSend: true,
            networkLogContext: NetworkDebugLogContext(conversationID: UUID().uuidString)
        )
    }

    private func summary(_ parts: [ContentPart]) -> [String] {
        parts.map { part in
            switch part {
            case .text(let text): return text
            case .audio(let audio): return "audio \(audio.mimeType) \(audio.url?.lastPathComponent ?? "-")"
            case .file(let file): return "file \(file.mimeType) \(file.filename)"
            case .image: return "image"
            default: return "other"
            }
        }
    }

    func testStreamedMediaIsSavedAndShownAgain() throws {
        var state = ChatStreamingOrchestrator.StreamEventHandlingState(providerType: .ompPass)
        for part in reply {
            ChatStreamingOrchestrator.applyStreamContentPart(
                part, accumulator: &state.accumulator, uiFlushBuffer: &state.uiFlushBuffer, diagnostics: &state.diagnostics,
                context: context(.ompPass, "fal/x")
            )
        }
        let snapshot = state.accumulator.snapshot()
        XCTAssertTrue(snapshot.hasRenderableAssistantContent)
        let expected = ["Vocals", "audio audio/mpeg song.mp3", "file model/gltf-binary robot.glb"]
        XCTAssertEqual(summary(snapshot.assistantParts), expected)

        let entity = try MessageEntity.fromDomain(Message(role: .assistant, content: snapshot.assistantParts))
        XCTAssertEqual(summary(try entity.toDomain().content), expected)
        let rendered = try XCTUnwrap(ChatRenderedContentDecoder.renderedContentParts(from: entity.contentData, messageID: entity.id))
        guard rendered.count == 3, case .audio(let audio) = rendered[1], case .file(let file) = rendered[2] else {
            return XCTFail("\(rendered)")
        }
        XCTAssertEqual(audio.url, song)
        XCTAssertEqual(audio.title, "Lead")
        XCTAssertEqual(file.url, robot)
    }

    /// Songs saved before they had titles.
    func testASongWithoutATitleStillLoads() throws {
        let saved = Data(#"[{"type": "audio", "audio": {"mimeType": "audio/mpeg", "url": "file:///tmp/song.mp3"}}]"#.utf8)
        guard case .audio(let stored)? = try JSONDecoder().decode([ContentPart].self, from: saved).first,
              case .audio(let shown)? = ChatRenderedContentDecoder.renderedContentParts(from: saved, messageID: UUID())?.first else {
            return XCTFail("Not a song")
        }
        XCTAssertEqual(stored.url, song)
        XCTAssertNil(stored.title)
        XCTAssertNil(shown.title)
    }

    func testChatModelsAreToldAboutMediaInWords() {
        let recording = ContentPart.audio(AudioContent(mimeType: "audio/wav", url: nil))
        let history = [
            Message(role: .user, content: [.text("Here"), recording, reply[2]]),
            Message(role: .assistant, content: reply),
        ].map(withData)
        let described = ChatStreamingOrchestrator.prepareHistory(from: context(.anthropic, "claude-sonnet-5-6", history: history))
        XCTAssertEqual(summary(described[0].content), ["Here", "audio audio/wav -", "Attachment: robot.glb (model/gltf-binary)"])
        XCTAssertEqual(summary(described[1].content), ["Vocals", "[Generated audio]", "Attachment: robot.glb (model/gltf-binary)"])
        XCTAssertEqual(described[1].id, history[1].id)

        // A media model can rig the robot or remix the song, so it gets the files.
        let kept = ChatStreamingOrchestrator.prepareHistory(from: context(.ompPass, "fal/meshy/rigging", history: history))
        XCTAssertEqual(kept.map { summary($0.content) }, history.map { summary($0.content) })
        // An omp pass chat model doesn't.
        let chat = ChatStreamingOrchestrator.prepareHistory(from: context(.ompPass, "xai/grok-4.7", history: history))
        XCTAssertEqual(summary(chat[1].content)[1], "[Generated audio]")
    }

    /// Inline, so the test needs no files on disk.
    private func withData(_ message: Message) -> Message {
        message.replacingParts { part in
            switch part {
            case .audio(let audio): return .audio(AudioContent(mimeType: audio.mimeType, data: Data([1]), url: audio.url))
            case .file(let file): return .file(FileContent(mimeType: file.mimeType, filename: file.filename, data: Data([1]), url: file.url))
            default: return nil
            }
        }
    }

    /// Every format used to be a file of its own below the thing it is.
    func testOtherFormatsJoinTheCardOfTheSameThing() {
        func block(_ part: RenderedContentPart) -> RenderedMessageBlock { .content(anchorID: "a", part: part) }
        func file(_ name: String, _ mimeType: String = "application/octet-stream") -> RenderedMessageBlock {
            block(.file(RenderedFileContent(
                mimeType: mimeType, filename: name, url: URL(fileURLWithPath: "/tmp/\(name)"), extractedText: nil,
                hasDeferredExtractedText: false, deferredSource: nil
            )))
        }
        func song(_ name: String) -> RenderedMessageBlock {
            block(.audio(AudioContent(mimeType: "audio/mpeg", url: URL(fileURLWithPath: "/tmp/\(name)"))))
        }
        func shown(_ blocks: [RenderedMessageBlock]) -> [String] {
            MessageReplyBlock.grouping(blocks).map { block in
                switch block {
                case .audio(let audio, let formats): return ([audio.url!.lastPathComponent] + formats.map(\.filename)).joined(separator: "+")
                case .model3D(let files): return files.map(\.filename).joined(separator: "+")
                case .plain(.content(_, .text(let text))): return text
                case .plain(.content(_, .file(let file))): return "(\(file.filename))"
                case .plain: return "other"
                }
            }
        }
        // Two songs, each in more than one format.
        XCTAssertEqual(
            shown([song("1.mp3"), file("1.flac", "audio/flac"), file("1.wav", "audio/wav"), song("2.mp3"), file("2.flac", "audio/flac")]),
            ["1.mp3+1.flac+1.wav", "2.mp3+2.flac"]
        )
        XCTAssertEqual(shown([file("1.wav", "audio/wav"), song("1.mp3")]), ["(1.wav)", "1.mp3"])
        // macOS can't show FBX, so the first file it can show leads.
        XCTAssertEqual(
            shown([block(.text("Done")), file("a.fbx"), file("a.glb"), file("notes.txt"), file("a.usdz")]), ["Done", "a.glb+a.fbx+a.usdz", "(notes.txt)"]
        )
        XCTAssertEqual(shown([file("a.fbx")]), ["a.fbx"])
    }

    func testModelsThatOtherModelsReadCanBeAttached() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let storage = try AttachmentStorageManager()

        func attach(_ name: String) async throws -> Result<DraftAttachment, AttachmentImportError> {
            let source = folder.appendingPathComponent(name)
            try Data("x".utf8).write(to: source)
            return await AttachmentImportPipeline.importSingle(from: source, storage: storage)
        }
        for (name, mimeType) in [("a.glb", "model/gltf-binary"), ("a.OBJ", "model/obj"), ("a.stl", "model/stl"), ("a.ply", "model/ply")] {
            let attached = try await attach(name).get()
            defer { try? FileManager.default.removeItem(at: attached.fileURL) }
            XCTAssertEqual(attached.mimeType, mimeType)
            XCTAssertEqual(attached.filename, name)
            XCTAssertEqual(attached.fileURL.pathExtension, String(name.suffix(3)).lowercased())
            XCTAssertTrue(AttachmentImportPipeline.isPotentialAttachmentFile(folder.appendingPathComponent(name)))
        }
        guard case .failure = try await attach("a.fbx") else { return XCTFail("No model reads FBX") }
    }
}
