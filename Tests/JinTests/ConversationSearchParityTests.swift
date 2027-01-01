import JinSearchKernel
import XCTest
@testable import Jin

/// Search may only find what Foundation's `localizedCaseInsensitiveContains` finds, and all of it. Most comparisons
/// never reach Foundation, so these tests check the claims that make that safe, character by character, against the
/// Foundation of the system they run on.
final class ConversationSearchParityTests: XCTestCase {
    private static let locales = ["en_US", "zh_CN", "ja_JP", "ko_KR", "de_DE", "fr_FR"].map(Locale.init(identifier:))

    /// Every character the kernel vouches for.
    private static let vouchedFor: [(character: Unicode.Scalar, kind: JinTextKind)] =
        (UInt32(0)...0x10FFFF).compactMap { value in
            guard let scalar = Unicode.Scalar(value) else { return nil }
            let kind = ConversationSearchParityTests.kind(of: String(Character(scalar)))
            return kind == .needsFoundation ? nil : (scalar, kind)
        }
    private static let plain = vouchedFor.filter { $0.kind == .plain }.map(\.character)

    func testVouchedForCharactersLeaveTheirNeighborsAlone() {
        XCTAssertGreaterThan(Self.vouchedFor.count, 110_000)
        let breaks: Set<Unicode.Scalar> = ["\t", "\n", "\r"]
        let locale = Self.locales[0]
        let problems = Self.inParallel(Self.vouchedFor.filter { !breaks.contains($0.character) }) { entry -> String? in
            let character = String(Character(entry.character))
            let agrees = Self.foundation("a" + character, contains: "a", locale)
                && Self.foundation("搜" + character, contains: "搜", locale)
                && Self.foundation(character + "b", contains: "b", locale)
                && (entry.character == " " || Self.foundation("a" + character + "b", contains: character, locale))
            return agrees ? nil : String(format: "U+%04X", entry.character.value)
        }
        XCTAssertEqual(problems, [])
    }

    /// A query without digits must not match a different character, in text of either plain kind.
    func testQueriesWithoutDigitsMatchOnlyTheSameCharacters() {
        let printable = (0x21...0x7E).map { String(UnicodeScalar($0)) }.filter { Int($0) == nil }
        let spelledOut = ["ss", "fi", "fl", "ff", "ffi", "st", "ae", "oe", "ij", "dz", "lj", "nj", "'n", "tm", "no", "tel", "hz", "kg"]
        let variants = Self.plain.filter { String(Character($0)).decomposedStringWithCompatibilityMapping != String(Character($0)) }
            .map { String(Character($0)) }
        XCTAssertGreaterThan(variants.count, 200)
        assertOnlySameCharactersMatch(printable + spelledOut + variants, in: Self.vouchedFor.map(\.character), after: "")
    }

    /// A query with an é or a π is not looked for in plain lines at all.
    func testPlainTextMatchesNoQueryWithOtherLetters() {
        let others = Self.vouchedFor.filter { $0.kind == .plainWithoutDigits }.map(\.character).filter { character in
            let text = String(Character(character))
            return character.properties.numericType == nil
                && !text.decomposedStringWithCompatibilityMapping.contains(where: { ("0"..."9").contains($0) })
        }
        XCTAssertGreaterThan(others.count, 1_000)
        assertNothingMatches(others.map { String(Character($0)) }, in: Self.plain)
    }

    /// After a digit Foundation compares loosely. Letters, digits and Han characters must still only match themselves in
    /// plain text, because their absence is taken to rule out a match.
    func testLooseMatchesNeedTheSameLettersDigitsAndHanCharacters() {
        let digits = (0...9).map(String.init)
        let letters = (0x61...0x7A).map { String(UnicodeScalar($0)) }
        var generator = SeededGenerator(seed: 4)
        let han = Self.plain.filter { (0x3400...0x9FFF).contains($0.value) && !(0x4DC0...0x4DFF).contains($0.value) }
            .shuffled(using: &generator).prefix(150).map { String(Character($0)) }
        assertOnlySameCharactersMatch(digits + (10...99).map(String.init), in: Self.plain, after: "")
        assertOnlySameCharactersMatch(digits + letters + han, in: Self.plain, after: "1")
    }

