import XCTest
@testable import Jin

/// Source-level lints for repository conventions. These replace the prose rules that used to live in
/// CLAUDE.md / AGENTS.md / GEMINI.md: if a convention matters, it fails here instead of being re-read.
final class RepositoryConventionsTests: XCTestCase {
    func testSwiftFilesIndentWithSpacesNotTabs() throws {
        let files = try RepositoryFiles.swiftFiles(under: "Sources") + RepositoryFiles.swiftFiles(under: "Tests")
        let offenders = files.filter { $0.contents.contains("\t") }.map(\.path)
        XCTAssertEqual(offenders, [], "Indent Swift with 4 spaces; tab characters found")
    }

    func testTestCasesAreFinalAndOneIsNamedAfterItsFile() throws {
        // Shared base classes that other test cases subclass.
        let baseClasses: Set<String> = ["XCTestCase", "PreferencesSandboxedTestCase", "ModelRequestTestCase"]
        let declaration = #"^\s*(?:@\w+\s+)*(final\s+)?class\s+(\w+)\s*:\s*(\w+)"#
        var problems: [String] = []

        for file in try RepositoryFiles.swiftFiles(under: "Tests/JinTests") {
            let stem = URL(fileURLWithPath: file.path).deletingPathExtension().lastPathComponent
            let regex = try NSRegularExpression(pattern: declaration, options: .anchorsMatchLines)
            let text = file.contents
            var testCaseNames: [String] = []

            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let nameRange = Range(match.range(at: 2), in: text),
                      let superRange = Range(match.range(at: 3), in: text) else { continue }
                let name = String(text[nameRange])
                guard baseClasses.contains(String(text[superRange])), !baseClasses.contains(name) else { continue }
                testCaseNames.append(name)
                if match.range(at: 1).location == NSNotFound {
                    problems.append("\(file.path): `\(name)` must be declared `final class`")
                }
                if !name.hasSuffix("Tests") {
                    problems.append("\(file.path): `\(name)` must end in `Tests`")
                }
            }

            if !testCaseNames.isEmpty, !testCaseNames.contains(stem) {
                problems.append("\(file.path): declares \(testCaseNames) but no `\(stem)`; name the file after its test case")
            }
        }

        XCTAssertEqual(problems, [])
    }

    func testSwiftDataModelsAreNamedEntity() throws {
        var offenders: [String] = []
        for file in try RepositoryFiles.swiftFiles(under: "Sources") {
            let names = RepositoryFiles.captures(
                #"@Model\s+(?:(?:public|internal|final)\s+)*class\s+(\w+)"#,
                in: file.contents
            )
            offenders += names.filter { !$0.hasSuffix("Entity") }.map { "\(file.path): \($0)" }
        }
        XCTAssertEqual(offenders, [], "SwiftData @Model classes are named `*Entity`")
    }

    func testProviderAdaptersAreNamedAdapterAndLiveInAdapters() throws {
        var adapterCount = 0
        var offenders: [String] = []
        for file in try RepositoryFiles.swiftFiles(under: "Sources") {
            let names = RepositoryFiles.captures(
                #"(?:actor|class|struct)\s+(\w+)\s*:[^{]*\bLLMProviderAdapter\b"#,
                in: file.contents
            )
            adapterCount += names.count
            for name in names where !name.hasSuffix("Adapter") || !file.path.hasPrefix("Sources/Adapters/") {
                offenders.append("\(file.path): \(name)")
            }
        }
        XCTAssertGreaterThan(adapterCount, 0, "Lint regex no longer finds LLMProviderAdapter conformances")
        XCTAssertEqual(offenders, [], "LLMProviderAdapter conformers are named `*Adapter` and live in Sources/Adapters/")
    }

    /// Credentials intentionally live in app persistence / preference storage. Automated reviewers often
    /// suggest a Keychain migration; only make that change when the user explicitly asks for it.
    func testCredentialsAreNotMovedIntoTheKeychain() throws {
        let keychainCalls = #"\bSecItem(?:Add|CopyMatching|Update|Delete)\s*\("#
        let offenders = try RepositoryFiles.swiftFiles(under: "Sources")
            .filter { !RepositoryFiles.captures("(\(keychainCalls))", in: $0.contents).isEmpty }
            .map(\.path)
        XCTAssertEqual(offenders, [], "Keychain APIs are not used for credentials unless the user asks for it")
    }

    func testNoProviderAPIKeysAreCommitted() throws {
        let patterns = [
            #"(sk-(?:ant-|proj-)?[A-Za-z0-9_-]{32,})"#,
            #"(AIza[0-9A-Za-z_-]{35})"#,
            #"(xai-[A-Za-z0-9]{40,})"#,
            #"(gh[pousr]_[A-Za-z0-9]{36,})"#,
        ]
        var findings: [String] = []
        for directory in ["Sources", "Tests"] {
            for file in try RepositoryFiles.swiftFiles(under: directory) {
                for pattern in patterns {
                    findings += RepositoryFiles.captures(pattern, in: file.contents)
                        .map { "\(file.path): \($0.prefix(12))…" }
                }
            }
        }
        XCTAssertEqual(findings, [], "Never commit API keys; use obviously fake placeholders in tests")
    }
}
