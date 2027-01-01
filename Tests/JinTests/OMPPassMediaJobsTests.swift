import XCTest
@testable import Jin

/// Whole runs of fal models from a chat, against a stand-in for Stencil Cloud.
final class OMPPassMediaJobsTests: XCTestCase {
    private typealias Answer = FakeStencilCloud.Answer

    private func adapter(_ cloud: FakeStencilCloud) -> OMPPassAdapter {
        OMPPassAdapter(
            providerConfig: ProviderConfig(id: "omp", name: "omp pass", type: .ompPass, baseURL: cloud.origin),
            apiKey: "sk-omp-test",
            networkManager: cloud.networkManager
        )
    }

    /// A Cloud that knows one model's real form and answers its job with `outputs`.
    private func cloud(
        _ modelID: String,
        category: String,
        outputs: @escaping @Sendable (String) -> String,
        files: @escaping @Sendable (FakeStencilCloud.Request) throws -> Answer = { _ in .file(Data("bytes".utf8), "application/octet-stream") }
    ) throws -> FakeStencilCloud {
        let form = String(decoding: try JSONEncoder().encode(OMPPassMediaFixtures.jsonSchema(modelID)), as: UTF8.self)
        return FakeStencilCloud { request in
            let host = request.url.host!
            if host.hasPrefix("files.") { return try request.method == "PUT" ? Answer() : files(request) }
            switch request.route {
            case "GET /v1/media/models/\(modelID)":
                return .json(#"{"id": "\#(modelID)", "name": "The Model", "category": "\#(category)", "input_schema": \#(form)}"#)
            case "POST /v1/media/uploads":
                let id = UUID().uuidString
                return .json(#"{"upload_url": "https://files.\#(host)/put/\#(id)", "headers": {}, "url": "https://files.\#(host)/in/\#(id)"}"#)
            case "POST /v1/media/jobs":
                return .json(#"{"id": "job_1", "model": "\#(modelID)", "status": "succeeded", "outputs": [\#(outputs("https://files.\(host)"))]}"#)
            default:
                return .json(#"{"error": {"type": "not_found", "message": "\#(request.route)"}}"#, status: 404)
            }
        }
    }

    private func reply(
        _ cloud: FakeStencilCloud,
        _ modelID: String,
        _ messages: [Message],
        options: OMPPassMediaControls? = nil
    ) async throws -> (parts: [ContentPart], events: [String]) {
        let stream = try await adapter(cloud).sendMessage(
            messages: messages, modelID: modelID, controls: GenerationControls(ompPassMedia: options), tools: [], streaming: true
        )
        var parts: [ContentPart] = [], events: [String] = []
        for try await event in stream {
            switch event {
            case .messageStart(let id): events.append("start \(id)")
            case .contentDelta(let part): events.append("part"); parts.append(part)
            case .messageEnd: events.append("end")
            default: events.append("other")
            }
        }
        addTeardownBlock {
            for part in parts {
                switch part {
                case .image(let image): image.url.map { try? FileManager.default.removeItem(at: $0) }
                case .audio(let audio): audio.url.map { try? FileManager.default.removeItem(at: $0) }
                case .file(let file): file.url.map { try? FileManager.default.removeItem(at: $0) }
                default: break
                }
            }
        }
        return (parts, events)
    }

    func testASongIsMadeFromOneMessage() async throws {
        let song = Data("ID3 song".utf8)
        let cloud = try cloud("fal/elevenlabs/music", category: "text-to-audio", outputs: { files in
            #"{"url": "\#(files)/out/song.mp3", "content_type": "audio/mpeg", "file_name": "song.mp3", "field": "audio"}"#
        }, files: { _ in .file(song, "audio/mpeg") })
        let result = try await reply(cloud, "fal/elevenlabs/music", [
            Message(role: .system, content: [.text("You are helpful.")]),
            Message(role: .user, content: [.text("A calm piano piece")]),
        ])
        XCTAssertEqual(result.events, ["start job_1", "part", "end"])
        guard case .audio(let audio)? = result.parts.first, let url = audio.url else { return XCTFail("\(result.parts)") }
        XCTAssertEqual(audio.mimeType, "audio/mpeg")
        XCTAssertEqual(try Data(contentsOf: url), song)
        XCTAssertTrue(url.path.contains("/Attachments/"))

        let job = try XCTUnwrap(cloud.requests("POST /v1/media/jobs").first?.json)
        XCTAssertEqual(job, [
            "model": .string("fal/elevenlabs/music"), "input": .object(["prompt": .string("A calm piano piece")]),
        ])
        XCTAssertNil(cloud.requests.first { $0.url.host!.hasPrefix("files.") && $0.headers["Authorization"] != nil })
    }

    /// The player shows a stem's name. A heading above each would drown out the players.
    func testStemsAreTitledInsteadOfCaptioned() async throws {
        let cloud = try cloud("fal/demucs", category: "audio-to-audio", outputs: { files in
            ["vocals", "drums"].map { #"{"url": "\#(files)/out/\#($0).mp3", "content_type": "audio/mpeg", "field": "\#($0)"}"# }.joined(separator: ", ")
        })
        let recording = ContentPart.audio(AudioContent(mimeType: "audio/mpeg", data: Data("ID3 mix".utf8)))
        let result = try await reply(cloud, "fal/demucs", [Message(role: .user, content: [recording])])
        let titles = result.parts.map { part -> String? in
            guard case .audio(let audio) = part else { return "not a recording" }
            return audio.title
        }
        XCTAssertEqual(titles, ["Vocals", "Drums"])
    }

    func testOptionsAreSentWithTheModelTheyBelongTo() async throws {
        let output: @Sendable (String) -> String = { #"{"url": "\#($0)/out/song.mp3", "field": "audio"}"# }
        for (owner, expected) in [("fal/elevenlabs/music", JSONValue.number(30_000)), ("fal/other", nil)] {
            let cloud = try cloud("fal/elevenlabs/music", category: "text-to-audio", outputs: output)
            _ = try await reply(
                cloud, "fal/elevenlabs/music", [Message(role: .user, content: [.text("A calm piano piece")])],
                options: OMPPassMediaControls(modelID: owner, values: ["music_length_ms": .number(30_000)])
            )
            let input = cloud.requests("POST /v1/media/jobs").first?.json?["input"]?.objectValue
            XCTAssertEqual(input?["music_length_ms"], expected, owner)
        }
    }

    func testPhotosAreUploadedInOrderForAnEdit() async throws {
        let cloud = try cloud("fal/nano-banana-pro/edit", category: "image-to-image", outputs: { files in
            #"{"url": "\#(files)/out/1.png", "content_type": "image/png", "field": "images[0]"}"#
        })
        let photos = (1...3).map { ContentPart.image(ImageContent(mimeType: "image/png", data: Data([0x89, 0x50, 0x4E, 0x47, UInt8($0)]))) }
        let result = try await reply(cloud, "fal/nano-banana-pro/edit", [Message(role: .user, content: photos + [.text("Merge them")])])
        guard case .image(let image)? = result.parts.first else { return XCTFail("\(result.parts)") }
        XCTAssertEqual(image.mimeType, "image/png")

        // Which upload held which photo, by the byte that tells them apart.
        let uploads = Dictionary(uniqueKeysWithValues: cloud.requests.filter { $0.method == "PUT" }.map { ($0.url.lastPathComponent, $0.body.last!) })
        let links = try XCTUnwrap(cloud.requests("POST /v1/media/jobs").first?.json?["input"]?.objectValue?["image_urls"]?.arrayValue)
        XCTAssertEqual(links.compactMap { $0.stringValue?.components(separatedBy: "/").last }.compactMap { uploads[$0] }, [1, 2, 3])
    }

    func testRiggingUsesTheRobotFromThePreviousReply() async throws {
        let robot = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).glb")
        try Data("glTF robot".utf8).write(to: robot)
        defer { try? FileManager.default.removeItem(at: robot) }
        let cloud = try cloud("fal/meshy/rigging", category: "3d-to-3d", outputs: { files in
            """
            {"url": "\(files)/out/a.fbx", "file_name": "rigged.fbx", "field": "rigged_character_fbx"},
            {"url": "\(files)/out/a.glb", "file_name": "rigged.glb", "field": "rigged_character_glb"}
            """
        })
        let result = try await reply(cloud, "fal/meshy/rigging", [
            Message(role: .user, content: [.text("A robot")]),
            Message(role: .assistant, content: [.file(FileContent(mimeType: "model/gltf-binary", filename: "robot.glb", url: robot))]),
            Message(role: .user, content: [.text("Rig it")]),
        ])
        let files = result.parts.compactMap { part -> String? in
            guard case .file(let file) = part else { return nil }
            return "\(file.filename) \(file.mimeType)"
        }
        XCTAssertEqual(files, ["rigged.glb model/gltf-binary", "rigged.fbx model/fbx"])
        XCTAssertEqual(cloud.requests.first { $0.method == "PUT" }?.body, Data("glTF robot".utf8))
        XCTAssertNotNil(cloud.requests("POST /v1/media/jobs").first?.json?["input"]?.objectValue?["model_url"]?.stringValue)
    }

    /// The job is paid for, so a file that won't download is shown from its link rather than lost.
    func testAFileThatCannotBeSavedIsShownFromItsLink() async throws {
        let cloud = try cloud("fal/flux/schnell", category: "text-to-image", outputs: { files in
            """
            {"url": "\(files)/out/good.png", "content_type": "image/png", "field": "images[0]"},
            {"url": "\(files)/out/gone.png", "content_type": "image/png", "field": "images[1]"}
            """
        }, files: { $0.url.path.contains("gone") ? .json("{}", status: 410) : .file(Data([1]), "image/png") })
        let result = try await reply(cloud, "fal/flux/schnell", [Message(role: .user, content: [.text("Two cats")])])
        guard result.parts.count == 3, case .image(let good) = result.parts[0], case .image(let gone) = result.parts[1],
              case .text(let note) = result.parts[2] else { return XCTFail("\(result.parts)") }
        XCTAssertEqual(good.url?.isFileURL, true)
        XCTAssertEqual(gone.url?.absoluteString, "\(cloud.fileHost)/out/gone.png")
        XCTAssertTrue(note.contains("expire"))
    }

    func testAMissingFileIsReportedBeforeAnythingIsBilled() async throws {
        let cloud = try cloud("fal/meshy/rigging", category: "3d-to-3d", outputs: { _ in "" })
        do {
            _ = try await reply(cloud, "fal/meshy/rigging", [Message(role: .user, content: [.text("Rig it")])])
            XCTFail("There is nothing to rig")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("The Model needs a 3D model"), error.localizedDescription)
        }
        XCTAssertEqual(cloud.requests.map(\.method), ["GET"])
    }

    func testAJobWithoutAnyResultIsAnError() async throws {
        let cloud = try cloud("fal/flux/schnell", category: "text-to-image", outputs: { _ in "" })
        do {
            _ = try await reply(cloud, "fal/flux/schnell", [Message(role: .user, content: [.text("A cat")])])
            XCTFail("An empty reply would look like nothing happened")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("job_1"), error.localizedDescription)
        }
    }

    // MARK: - What Jin knows about these models

    func testFeaturedModelsAreCatalogedButNotAddedUnasked() {
        let expected: [(id: String, name: String, type: ModelType)] = [
            ("fal/flux/schnell", "FLUX.1 [schnell]", .image), ("fal/fast-sdxl", "Stable Diffusion XL", .image),
            ("fal/nano-banana-pro", "Nano Banana Pro", .image), ("fal/kling-video/v3/pro/text-to-video", "Kling 3.0 Pro", .video),
            ("fal/veo3.1", "Veo 3.1", .video), ("fal/elevenlabs/tts/turbo-v2.5", "Turbo v2.5", .audio),
            ("fal/elevenlabs/music", "ElevenLabs Music", .audio), ("fal/meshy/v6/text-to-3d", "Meshy 6", .model3D),
        ]
        let seeded = Set(ModelCatalog.seededModels(for: .ompPass).map(\.id))
        for model in expected {
            let info = ModelCatalog.modelInfo(for: model.id, provider: .ompPass)
            let resolved = ModelSettingsResolver.resolve(model: info, providerType: .ompPass)
            XCTAssertEqual(info.name, model.name)
            XCTAssertEqual(resolved.modelType, model.type, model.id)
            XCTAssertFalse(seeded.contains(model.id), model.id)
            XCTAssertTrue(OMPPassModelSupport.runsAsMediaJob(model.id))
            // Songs and 3D models are media like images: no tools, no context meter, no chat naming.
            XCTAssertFalse(ChatMCPToolCapabilitySupport.supportsMCPTools(providerType: .ompPass, resolvedModelSettings: resolved))
            XCTAssertFalse(ModelContextUsageSupport.shouldShowIndicator(for: resolved.modelType))
            XCTAssertFalse(ChatNamingModelSupport.isSupported(model: info, providerType: .ompPass))
        }
    }

    private func preparation(
        _ provider: ProviderType, _ modelID: String, _ capabilities: ModelCapability
    ) throws -> ChatMessagePreparationSupport.MessagePreparationProfile {
        let model = ModelInfo(id: modelID, name: modelID, capabilities: capabilities, contextWindow: 32_768, reasoningConfig: nil)
        let config = ProviderConfig(id: "p", name: "p", type: provider, models: [model])
        return try ChatMessagePreparationSupport.messagePreparationProfile(
            for: ConversationEntity(
                title: "", providerID: "p", modelID: modelID, modelConfigData: JSONEncoder().encode(GenerationControls())
            ),
            providers: [ProviderConfigEntity.fromDomain(config)],
            controls: GenerationControls(),
            mistralOCRPluginEnabled: false, mineruOCRPluginEnabled: false, deepSeekOCRPluginEnabled: false,
            openRouterOCRPluginEnabled: false, firecrawlOCRPluginEnabled: false, defaultPDFProcessingFallbackMode: .macOSExtract
        )
    }

    /// A background remover works from a photo alone. The model's own form decides what is missing.
    func testOnlyOtherMediaModelsInsistOnAPrompt() throws {
        XCTAssertFalse(try preparation(.ompPass, "fal/bria/background/remove", [.imageGeneration]).requiresTextPrompt)
        XCTAssertFalse(try preparation(.ompPass, "fal/demucs", [.audioGeneration, .audio]).requiresTextPrompt)
        XCTAssertFalse(try preparation(.ompPass, "xai/grok-4.7", [.streaming, .vision]).requiresTextPrompt)
        XCTAssertTrue(try preparation(.xai, "grok-imagine-image", [.imageGeneration]).requiresTextPrompt)
    }

    /// Page images are only of use to a model that takes images. The others get the text of a PDF as their prompt.
    func testPDFsBecomePageImagesOnlyForModelsThatTakeThem() throws {
        XCTAssertEqual(try preparation(.ompPass, "fal/flux/schnell", [.imageGeneration]).pdfProcessingMode, .macOSExtract)
        XCTAssertEqual(try preparation(.ompPass, "fal/veo3.1", [.videoGeneration]).pdfProcessingMode, .macOSExtract)
        XCTAssertEqual(try preparation(.ompPass, "fal/nano-banana-pro/edit", [.imageGeneration, .vision]).pdfProcessingMode, .pagesAsImages)
        XCTAssertEqual(try preparation(.ompPass, "xai/grok-imagine-image", [.imageGeneration]).pdfProcessingMode, .pagesAsImages)
        XCTAssertEqual(try preparation(.xai, "grok-imagine-image", [.imageGeneration]).pdfProcessingMode, .pagesAsImages)
    }

    func testChoosingATypeByHandGivesTheModelOneKindOfOutput() {
        XCTAssertNil(ModelType.chat.generationCapability)
        for type in ModelType.allCases {
            guard let generated = type.generationCapability else { continue }
            XCTAssertTrue(generated.generatesMedia)
            XCTAssertEqual(ModelSettingsResolver.inferModelType(capabilities: [.vision, generated], modelID: "x"), type)
        }
        XCTAssertFalse(ModelCapability([.streaming, .audio, .videoInput]).generatesMedia, "Reading recordings isn't making them")
    }
}