    func testRandomTextAgreesWithFoundation() {
        let common = "aAbBeEiIsSkKxX0192= .,-'()，。（）：　—“’…≠·🚀搜索的一かがカｶ한\n".map(String.init)
        let special = "éÉüåµπΣςαЖйậ①²₂½Ωℓ㏠㊀ⒶⅠ™ßẞﬁſKİıx̂⚠️👍🏽👨‍👩‍👧‍👦ｶﾞ豈Ａａ\u{200B}\u{00AD}\u{0301}\u{094D}".map(String.init)
        let problems = Self.inParallel(Array(0..<48)) { seed -> String? in
            var generator = SeededGenerator(seed: UInt64(1_000 + seed))
            let locale = Self.locales[seed % Self.locales.count]
            for _ in 0..<1_500 {
                let isSpecial = Int.random(in: 0..<3, using: &generator) == 0
                let messages = (0..<Int.random(in: 1...3, using: &generator)).map { _ in
                    (0..<Int.random(in: 1...14, using: &generator)).map { _ in
                        (isSpecial && Int.random(in: 0..<4, using: &generator) == 0 ? special : common)
                            .randomElement(using: &generator)!
                    }
                }
                var query: String
                if Int.random(in: 0..<10, using: &generator) < 7 {
                    let message = messages.randomElement(using: &generator)!
                    let start = message.indices.randomElement(using: &generator)!
                    query = message[start...].prefix(Int.random(in: 1...6, using: &generator)).joined()
                    if Bool.random(using: &generator) { query = query.uppercased() }
                } else {
                    query = (0..<Int.random(in: 1...3, using: &generator)).map { _ in common.randomElement(using: &generator)! }.joined()
                }
                query = query.trimmingCharacters(in: .whitespacesAndNewlines)
                // A lone accent attaches to whatever comes before it, which the grouping of messages changes.
                guard let first = query.unicodeScalars.first, !first.properties.generalCategory.isMark else { continue }

                let text = messages.map { $0.joined() }
                // One text with a line per message, which is what the first version searched.
                let whole = text.joined(separator: "\n")
                let expected = Self.foundation(whole, contains: query, locale)
                let found = ConversationSearchQuery(query, locale: locale).firstMatch(in: Self.searchText(text)) != nil
                if found != expected, !(expected && Self.isFoundationsMistake(query, in: whole)) {
                    return "\(locale.identifier): \(text.debugDescription) and \(query.debugDescription): "
                        + "Foundation \(expected), search \(found)"
                }
            }
            return nil
        }
        XCTAssertEqual(problems, [])
    }

    func testTurkishKeepsItsOwnCaseRules() {
        let turkish = Locale(identifier: "tr_TR")
        for (text, query) in [("İSTANBUL", "istanbul"), ("ISPARTA", "ısparta"), ("ISPARTA", "isparta"), ("plain", "PLAIN")] {
            let found = ConversationSearchQuery(query, locale: turkish).firstMatch(in: Self.searchText([text])) != nil
            XCTAssertEqual(found, Self.foundation(text, contains: query, turkish), "\(query) in \(text)")
        }
    }

    /// The query is checked with an explicit locale above. This is the call search used before, with the user's.
    func testAgreesWithTheCallItReplaces() {
        for (text, query) in [
            ("Wie heißt das?", "HEISST"), ("Café", "café"), ("Cafe\u{0301}", "CAFÉ"), ("Café", "cafe"), ("ﬁnd", "find"),
            ("10，000", "10,000"), ("（1）", "(1)"), ("第①章", "第1章"), ("GPT-5.2", "gpt-5"), ("搜索功能", "搜索"), ("⚠️", "⚠")
        ] {
            let found = ConversationSearchQuery(query).firstMatch(in: Self.searchText([text])) != nil
            XCTAssertEqual(found, text.localizedCaseInsensitiveContains(query), "\(query) in \(text)")
        }
    }

    /// In a Swift string Foundation finds "4）" for "4)" among the first 64 characters only. Search finds it wherever
    /// Foundation would in the best case, and so wherever it used to.
    func testLooseMatchesDoNotDependOnTheirPosition() {
        for (match, query) in [("4）", "4)"), ("4:", "4："), ("10，000", "10,000"), ("5’s", "5's")] {
            for padding in [0, 10, 62, 63, 64, 500] {
                for filler in ["x", "字", "x\n"] {
                    let text = String(repeating: filler, count: padding) + match
                    let found = ConversationSearchQuery(query).firstMatch(in: Self.searchText([text])) != nil
                    XCTAssertEqual(found, Self.foundation(text, contains: query, .current), "\(query) after \(padding) × \(filler)")
                    if text.localizedCaseInsensitiveContains(query) { XCTAssertTrue(found) }
                }
            }
        }
    }

    // MARK: - Helpers

    private static func kind(of text: String) -> JinTextKind {
        let bytes = Array(text.utf8)
        return jin_search_classify(bytes, bytes.count)
    }

