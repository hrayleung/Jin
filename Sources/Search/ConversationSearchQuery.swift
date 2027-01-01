import Foundation
import JinSearchKernel

/// One search, prepared once and then compared with every chat.
///
/// Messages match when `localizedCaseInsensitiveContains` says so. Running that over every chat on every keystroke takes
/// too long, so the kernel compares bytes wherever that gives the same answer, and Foundation is asked about the few
/// lines where it might not. `JinTextKind` says where the difference lies, and `ConversationSearchParityTests` checks
/// each claim made here against Foundation.
struct ConversationSearchQuery: Sendable {
    /// Where Foundation can find a match that the kernel doesn't.
    private enum Doubt {
        /// Only in lines that need Foundation anyway.
        case linesThatNeedFoundation
        /// In special lines of either kind. Also in plain lines that contain these bytes, if there are any.
        case specialLines(andPlainLinesWith: [UInt8]?)
        case everywhere
    }

    let text: String
    private let locale: Locale
    private let lowercased: String
    /// The query as the kernel wants it, or nil when only Foundation can compare it.
    private let needle: [UInt8]?
    private let doubt: Doubt

    /// Languages where capital and small letters pair up differently, such as Turkish I and ı.
    private static let languagesWithOwnCaseRules: Set<String> = ["tr", "az", "lt"]

    init(_ text: String, locale: Locale = .current) {
        self.text = text
        self.locale = locale
        lowercased = text.lowercased()

        let language = locale.language.languageCode?.identifier ?? ""
        if Self.languagesWithOwnCaseRules.contains(language) || text.utf8.contains(ConversationSearchText.lineBreak) {
            needle = nil
            doubt = .everywhere
            return
        }

        let characters = text.precomposedStringWithCanonicalMapping.unicodeScalars.map(QueryCharacter.init)
        let isPlain = characters.allSatisfy { $0.kind == .plain }
        needle = isPlain ? characters.flatMap(\.bytes) : nil

        if characters.contains(where: \.isDigit) {
            // From a digit on, Foundation compares loosely: "1，" finds "1,". But in plain lines letters, digits and Han
            // characters still only match themselves, so there has to be this run of them.
            let run = Self.longestRun(in: characters, of: \.isStrictAfterDigit)
            let isWholeQuery = run.count == needle?.count
            doubt = run.isEmpty ? .everywhere : .specialLines(andPlainLinesWith: isWholeQuery ? nil : run)
        } else if isPlain {
            doubt = .linesThatNeedFoundation
        } else if characters.contains(where: { $0.kind == .plainWithoutDigits }) {
            // An é or a π. Plain lines have none.
            doubt = .specialLines(andPlainLinesWith: nil)
        } else {
            let run = Self.longestRun(in: characters) { $0.kind == .plain }
            doubt = run.isEmpty ? .everywhere : .specialLines(andPlainLinesWith: run)
        }
    }

    /// Whether a title, model ID or provider name matches. `name` must be lowercased.
    func matches(lowercasedName name: String) -> Bool {
        name.contains(lowercased)
    }

    /// A place where the messages match.
    func firstMatch(in text: ConversationSearchText) -> ConversationSearchSnippet? {
        (kernelMatch(in: text) ?? foundationMatch(in: text)).map { ConversationSearchSnippet(text: text.bytes, match: $0) }
    }

    // MARK: - Comparing

    private func kernelMatch(in text: ConversationSearchText) -> Range<Int>? {
        guard let needle else { return nil }
        var offset = 0
        var specialLines = text.specialLines[...]
        while let start = Self.firstOffset(of: needle, in: text.bytes, from: offset) {
            specialLines = specialLines.drop { $0.range.upperBound <= start }
            guard let line = specialLines.first, line.kind == .needsFoundation, line.range.contains(start) else {
                return start..<(start + needle.count)
            }
            offset = line.range.upperBound
        }
        return nil
    }

