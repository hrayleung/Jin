import Foundation

/// The words around a match, cut to fit a sidebar row and split where the highlight goes.
struct ConversationSearchSnippet: Equatable, Sendable {
    let before: String
    let match: String
    let after: String

    private static let charactersBeforeMatch = 20
    private static let charactersInAll = 80
    /// Room for one character, generously: a family emoji takes 25 bytes. Decoding no more than what can be shown
    /// makes a match at the end of a long chat as cheap as one at its start.
    private static let bytesPerCharacter = 32

    /// - Parameters:
    ///   - text: Valid UTF-8.
    ///   - range: The match, in bytes, on character boundaries.
    init(text: [UInt8], match range: Range<Int>) {
        var start = max(0, range.lowerBound - Self.charactersBeforeMatch * Self.bytesPerCharacter)
        while start < range.lowerBound, Self.isInsideCharacter(text[start]) { start += 1 }
        let leading = String(decoding: text[start..<range.lowerBound], as: UTF8.self)
        let shownBefore = leading.suffix(Self.charactersBeforeMatch)
        let isCutBefore = start > 0 || shownBefore.startIndex > leading.startIndex

        let matched = String(decoding: text[range], as: UTF8.self)
        var room = Self.charactersInAll - shownBefore.count
        let shownMatch = matched.prefix(room)
        room -= shownMatch.count

        var end = min(text.count, range.upperBound + room * Self.bytesPerCharacter)
        while end < text.count, end > range.upperBound, Self.isInsideCharacter(text[end]) { end -= 1 }
        let trailing = String(decoding: text[range.upperBound..<end], as: UTF8.self)
        let shownAfter = trailing.prefix(room)
        let isCutAfter = shownMatch.endIndex < matched.endIndex || shownAfter.endIndex < trailing.endIndex
            || end < text.count

        before = (isCutBefore ? "…" : "") + Self.singleLine(shownBefore)
        match = Self.singleLine(shownMatch)
        after = Self.singleLine(shownAfter) + (isCutAfter ? "…" : "")
    }

    private static func isInsideCharacter(_ byte: UInt8) -> Bool {
        byte & 0xC0 == 0x80
    }

    private static func singleLine(_ text: Substring) -> String {
        text.components(separatedBy: .newlines).joined(separator: " ")
    }
}
