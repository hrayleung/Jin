import XCTest
@testable import Jin

final class KimiForCodingProviderIntegrationTests: XCTestCase {
    func testKimiForCodingProviderTypeDefaultsAndIconMapping() {
        XCTAssertEqual(ProviderType.kimiForCoding.displayName, "Kimi for Coding")
        XCTAssertEqual(
            ProviderType.kimiForCoding.defaultBaseURL,
            "https://api.kimi.com/coding"
        )
        XCTAssertEqual(LobeProviderIconCatalog.defaultIconID(for: .kimiForCoding), "Kimi")
    }

    func testProviderManagerCreatesAnthropicAdapterForKimiForCoding() async throws {
        let config = ProviderConfig(
            id: "kimi-for-coding",
            name: "Kimi for Coding",
            type: .kimiForCoding,
            apiKey: "test-token",
            baseURL: ProviderType.kimiForCoding.defaultBaseURL,
            models: []
        )

        let manager = ProviderManager()
        let adapter = try await manager.createAdapter(for: config)

        XCTAssertTrue(adapter is AnthropicAdapter)
    }

    func testDefaultProviderSeedsIncludeKimiForCodingWithSeededModels() {
        let providers = DefaultProviderSeeds.allProviders()
        guard let provider = providers.first(where: { $0.type == .kimiForCoding }) else {
            return XCTFail("Expected Kimi for Coding in default provider seeds.")
        }

        XCTAssertEqual(provider.id, "kimi-for-coding")
        XCTAssertEqual(provider.baseURL, ProviderType.kimiForCoding.defaultBaseURL)
        XCTAssertEqual(
            provider.models.map(\.id),
            ["k3.1-pro", "k3.1-pro-highspeed", "k3.2-flash", "k3", "k3-256k", "kimi-for-coding", "kimi-for-coding-highspeed"]
        )
    }

    func testKimiForCodingCatalogMetadata() {
        // Exactly the seven documented model IDs are seeded; the 1M context is an
        // entitlement of `k3` / `k3.1-pro`, not a separate `[1m]` model ID.
        XCTAssertNil(ModelCatalog.entry(for: "k3[1m]", provider: .kimiForCoding))
        XCTAssertNil(ModelCatalog.entry(for: "k3.1-pro[1m]", provider: .kimiForCoding))

        let k31Pro = ModelCatalog.modelInfo(for: "k3.1-pro", provider: .kimiForCoding)
        XCTAssertEqual(k31Pro.name, "Kimi K3.1 Pro")
        XCTAssertEqual(k31Pro.contextWindow, 1_048_576)
        XCTAssertEqual(k31Pro.maxOutputTokens, 262_144)
        XCTAssertTrue(k31Pro.capabilities.contains(.vision))
        XCTAssertTrue(k31Pro.capabilities.contains(.reasoning))

        let k31ProHighspeed = ModelCatalog.modelInfo(for: "k3.1-pro-highspeed", provider: .kimiForCoding)
        XCTAssertEqual(k31ProHighspeed.name, "Kimi K3.1 Pro HighSpeed")
        XCTAssertEqual(k31ProHighspeed.contextWindow, 1_048_576)
        XCTAssertEqual(k31ProHighspeed.maxOutputTokens, 262_144)
        XCTAssertTrue(k31ProHighspeed.capabilities.contains(.vision))
        XCTAssertTrue(k31ProHighspeed.capabilities.contains(.reasoning))

        // `k3-256k` is the fixed-256K twin with the same surface.
        let k3 = ModelCatalog.modelInfo(for: "k3", provider: .kimiForCoding)
        XCTAssertEqual(k3.contextWindow, 262_144)
        XCTAssertTrue(k3.capabilities.contains(.reasoning))

        let k3_256k = ModelCatalog.modelInfo(for: "k3-256k", provider: .kimiForCoding)
        XCTAssertEqual(k3_256k.contextWindow, 262_144)
        XCTAssertTrue(k3_256k.capabilities.contains(.reasoning))

        // `kimi-for-coding` upgraded in place to K2.8 Preview (1M context). Max
        // output is unpublished — the 262,144 K2.7 bound is carried over.
        let kimiForCoding = ModelCatalog.modelInfo(for: "kimi-for-coding", provider: .kimiForCoding)
        XCTAssertEqual(kimiForCoding.name, "Kimi K2.8 Preview")
        XCTAssertEqual(kimiForCoding.contextWindow, 1_048_576)
        XCTAssertEqual(kimiForCoding.maxOutputTokens, 262_144)
        XCTAssertTrue(kimiForCoding.capabilities.contains(.vision))
        XCTAssertTrue(kimiForCoding.capabilities.contains(.reasoning))

        // Kimi's effort table: low/high/max everywhere except K2.7 Code HighSpeed.
        for (id, defaultEffort) in [
            ("k3.2-flash", ReasoningEffort.high), ("k3.1-pro", .high), ("k3.1-pro-highspeed", .high),
            ("k3", .high), ("k3-256k", .high), ("kimi-for-coding", .max)
        ] {
            let config = ModelCatalog.modelInfo(for: id, provider: .kimiForCoding).reasoningConfig
            XCTAssertEqual(config?.type, .effort, id)
            XCTAssertEqual(config?.defaultEffort, defaultEffort, id)
            XCTAssertEqual(config?.supportedEfforts, [.low, .high, .max], id)
        }

        let highspeed = ModelCatalog.modelInfo(for: "kimi-for-coding-highspeed", provider: .kimiForCoding)
        XCTAssertEqual(highspeed.contextWindow, 262_144)
        XCTAssertEqual(highspeed.maxOutputTokens, 262_144)
        XCTAssertTrue(highspeed.capabilities.contains(.reasoning))
        XCTAssertEqual(highspeed.reasoningConfig?.type, .toggle)
    }

