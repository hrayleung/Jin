import XCTest
@testable import Jin

/// Ratchets that keep model metadata layers in sync with `ModelCatalog` (the single source of truth).
/// Grandfathered exceptions live in `Tests/Baselines/*.txt`; new exceptions fail. Run with
/// `JIN_WRITE_BASELINES=1 swift test --filter ModelCatalogIntegrityTests` to rewrite the baselines after
/// deliberately shrinking them.
final class ModelCatalogIntegrityTests: XCTestCase {
    private var catalogIDs: Set<String> {
        Set(ModelCatalog.orderedRecords.values.flatMap { $0.map { $0.id.lowercased() } })
    }

    /// Every ID in a `*ModelIDs: Set<String>` capability/behavior set must have an exact catalog record,
    /// so a model never gets reasoning/search/tool behavior that its catalog entry does not describe.
    func testModelIDSetsOnlyNameCatalogModels() throws {
        // Speech models have their own catalog (SpeechProviderModelCatalog / SpeechModelCapabilityRegistry).
        let excludedFiles: Set<String> = [
            "Sources/Domain/SpeechProviderModelCatalog.swift",
            "Sources/Domain/SpeechModelCapabilityRegistry.swift",
        ]
        let setLiteral = #"(?:let|var)\s+\w+ModelIDs\s*:\s*Set<String>\s*=\s*\[((?:"(?:[^"\\]|\\.)*"|[^\]"])*)\]"#

        var registryIDs: Set<String> = []
        for file in try RepositoryFiles.swiftFiles(under: "Sources") where !excludedFiles.contains(file.path) {
            for body in RepositoryFiles.captures(setLiteral, in: RepositoryFiles.strippingLineComments(file.contents)) {
                registryIDs.formUnion(RepositoryFiles.captures(#""((?:[^"\\\n]|\\.)+)""#, in: body).map { $0.lowercased() })
            }
        }
        XCTAssertGreaterThan(registryIDs.count, 400, "Lint regex no longer finds the *ModelIDs sets")

        try assertNoNewExceptions(
            registryIDs.subtracting(catalogIDs),
            baseline: "uncataloged-model-id-set-entries",
            message: "These IDs appear in a *ModelIDs set but have no exact ModelCatalog record. Add the record " +
                "(Sources/Domain/ModelCatalogRecords+*.swift) or fix the ID"
        )
    }

    /// Every catalog model ID must be named, exactly, by at least one test.
    func testEveryCatalogModelIDIsNamedByATest() throws {
        var testLiterals: Set<String> = []
        for file in try RepositoryFiles.swiftFiles(under: "Tests") {
            testLiterals.formUnion(RepositoryFiles.captures(#""((?:[^"\\\n]|\\.)+)""#, in: file.contents).map { $0.lowercased() })
        }

        try assertNoNewExceptions(
            catalogIDs.subtracting(testLiterals),
            baseline: "catalog-model-ids-without-tests",
            message: "Add a regression test that names each new catalog model ID exactly (context window, max " +
                "output, capabilities, reasoning config)"
        )
    }

    /// `.videoInput` belongs to a (provider, model) pair, and a modality table (models.dev, OpenRouter
    /// `input_modalities`, vendor docs) is not proof: several models that list video reject it upstream.
    /// Providers with their own pinned list or structural rule in `ModelCatalogTests` are excluded here.
    func testVideoInputClaimsAreLiveVerified() throws {
        let pinnedInModelCatalogTests: Set<ProviderType> = [.openrouter, .opencodeGo, .gemini, .vertexai]
        let claims = ModelCatalog.orderedRecords
            .filter { !pinnedInModelCatalogTests.contains($0.key) }
            .flatMap { provider, records in
                records.filter { $0.capabilities.contains(.videoInput) }.map { "\(provider.rawValue) \($0.id)" }
            }

        try assertMatchesBaseline(
            Set(claims),
            baseline: "video-input-verified-models",
            header: "# provider model pairs that claim .videoInput. Add a pair only after a live request carrying a synthetic\n" +
                "# clip of known content (e.g. four solid colour segments) was answered correctly; a modality table is not proof.\n",
            exact: true,
            message: "The .videoInput claims changed. Prove each new claim with a live synthetic-clip request, then " +
                "update Tests/Baselines/video-input-verified-models.txt"
        )
    }

    private func assertNoNewExceptions(
        _ current: Set<String>,
        baseline name: String,
        message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        try assertMatchesBaseline(
            current,
            baseline: name,
            header: "# Grandfathered exceptions for ModelCatalogIntegrityTests. Shrink, never grow.\n",
            exact: false,
            message: message,
            file: file,
            line: line
        )
    }

    /// `exact: false` only rejects entries missing from the baseline; `exact: true` also rejects stale baseline lines.
    private func assertMatchesBaseline(
        _ current: Set<String>,
        baseline name: String,
        header: String,
        exact: Bool,
        message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        if ProcessInfo.processInfo.environment["JIN_WRITE_BASELINES"] == "1" {
            let body = current.sorted().joined(separator: "\n")
            try (header + body + "\n").write(
                to: RepositoryFiles.root.appendingPathComponent("Tests/Baselines/\(name).txt"),
                atomically: true,
                encoding: .utf8
            )
            return
        }
        let baseline = try RepositoryFiles.baseline(name)
        let added = current.subtracting(baseline).sorted()
        XCTAssertEqual(added, [], "\(message): \(added)", file: file, line: line)
        if exact {
            let removed = baseline.subtracting(current).sorted()
            XCTAssertEqual(removed, [], "\(message). No longer claimed: \(removed)", file: file, line: line)
        }
    }
}
