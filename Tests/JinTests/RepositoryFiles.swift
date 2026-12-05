import Foundation

/// Reads repository files for source-level lint tests (paths are repo-relative).
enum RepositoryFiles {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // Tests/JinTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // repository root
        .standardizedFileURL

    static func read(_ relativePath: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    /// Repo-relative path and contents of every `.swift` file under `relativeDirectory`, sorted by path.
    static func swiftFiles(under relativeDirectory: String) throws -> [(path: String, contents: String)] {
        let directory = root.appendingPathComponent(relativeDirectory)
        guard let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil) else {
            return []
        }
        let rootPrefix = root.path + "/"
        var files: [(path: String, contents: String)] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let absolute = url.standardizedFileURL.path
            let relative = absolute.hasPrefix(rootPrefix) ? String(absolute.dropFirst(rootPrefix.count)) : absolute
            files.append((relative, try String(contentsOf: url, encoding: .utf8)))
        }
        return files.sorted { $0.path < $1.path }
    }

    /// Non-empty, non-comment lines of a baseline file under `Tests/Baselines/`.
    static func baseline(_ name: String) throws -> Set<String> {
        let text = try read("Tests/Baselines/\(name).txt")
        return Set(
            text.split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        )
    }

    /// `text` with `//` line comments removed (string-literal aware; ignores multi-line string literals).
    static func strippingLineComments(_ text: String) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> Substring in
            var inString = false
            var previous: Character?
            var index = line.startIndex
            while index < line.endIndex {
                let character = line[index]
                if character == "\"" && previous != "\\" { inString.toggle() }
                if !inString, character == "/", previous == "/" {
                    return line[..<line.index(before: index)]
                }
                previous = character
                index = line.index(after: index)
            }
            return line
        }.joined(separator: "\n")
    }

    /// Capture groups 1...n of the first match of `pattern` in `text`; `nil` entries are groups that did not take part.
    static func firstMatchGroups(_ pattern: String, in text: String) -> [String?]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) }
        }
    }

    /// Every capture-group-1 match of `pattern` in `text`.
    static func captures(_ pattern: String, in text: String, options: NSRegularExpression.Options = []) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        }
    }
}