    func testKimiForCodingReasoningDisableLockAndMaxOutput() {
        for id in ModelCatalog.seededModels(for: .kimiForCoding).map(\.id) {
            let model = ModelCatalog.modelInfo(for: id, provider: .kimiForCoding)
            XCTAssertFalse(ModelSettingsResolver.resolve(model: model, providerType: .kimiForCoding).reasoningCanDisable, id)
            XCTAssertEqual(AnthropicModelLimits.resolvedMaxTokens(requested: nil, for: id), 262_144, id)
        }
    }

    func testNewChatsPreferK32FlashOverTheRetiringK3() {
        func preferred(_ ids: [String]) -> String? {
            ChatModelSelectionSupport.preferredModelID(
                in: ids.map { ModelCatalog.modelInfo(for: $0, provider: .kimiForCoding) },
                providerID: "kimi-for-coding",
                providers: [ProviderConfigEntity(
                    id: "kimi-for-coding", name: "Kimi for Coding",
                    typeRaw: ProviderType.kimiForCoding.rawValue, modelsData: Data()
                )],
                geminiPreferredModelOrder: []
            )
        }
        XCTAssertEqual(preferred(["k3.1-pro", "k3", "k3.2-flash", "kimi-for-coding"]), "k3.2-flash")
        XCTAssertEqual(preferred(["k3.1-pro", "k3", "kimi-for-coding"]), "k3")
        XCTAssertEqual(preferred(["k3.1-pro", "kimi-for-coding"]), "kimi-for-coding")
        XCTAssertEqual(ContentView.absoluteFallbackModelIDs["kimi-for-coding"], "k3.2-flash")
    }

    func testKimiForCodingBaseURLNormalizationAppendsV1() async {
        let bare = AnthropicAdapter(
            providerConfig: ProviderConfig(
                id: "kimi-for-coding",
                name: "Kimi for Coding",
                type: .kimiForCoding,
                apiKey: "test-token",
                baseURL: "https://api.kimi.com/coding"
            ),
            apiKey: "test-token"
        )
        let bareBaseURL = await bare.baseURL
        XCTAssertEqual(bareBaseURL, "https://api.kimi.com/coding/v1")

        let trailingSlash = AnthropicAdapter(
            providerConfig: ProviderConfig(
                id: "kimi-for-coding",
                name: "Kimi for Coding",
                type: .kimiForCoding,
                apiKey: "test-token",
                baseURL: "https://api.kimi.com/coding/"
            ),
            apiKey: "test-token"
        )
        let trailingSlashBaseURL = await trailingSlash.baseURL
        XCTAssertEqual(trailingSlashBaseURL, "https://api.kimi.com/coding/v1")

        let alreadyVersioned = AnthropicAdapter(
            providerConfig: ProviderConfig(
                id: "kimi-for-coding",
                name: "Kimi for Coding",
                type: .kimiForCoding,
                apiKey: "test-token",
                baseURL: "https://api.kimi.com/coding/v1"
            ),
            apiKey: "test-token"
        )
        let alreadyVersionedBaseURL = await alreadyVersioned.baseURL
        XCTAssertEqual(alreadyVersionedBaseURL, "https://api.kimi.com/coding/v1")
    }
}
