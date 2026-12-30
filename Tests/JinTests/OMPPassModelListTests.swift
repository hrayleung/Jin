import XCTest
@testable import Jin

/// Which omp pass models reach the model list, by hand and in the background.
final class OMPPassModelListTests: XCTestCase {
    private static let roster = #"""
        {"data": [{"id": "xai/grok-4.7", "name": "Grok 4.7", "contextWindow": 500000, "capabilities": ["streaming", "tools", "vision", "reasoning"]}]}
        """#
    private static let media: [String: String] = [
        "image": #"""
            {"id": "fal/flux/schnell", "name": "FLUX.1 [schnell]", "kind": "image", "category": "text-to-image"},
            {"id": "fal/clarity-upscaler", "name": "Clarity Upscaler", "kind": "image", "category": "image-to-image"}
            """#,
        "video": #"""
            {"id": "fal/vidu/q3/image-to-video", "name": "Vidu", "kind": "video", "category": "image-to-video"},
            {"id": "fal/vidu/q3/image-to-video/turbo", "name": "Vidu", "kind": "video", "category": "image-to-video"},
            {"id": "fal/sync-lipsync/v2", "name": "Sync Lipsync", "kind": "video", "category": "video-to-video"}
            """#,
        "audio": #"{"id": "fal/demucs", "name": "Demucs", "kind": "audio", "category": "audio-to-audio"}"#,
        "tts": #"{"id": "fal/elevenlabs/tts/turbo-v2.5", "name": "Turbo v2.5", "kind": "tts", "category": "text-to-speech"}"#,
        "3d": #"{"id": "fal/meshy/v6/text-to-3d", "name": "Meshy 6", "kind": "3d", "category": "text-to-3d"}"#,
        "stt": #"{"id": "fal/whisper", "name": "Whisper", "kind": "stt", "category": "speech-to-text"}"#,
    ]

    private func cloud(
        roster: FakeStencilCloud.Answer = .json(OMPPassModelListTests.roster),
        media: FakeStencilCloud.Answer? = nil
    ) -> FakeStencilCloud {
        FakeStencilCloud { request in
            guard request.url.path == "/v1/media/models" else { return roster }
            return media ?? .json(#"{"data": [\#(Self.media[request.query("kind") ?? ""] ?? "")], "next_cursor": null}"#)
        }
    }

    private func adapter(_ cloud: FakeStencilCloud, models: [ModelInfo] = []) -> OMPPassAdapter {
        OMPPassAdapter(
            providerConfig: ProviderConfig(id: "omp", name: "omp pass", type: .ompPass, baseURL: cloud.origin, models: models),
            apiKey: "sk-omp-test",
            networkManager: cloud.networkManager
        )
    }

    private func model(_ id: String, isEnabled: Bool = true) -> ModelInfo {
        ModelInfo(id: id, name: "Mine", capabilities: .imageGeneration, contextWindow: 1, reasoningConfig: nil, isEnabled: isEnabled)
    }

    // MARK: - Fetching by hand

    func testFetchingListsEverythingThatRunsInAChat() async throws {
        let models = try await adapter(cloud()).fetchAvailableModels()
        XCTAssertEqual(models.prefix(3).map(\.id), ["xai/grok-4.7", "xai/grok-imagine-image-2.0", "xai/grok-imagine-image"])
        let media = Dictionary(uniqueKeysWithValues: models.dropFirst(3).map { ($0.id, $0) })
        XCTAssertEqual(media.mapValues(\.capabilities), [
            "fal/flux/schnell": [.imageGeneration],
            "fal/clarity-upscaler": [.imageGeneration, .vision],
            "fal/vidu/q3/image-to-video": [.videoGeneration, .vision],
            "fal/vidu/q3/image-to-video/turbo": [.videoGeneration, .vision],
            "fal/sync-lipsync/v2": [.videoGeneration, .videoInput],
            "fal/demucs": [.audioGeneration, .audio],
            "fal/elevenlabs/tts/turbo-v2.5": [.audioGeneration],
            "fal/meshy/v6/text-to-3d": [.model3DGeneration],
        ], "Transcription models are for the Speech to Text plugin")
        XCTAssertEqual(media["fal/vidu/q3/image-to-video"]?.name, "Vidu (q3 image-to-video)")
        XCTAssertEqual(media["fal/vidu/q3/image-to-video/turbo"]?.name, "Vidu (q3 image-to-video turbo)")
        XCTAssertEqual(media["fal/clarity-upscaler"]?.name, "Clarity Upscaler")
    }

    func testModelsThatShareANameAndAnEndingStayApart() {
        let rows = ["fal/flux/schnell", "fal/flux-1/schnell", "fal/flux-lora"].map {
            OMPPassMediaModel(id: $0, name: "FLUX", kind: .image, category: "text-to-image")
        }
        XCTAssertEqual(OMPPassAdapter.mediaModelInfos(rows).map(\.name), ["FLUX (flux schnell)", "FLUX (flux-1 schnell)", "FLUX"])
    }

    func testChatModelsStillComeWhenMediaIsOff() async throws {
        let models = try await adapter(cloud(media: .json(#"{"error": {"type": "product_unavailable"}}"#, status: 503))).fetchAvailableModels()
        XCTAssertEqual(models.map(\.id), ["xai/grok-4.7", "xai/grok-imagine-image-2.0", "xai/grok-imagine-image"])

        do {
            _ = try await adapter(cloud(roster: .json("{}", status: 401))).fetchAvailableModels()
            XCTFail("A wrong key must not look like an empty list")
        } catch {}
        let empty = try await adapter(cloud(roster: .json(#"{"data": []}"#))).fetchAvailableModels()
        XCTAssertEqual(empty.map(\.id), [])
    }

    func testMediaModelsWaitToBeChosen() async throws {
        let models = try await adapter(cloud()).fetchAvailableModels()
        let selected = FetchedModelsSelectionSupport.initialSelectedIDs(
            fetchedModels: models, existingModelIDs: ["xai/grok-imagine-image"], providerType: .ompPass
        )
        XCTAssertEqual(selected, ["xai/grok-4.7", "xai/grok-imagine-image-2.0"])

        let details = Dictionary(uniqueKeysWithValues: models.map { ($0.id, FetchedModelsSelectionSupport.rowDetail(for: $0)) })
        XCTAssertEqual(details["fal/demucs"], "Audio · fal/demucs")
        XCTAssertEqual(details["fal/meshy/v6/text-to-3d"], "3D · fal/meshy/v6/text-to-3d")
        XCTAssertEqual(details["xai/grok-4.7"], "xai/grok-4.7")
    }

    // MARK: - The daily refresh

    /// It replaces the saved list and switches on whatever is new.
    func testTheDailyRefreshNeitherAddsNorDropsMediaModels() async throws {
        let mine = [model("fal/flux/schnell", isEnabled: false), model("fal/no-longer-listed"), model("xai/grok-4.7", isEnabled: false)]
        let cloud = cloud()
        let latest = try await adapter(cloud, models: mine).fetchModelsForRefresh()
        XCTAssertEqual(cloud.requests.map(\.url.path), ["/v1/models"])

        let merged = AppPostLaunchMaintenance.mergeRefreshedModels(latestModels: latest, existingModels: mine)
        XCTAssertEqual(merged.map(\.id), [
            "xai/grok-4.7", "xai/grok-imagine-image-2.0", "xai/grok-imagine-image", "fal/flux/schnell", "fal/no-longer-listed",
        ])
        XCTAssertEqual(merged.map(\.isEnabled), [false, true, true, false, true])
    }

    func testAnEmptyRosterLeavesTheListAlone() async throws {
        let mine = [model("fal/flux/schnell"), model("xai/grok-4.7")]
        let latest = try await adapter(cloud(roster: .json(#"{"data": []}"#)), models: mine).fetchModelsForRefresh()
        XCTAssertEqual(latest.map(\.id), mine.map(\.id))
    }
}