    private func foundationMatch(in text: ConversationSearchText) -> Range<Int>? {
        switch doubt {
        case .everywhere:
            return foundationMatch(in: text.bytes, range: 0..<text.bytes.count)
        case .linesThatNeedFoundation:
            return text.specialLines.lazy.filter { $0.kind == .needsFoundation }
                .compactMap { foundationMatch(in: text.bytes, range: $0.range) }.first
        case .specialLines(let run):
            if let match = text.specialLines.lazy.compactMap({ foundationMatch(in: text.bytes, range: $0.range) }).first {
                return match
            }
            guard let run else { return nil }
            var offset = 0
            while let start = Self.firstOffset(of: run, in: text.bytes, from: offset) {
                let line = text.line(around: start)
                if let match = foundationMatch(in: text.bytes, range: line) { return match }
                offset = line.upperBound
            }
            return nil
        }
    }

    private static func firstOffset(of needle: [UInt8], in text: [UInt8], from start: Int) -> Int? {
        let offset = text.withUnsafeBufferPointer { text -> Int in
            guard let base = text.baseAddress else { return -1 }
            return jin_search_find(base + start, text.count - start, needle, needle.count)
        }
        return offset >= 0 ? start + offset : nil
    }

    /// `localizedCaseInsensitiveContains`, but it says where, and it finds loose matches in the whole text.
    private func foundationMatch(in bytes: [UInt8], range: Range<Int>) -> Range<Int>? {
        guard !range.isEmpty else { return nil }
        let characters = Array(String(decoding: bytes[range], as: UTF8.self).utf16)
        let match = characters.withUnsafeBufferPointer { characters -> NSRange in
            // Foundation has to be able to read the characters in place. In a Swift string it can't, and then it compares
            // loosely after a digit within the first 64 characters only.
            guard let string = CFStringCreateWithCharactersNoCopy(
                nil, characters.baseAddress, characters.count, kCFAllocatorNull
            ) as NSString? else { return NSRange(location: NSNotFound, length: 0) }
            let everything = NSRange(location: 0, length: characters.count)
            return string.range(of: text, options: .caseInsensitive, range: everything, locale: locale)
        }
        guard match.location != NSNotFound else { return nil }
        let start = Self.advance(range.lowerBound, by: match.location, in: bytes)
        return start..<Self.advance(start, by: match.length, in: bytes)
    }

    /// The offset in UTF-8 that lies `length` UTF-16 units after `offset`.
    private static func advance(_ offset: Int, by length: Int, in text: [UInt8]) -> Int {
        var offset = offset, left = length
        while left > 0, offset < text.count {
            switch text[offset] {
            case ..<0x80: offset += 1
            case ..<0xE0: offset += 2
            case ..<0xF0: offset += 3
            default:
                offset += 4
                left -= 1
            }
            left -= 1
        }
        return min(offset, text.count)
    }

    // MARK: - Characters of the query

    private struct QueryCharacter {
        let bytes: [UInt8]
        let kind: JinTextKind
        /// Whether Foundation compares loosely from here on. Digits of any script do that. So may characters that stand
        /// for one, like ① and ㏠.
        let isDigit: Bool
        let isStrictAfterDigit: Bool

        init(_ scalar: Unicode.Scalar) {
            let text = String(Character(scalar))
            let isCapital = ("A"..."Z").contains(scalar)
            bytes = isCapital ? [UInt8(ascii: scalar) | 0x20] : Array(text.utf8)
            kind = jin_search_classify(bytes, bytes.count)
            isDigit = ("0"..."9").contains(scalar) || kind != .plain && (
                scalar.properties.numericType != nil
                    || text.decomposedStringWithCompatibilityMapping.unicodeScalars.contains { ("0"..."9").contains($0) }
            )
            isStrictAfterDigit = switch scalar {
            case "a"..."z", "A"..."Z", "0"..."9", "\u{3400}"..."\u{4DBF}", "\u{4E00}"..."\u{9FFF}": true
            default: false
            }
        }
    }

    private static func longestRun(in characters: [QueryCharacter], of isIncluded: (QueryCharacter) -> Bool) -> [UInt8] {
        characters.split { !isIncluded($0) }.map { $0.flatMap(\.bytes) }.max { $0.count < $1.count } ?? []
    }
}
