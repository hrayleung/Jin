import XCTest

/// Agent instructions rot silently. Before this test existed they cited a runbook path that never existed,
/// OpenAI cache fields the code never sent, and a Keychain store that had been deleted. Every repository
/// path, file name and Swift symbol cited in a code span of `AGENTS.md`, `CLAUDE.md`, `GEMINI.md` or a skill
/// must exist.
final class AgentInstructionReferencesTests: XCTestCase {
    /// Framework and module names the instructions may cite that this repository does not declare.
    private let externalSymbols: Set<String> = [
        "AVAudioPlayer", "Color", "Jin", "Material", "ModelContainer", "TextField", "View", "XCTestCase",
    ]
    private let fileExtensions: Set<String> = [
        "app", "dmg", "gif", "jpeg", "jpg", "json", "md", "mp3", "mp4", "pdf", "plist", "png", "sh", "svg",
        "swift", "txt", "wav", "webp", "xml", "yaml", "yml", "zip",
    ]
    private static let fileName = #"^[A-Za-z0-9_+.-]+\.(?:swift|sh|md|plist|xml|yml|yaml)$"#

    func testCitedRepositoryPathsExist() throws {
        let pathToken = #"(?<![\w./-])((?:Sources|Tests|Packaging|docs|\.agents|\.github)/[^\s`'"),;]*)"#
        var missing: [String] = []
        for doc in try instructionFiles() {
            for span in codeSpans(in: doc.contents) + linkTargets(in: doc.contents) {
                for raw in RepositoryFiles.captures(pathToken, in: span) {
                    let path = raw.trimmingCharacters(in: CharacterSet(charactersIn: ".:]}"))
                    guard !path.contains(where: { "*{}<>$".contains($0) }) else { continue }
                    if !FileManager.default.fileExists(atPath: RepositoryFiles.root.appendingPathComponent(path).path) {
                        missing.append("\(doc.path): \(path)")
                    }
                }
            }
        }
        XCTAssertEqual(missing, [], "Instructions cite paths that do not exist")
    }

    func testCitedFileNamesExist() throws {
        let existing = try repositoryFileNames()
        var missing: [String] = []
        for doc in try instructionFiles() {
            for span in codeSpans(in: doc.contents)
            where span.range(of: Self.fileName, options: .regularExpression) != nil && !existing.contains(span) {
                missing.append("\(doc.path): \(span)")
            }
        }
        XCTAssertEqual(missing, [], "Instructions cite files that do not exist")
    }

    func testCitedSwiftSymbolsAreDeclared() throws {
        let sources = try RepositoryFiles.swiftFiles(under: "Sources") + RepositoryFiles.swiftFiles(under: "Tests")
        let declaration = #"\b(?:class|struct|enum|actor|protocol|typealias|extension)\s+([A-Z][A-Za-z0-9_]*)"#
        var filesDeclaring: [String: [String]] = [:]
        for file in sources {
            for name in Set(RepositoryFiles.captures(declaration, in: file.contents)) {
                filesDeclaring[name, default: []].append(file.contents)
            }
        }
        let allSource = sources.map(\.contents).joined(separator: "\n")

        func mentions(_ word: String, in text: String) -> Bool {
            text.range(of: #"\b\#(word)\b"#, options: .regularExpression) != nil
        }

        // `Type`, `Type.member`, `.member`, optionally followed by call syntax such as `(for:)`.
        let typeOrMember = #"^([A-Z][A-Za-z0-9]*)?(?:\.([a-z][A-Za-z0-9]*))?(?:\(.*\))?$"#
        var undeclared: [String] = []
        for doc in try instructionFiles() {
            for span in codeSpans(in: doc.contents) where span.range(of: Self.fileName, options: .regularExpression) == nil {
                guard let parts = RepositoryFiles.firstMatchGroups(typeOrMember, in: span) else { continue }
                switch (parts[0], parts[1]) {
                case let (type?, member):
                    if externalSymbols.contains(type) { continue }
                    guard let files = filesDeclaring[type] else {
                        undeclared.append("\(doc.path): \(span)")
                        continue
                    }
                    if let member, !files.contains(where: { mentions(member, in: $0) }) {
                        undeclared.append("\(doc.path): \(span)")
                    }
                case let (nil, member?):
                    if !fileExtensions.contains(member), !mentions(member, in: allSource) {
                        undeclared.append("\(doc.path): \(span)")
                    }
                case (nil, nil):
                    continue
                }
            }
        }
        XCTAssertEqual(undeclared, [], "Instructions cite Swift symbols this repository does not declare")
    }

    // MARK: - Helpers

    private func instructionFiles() throws -> [(path: String, contents: String)] {
        var paths = ["AGENTS.md", "CLAUDE.md", "GEMINI.md"]
        let skills = RepositoryFiles.root.appendingPathComponent(".agents/skills")
        if let enumerator = FileManager.default.enumerator(at: skills, includingPropertiesForKeys: nil) {
            for case let url as URL in enumerator where url.pathExtension == "md" {
                let relative = url.standardizedFileURL.path.components(separatedBy: "/.agents/skills/").last ?? url.lastPathComponent
                paths.append(".agents/skills/" + relative)
            }
        }
        return try paths.sorted().compactMap { path in
            let url = RepositoryFiles.root.appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return (path, try String(contentsOf: url, encoding: .utf8))
        }
    }

    /// Contents of single-backtick code spans, trimmed.
    private func codeSpans(in markdown: String) -> [String] {
        RepositoryFiles.captures(#"(?<!`)`([^`\n]+)`(?!`)"#, in: markdown).map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// Relative markdown link targets, e.g. `[release script](Packaging/release.sh)`.
    private func linkTargets(in markdown: String) -> [String] {
        RepositoryFiles.captures(#"\]\(([^)\s:]+)\)"#, in: markdown)
    }

    private func repositoryFileNames() throws -> Set<String> {
        var names: Set<String> = []
        let skipped: Set<String> = [".build", ".git", ".swiftpm", "dist"]
        let enumerator = FileManager.default.enumerator(at: RepositoryFiles.root, includingPropertiesForKeys: nil)
        while let url = enumerator?.nextObject() as? URL {
            if skipped.contains(url.lastPathComponent) {
                enumerator?.skipDescendants()
                continue
            }
            names.insert(url.lastPathComponent)
        }
        return names
    }
}
