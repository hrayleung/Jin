import XCTest
@testable import Jin

final class OMPPassProviderIntegrationTests: XCTestCase {

    func testProviderTypeDefaultsAndBundledIcons() {
        XCTAssertEqual(ProviderType.ompPass.displayName, "omp pass")
        XCTAssertEqual(ProviderType.ompPass.defaultBaseURL, "https://cloud.stencil.so/v1")
        XCTAssertEqual(LobeProviderIconCatalog.defaultIconID(for: .ompPass), "OMP")
        XCTAssertFalse(ProviderType.ompPass.supportsNativePromptCaching)
        XCTAssertFalse(ProviderType.ompPass.supportsNativePDFUpload)

        let icon = LobeProviderIconCatalog.icon(forID: "OMP")
        XCTAssertNotNil(icon)
        XCTAssertNotNil(JinResourceBundle.url(forResource: "light_omp", withExtension: "png"))
        XCTAssertNotNil(JinResourceBundle.url(forResource: "dark_omp", withExtension: "png"))
        XCTAssertNotNil(icon?.localPNGImage(useDarkMode: false))
        XCTAssertNotNil(icon?.localPNGImage(useDarkMode: true))
    }

    func testDefaultProviderSeedAndFormMetadata() async throws {
        let seeds = DefaultProviderSeeds.allProviders().filter { $0.type == .ompPass }
        XCTAssertEqual(seeds.count, 1)
        let seed = try XCTUnwrap(seeds.first)
        XCTAssertEqual(seed.id, "omp-pass")
        XCTAssertEqual(seed.name, "omp pass")
        XCTAssertEqual(seed.baseURL, "https://cloud.stencil.so/v1")
        XCTAssertEqual(seed.iconID, "OMP")
        XCTAssertEqual(seed.models.count, 23)

        XCTAssertEqual(ProviderFormSupport.credentialKind(for: .ompPass), .apiKey)
        let details = try XCTUnwrap(ProviderFormSupport.providerDetailsText(for: .ompPass))
        XCTAssertTrue(details.contains("https://cloud.stencil.so/v1"))
        XCTAssertTrue(details.contains("sk-omp-"))

        var configured = seed
        configured.apiKey = "sk-omp-test"
        let adapter = try await ProviderManager().createAdapter(for: configured)
        XCTAssertTrue(adapter is OMPPassAdapter)
    }

