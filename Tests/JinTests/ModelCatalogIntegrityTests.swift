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
        let excludedFiles: Set<String> = ["Sources/Domain/SpeechProviderModelCatalog.swift"]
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

    private func assertNoNewExceptions(
        _ current: Set<String>,
        baseline name: String,
        message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        if ProcessInfo.processInfo.environment["JIN_WRITE_BASELINES"] == "1" {
            let header = "# Grandfathered exceptions for ModelCatalogIntegrityTests. Shrink, never grow.\n"
            let body = current.sorted().joined(separator: "\n")
            try (header + body + "\n").write(
                to: RepositoryFiles.root.appendingPathComponent("Tests/Baselines/\(name).txt"),
                atomically: true,
                encoding: .utf8
            )
            return
        }
        let newExceptions = current.subtracting(try RepositoryFiles.baseline(name)).sorted()
        XCTAssertEqual(newExceptions, [], "\(message): \(newExceptions)", file: file, line: line)
    }
}