    private static func foundation(_ text: String, contains query: String, _ locale: Locale) -> Bool {
        let characters = Array(text.utf16)
        return characters.withUnsafeBufferPointer { characters in
            // Foundation at its best, which takes a string whose characters it can read in place.
            let string = CFStringCreateWithCharactersNoCopy(nil, characters.baseAddress, characters.count, kCFAllocatorNull) as NSString
            let everything = NSRange(location: 0, length: characters.count)
            return string.range(of: query, options: .caseInsensitive, range: everything, locale: locale).location != NSNotFound
        }
    }

    /// Foundation finds "が" in "かЖ": it gives up half way through a composed character when a letter with case comes
    /// next. Search doesn't, and need not.
    private static func isFoundationsMistake(_ query: String, in text: String) -> Bool {
        func takenApart(_ string: String) -> [Unicode.Scalar] {
            Array(string.decomposedStringWithCanonicalMapping.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars)
        }
        let query = takenApart(query), text = takenApart(text)
        guard query.contains(where: { $0.properties.canonicalCombiningClass != .notReordered }) else { return false }
        return !text.indices.contains { text[$0...].starts(with: query) }
    }

    private static func searchText(_ messages: [String]) -> ConversationSearchText {
        var text = ConversationSearchText()
        var scratch: [UInt8] = []
        for message in messages {
            let content = Array((try? JSONEncoder().encode([ContentPart.text(message)])) ?? Data())
            content.withUnsafeBufferPointer { text.append(storedContent: $0, scratch: &scratch) }
        }
        return text
    }

    /// Searches for each query, behind `prefix`, in a list of all `characters`, each behind `prefix` on its own line.
    private func assertOnlySameCharactersMatch(
        _ queries: [String], in characters: [Unicode.Scalar], after prefix: String, line: UInt = #line
    ) {
        let (haystack, lines) = Self.list(of: characters, after: prefix)
        let problems = Self.inParallel(Array(queries.enumerated())) { position, query -> String? in
            let locale = Self.locales[position % Self.locales.count]
            var rest = NSRange(location: 0, length: haystack.length)
            while true {
                let match = haystack.range(of: prefix + query, options: .caseInsensitive, range: rest, locale: locale)
                guard match.location != NSNotFound else { return nil }
                guard let character = lines[match.location], String(Character(character)).lowercased() == query.lowercased() else {
                    return "\(prefix)\(query) matches \(haystack.substring(with: match))"
                }
                rest = NSRange(location: NSMaxRange(match), length: haystack.length - NSMaxRange(match))
            }
        }
        XCTAssertEqual(problems, [], line: line)
    }

    private func assertNothingMatches(_ queries: [String], in characters: [Unicode.Scalar], line: UInt = #line) {
        let (haystack, _) = Self.list(of: characters, after: "")
        let problems = Self.inParallel(Array(queries.enumerated())) { position, query -> String? in
            let locale = Self.locales[position % Self.locales.count]
            let everything = NSRange(location: 0, length: haystack.length)
            let match = haystack.range(of: query, options: .caseInsensitive, range: everything, locale: locale)
            return match.location == NSNotFound ? nil : "\(query) matches \(haystack.substring(with: match))"
        }
        XCTAssertEqual(problems, [], line: line)
    }

    /// All characters on a line each, behind `prefix`, and which one starts where.
    private static func list(
        of characters: [Unicode.Scalar], after prefix: String
    ) -> (text: NSString, lines: [Int: Unicode.Scalar]) {
        let breaks: Set<Unicode.Scalar> = ["\t", "\n", "\r", " "]
        var lines: [Int: Unicode.Scalar] = [:]
        var list = ""
        var length = 0
        for character in characters where !breaks.contains(character) {
            let entry = prefix + String(Character(character)) + "\n"
            lines[length] = character
            list += entry
            length += entry.utf16.count
        }
        return (list as NSString, lines)
    }

    /// Runs `problem` on every item, on all cores, and returns the first few it reports.
    private static func inParallel<Item>(_ items: [Item], _ problem: (Item) -> String?) -> [String] {
        let lock = NSLock()
        var problems: [String] = []
        let chunks = min(items.count, 64)
        DispatchQueue.concurrentPerform(iterations: chunks) { chunk in
            for index in stride(from: chunk, to: items.count, by: chunks) {
                guard let found = problem(items[index]) else { continue }
                lock.withLock { if problems.count < 20 { problems.append(found) } }
            }
        }
        return problems
    }
}

private extension Unicode.GeneralCategory {
    var isMark: Bool {
        self == .nonspacingMark || self == .spacingMark || self == .enclosingMark
    }
}