    func testSeededModelsAndProtocolShapes() {
        let seeded = ModelCatalog.seededModels(for: .ompPass)
        XCTAssertEqual(seeded.map(\.id), [
            "deepseek/deepseek-v4.1-flash",
            "anthropic/claude-opus-5-6",
            "anthropic/claude-opus-5-5",
            "openai/gpt-6.3-astra",
            "google/gemini-4-neon",
            "anthropic/claude-fable-5-2",
            "anthropic/claude-sonnet-5-6",
            "anthropic/claude-sonnet-5-5",
            "anthropic/claude-haiku-5-5",
            "google/gemini-4-carbon",
            "google/gemini-4-hydrogen",
            "google/gemini-4-helium",
            "openai/gpt-6.2-astra",
            "openai/gpt-6-astra",
            "openai/gpt-6.2-sol",
            "openai/gpt-6.1-terra",
            "openai/gpt-6-luna",
            "zai/glm-5.4",
            "xai/grok-4.7",
            "xai/grok-4.3",
            "meta/muse-glimmer-1.5",
            "xai/grok-imagine-image-2.0",
            "xai/grok-imagine-image",
        ])

        for model in seeded where model.capabilities.contains(.imageGeneration) {
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: model.id, provider: .ompPass), model.id)
            XCTAssertEqual(ModelSettingsResolver.resolve(model: model, providerType: .ompPass).modelType, .image, model.id)
            XCTAssertNil(model.reasoningConfig, model.id)
        }

        for model in seeded where !model.capabilities.contains(.imageGeneration) {
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: model.id, provider: .ompPass), model.id)
            XCTAssertTrue(model.capabilities.contains(.streaming), model.id)
            XCTAssertTrue(model.capabilities.contains(.toolCalling), model.id)
            XCTAssertEqual(model.capabilities.contains(.vision), model.id != "zai/glm-5.4", model.id)
            XCTAssertTrue(model.capabilities.contains(.reasoning), model.id)
            XCTAssertEqual(model.capabilities.contains(.audio), model.id == "openai/gpt-6.3-astra", model.id)
        }

        // Request shapes follow Stencil Cloud's per-vendor native wires.
        for anthropicID in [
            "anthropic/claude-opus-5-6",
            "anthropic/claude-sonnet-5-6",
            "anthropic/claude-opus-5-5",
            "anthropic/claude-fable-5-2",
            "anthropic/claude-sonnet-5-5",
            "anthropic/claude-haiku-5-5",
        ] {
            XCTAssertEqual(
                ModelCapabilityRegistry.requestShape(for: .ompPass, modelID: anthropicID),
                .anthropic,
                anthropicID
            )
            let info = ModelCatalog.modelInfo(for: anthropicID, provider: .ompPass)
            XCTAssertEqual(info.contextWindow, 1_000_000, anthropicID)
            XCTAssertEqual(info.maxOutputTokens, 128_000, anthropicID)
        }

        for openAIID in [
            "openai/gpt-6.3-astra",
            "openai/gpt-6.2-astra",
            "openai/gpt-6-astra",
            "openai/gpt-6.2-sol",
            "openai/gpt-6.1-terra",
            "openai/gpt-6-luna",
        ] {
            XCTAssertEqual(
                ModelCapabilityRegistry.requestShape(for: .ompPass, modelID: openAIID),
                .openAIResponses,
                openAIID
            )
            let info = ModelCatalog.modelInfo(for: openAIID, provider: .ompPass)
            XCTAssertEqual(info.contextWindow, 1_050_000, openAIID)
            XCTAssertEqual(info.maxOutputTokens, 128_000, openAIID)
        }

        for googleID in [
            "google/gemini-4-neon",
            "google/gemini-4-carbon",
            "google/gemini-4-hydrogen",
            "google/gemini-4-helium",
        ] {
            XCTAssertEqual(
                ModelCapabilityRegistry.requestShape(for: .ompPass, modelID: googleID),
                .openAICompatible,
                googleID
            )
            let info = ModelCatalog.modelInfo(for: googleID, provider: .ompPass)
            XCTAssertEqual(info.contextWindow, 1_048_576, googleID)
            XCTAssertEqual(info.maxOutputTokens, 131_072, googleID)
        }

        let deepseek = ModelCatalog.modelInfo(for: "deepseek/deepseek-v4.1-flash", provider: .ompPass)
        XCTAssertEqual(
            ModelCapabilityRegistry.requestShape(for: .ompPass, modelID: "deepseek/deepseek-v4.1-flash"),
            .openAICompatible
        )
        XCTAssertEqual(deepseek.contextWindow, 1_048_576)
        XCTAssertEqual(deepseek.maxOutputTokens, 384_000)

        let limits: [(id: String, contextWindow: Int, maxOutputTokens: Int?)] = [
            ("zai/glm-5.4", 1_048_576, 131_072),
            ("xai/grok-4.7", 500_000, nil),
            ("xai/grok-4.3", 1_000_000, nil),
        ]
        for expected in limits {
            XCTAssertEqual(
                ModelCapabilityRegistry.requestShape(for: .ompPass, modelID: expected.id), .openAICompatible, expected.id
            )
            let info = ModelCatalog.modelInfo(for: expected.id, provider: .ompPass)
            XCTAssertEqual(info.contextWindow, expected.contextWindow, expected.id)
            XCTAssertEqual(info.maxOutputTokens, expected.maxOutputTokens, expected.id)
        }
    }

    func testReasoningEffortBandsAndAlwaysOnClassification() {
        let expectedEfforts: [String: [ReasoningEffort]] = [
            "deepseek/deepseek-v4.1-flash": [.low, .high, .max],
            "google/gemini-4-neon": [.low, .medium, .high, .xhigh],
            "google/gemini-4-hydrogen": [.low, .medium, .high, .xhigh],
            "google/gemini-4-carbon": [.low, .medium, .high],
            "google/gemini-4-helium": [.low, .medium, .high, .xhigh],
            "zai/glm-5.4": [.low, .high, .max],
            "xai/grok-4.7": [.low, .medium, .high, .xhigh],
            "xai/grok-4.3": [.low, .medium, .high],
            "meta/muse-glimmer-1.5": [.low, .medium, .high, .xhigh],
            "anthropic/claude-opus-5-6": [.low, .medium, .high, .xhigh, .max],
            "anthropic/claude-sonnet-5-6": [.low, .medium, .high, .xhigh, .max],
            "anthropic/claude-opus-5-5": [.low, .medium, .high, .xhigh, .max],
            "anthropic/claude-fable-5-2": [.low, .medium, .high, .xhigh, .max],
            "anthropic/claude-sonnet-5-5": [.low, .medium, .high, .xhigh, .max],
            "anthropic/claude-haiku-5-5": [.low, .medium, .high, .xhigh, .max],
            "openai/gpt-6.3-astra": [.low, .medium, .high, .xhigh, .max],
            "openai/gpt-6.2-astra": [.low, .medium, .high, .xhigh, .max],
            "openai/gpt-6-astra": [.low, .medium, .high, .xhigh, .max],
            "openai/gpt-6.2-sol": [.low, .medium, .high, .xhigh, .max],
            "openai/gpt-6.1-terra": [.none, .low, .medium, .high, .xhigh, .max],
            "openai/gpt-6-luna": [.none, .low, .medium, .high, .xhigh, .max],
        ]

        for (modelID, band) in expectedEfforts {
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .ompPass, modelID: modelID),
                band,
                modelID
            )
        }

        let toggleable: Set<String> = [
            "anthropic/claude-haiku-5-5",
            "openai/gpt-6.1-terra",
            "openai/gpt-6-luna",
        ]

        for model in ModelCatalog.seededModels(for: .ompPass) where model.capabilities.contains(.reasoning) {
            let resolved = ModelSettingsResolver.resolve(model: model, providerType: .ompPass)
            XCTAssertEqual(
                resolved.reasoningCanDisable,
                toggleable.contains(model.id),
                model.id
            )
        }
    }

    func testServiceTierAvailabilityTracksDiscoveredStencilCapabilities() {
        XCTAssertEqual(
            OpenAIServiceTier.available(for: "openai/gpt-6.2-sol", providerType: .ompPass, catalogMetadata: nil),
            []
        )

        let fastOnly = ModelCatalogMetadata(supportedServiceTiers: [.priority])
        XCTAssertEqual(
            OpenAIServiceTier.available(for: "anthropic/claude-opus-5-5", providerType: .ompPass, catalogMetadata: fastOnly),
            [.priority]
        )
        XCTAssertFalse(
            OpenAIServiceTier.supportsUltrafast(
                modelID: "anthropic/claude-opus-5-5",
                providerType: .ompPass,
                catalogMetadata: fastOnly
            )
        )

        let fastAndUltrafast = ModelCatalogMetadata(supportedServiceTiers: [.priority, .ultrafast])
        XCTAssertEqual(
            OpenAIServiceTier.available(for: "openai/gpt-6.2-sol", providerType: .ompPass, catalogMetadata: fastAndUltrafast),
            [.priority, .ultrafast]
        )
        XCTAssertTrue(
            OpenAIServiceTier.supportsUltrafast(
                modelID: "openai/gpt-6.2-sol",
                providerType: .ompPass,
                catalogMetadata: fastAndUltrafast
            )
        )
    }
}
