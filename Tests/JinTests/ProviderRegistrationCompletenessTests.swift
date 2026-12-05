import XCTest
@testable import Jin

/// Every `ProviderType` must be wired into the registries that are not exhaustive `switch`es
/// (the compiler already names those). Adding a provider = add the enum case, then make
/// `swift build` and this suite pass.
final class ProviderRegistrationCompletenessTests: XCTestCase {
    /// The user-configured catch-all; every other provider ships a first-launch seed.
    private let unseededProviders: Set<ProviderType> = [.openaiCompatible]

    /// Providers without a static `ModelCatalog.orderedRecords` table: their model lists are fetched at
    /// runtime, or (`openaiWebSocket`) mirror another provider's records.
    private let runtimeCatalogProviders: Set<ProviderType> = [.openaiCompatible, .openaiWebSocket, .githubCopilot, .cohere]

    func testEveryProviderShipsExactlyOneConsistentSeed() {
        let seeds = DefaultProviderSeeds.allProviders()

        for type in ProviderType.allCases where !unseededProviders.contains(type) {
            let matches = seeds.filter { $0.type == type }
            XCTAssertEqual(matches.count, 1, "\(type): add exactly one seed to DefaultProviderSeeds.allProviders()")
            guard let seed = matches.first else { continue }
            XCTAssertEqual(seed.name, type.displayName, "\(type): seed name should match ProviderType.displayName")
            if let defaultBaseURL = type.defaultBaseURL {
                XCTAssertEqual(seed.baseURL, defaultBaseURL, "\(type): seed baseURL should be ProviderType.defaultBaseURL")
            }
            XCTAssertEqual(
                seed.iconID,
                LobeProviderIconCatalog.defaultIconID(for: type),
                "\(type): seed iconID should be LobeProviderIconCatalog.defaultIconID(for:)"
            )
        }

        XCTAssertFalse(seeds.contains { unseededProviders.contains($0.type) })
        XCTAssertEqual(Set(seeds.map(\.id)).count, seeds.count, "Seed provider IDs must be unique")
    }

    func testEveryProviderDefaultIconIsABundledCatalogIcon() {
        let iconIDs = Set(LobeProviderIconCatalog.all.map(\.id))
        for type in ProviderType.allCases {
            let iconID = LobeProviderIconCatalog.defaultIconID(for: type)
            XCTAssertTrue(
                iconIDs.contains(iconID),
                "\(type): defaultIconID '\(iconID)' has no LobeProviderIconCatalog.all row (and bundled light/dark PNGs)"
            )
        }
    }

    func testProviderIconCatalogIDsAreUnique() {
        let ids = LobeProviderIconCatalog.all.map(\.id)
        let duplicates = Dictionary(grouping: ids, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
        XCTAssertEqual(duplicates, [], "Duplicate LobeProviderIconCatalog.all rows")
    }

    func testEveryProviderHasAStaticCatalogOrIsDeclaredRuntimeOnly() {
        for type in ProviderType.allCases {
            let hasStaticRecords = ModelCatalog.orderedRecords[type] != nil
            if runtimeCatalogProviders.contains(type) {
                XCTAssertFalse(hasStaticRecords, "\(type) is listed as runtime-only but has ModelCatalog records")
            } else {
                XCTAssertTrue(
                    hasStaticRecords,
                    "\(type): register its records in ModelCatalog.orderedRecords (or declare it runtime-only here)"
                )
            }
        }
    }

    func testAbsoluteFallbackModelsAreCatalogModelsOfTheirProvider() {
        let seedsByID = Dictionary(uniqueKeysWithValues: DefaultProviderSeeds.allProviders().map { ($0.id, $0) })
        for (providerID, modelID) in ContentView.absoluteFallbackModelIDs.sorted(by: { $0.key < $1.key }) {
            guard let seed = seedsByID[providerID] else {
                XCTFail("absoluteFallbackModelIDs key '\(providerID)' is not a seed provider ID")
                continue
            }
            XCTAssertNotNil(
                ModelCatalog.entry(for: modelID, provider: seed.type),
                "absoluteFallbackModelIDs['\(providerID)'] = '\(modelID)' is not in the \(seed.type) catalog"
            )
        }
    }

    func testReadmeSupportedProvidersListsEveryProvider() throws {
        let readme = try RepositoryFiles.read("README.md")
        guard let start = readme.range(of: "## Supported Providers") else {
            return XCTFail("README.md has no '## Supported Providers' section")
        }
        let rest = readme[start.upperBound...]
        let section = rest.range(of: "\n#").map { String(rest[..<$0.lowerBound]) } ?? String(rest)

        for type in ProviderType.allCases {
            let name = type.displayName
            // "Xiaomi MiMo Token Plan (OpenAI)" may be listed once as "Xiaomi MiMo Token Plan".
            let family = name.replacingOccurrences(of: #"\s*\([^)]*\)$"#, with: "", options: .regularExpression)
            XCTAssertTrue(
                section.contains(name) || section.contains(family),
                "README.md '## Supported Providers' does not mention \(name)"
            )
        }
    }
}
