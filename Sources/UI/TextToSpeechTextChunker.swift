import Foundation

enum TextToSpeechTextChunker {
    static func chunks(for text: String, maxCharacters: Int) -> [String] {
        guard let trimmed = text.trimmedNonEmpty else { return [] }
        guard maxCharacters > 0 else { return [trimmed] }
        guard trimmed.count > maxCharacters else { return [trimmed] }

        var result: [String] = []
        result.reserveCapacity(max(2, trimmed.count / maxCharacters))

        let paragraphs = trimmed.split(whereSeparator: \.isNewline).map(String.init)
        var current = ""

        func flush() {
            if let out = current.trimmedNonEmpty {
                result.append(out)
            }
            current = ""
        }

        for paragraph in paragraphs {
            if paragraph.count > maxCharacters {
                flush()
                result.append(contentsOf: hardSplit(paragraph, maxCharacters: maxCharacters))
                continue
            }

            if current.isEmpty {
                current = paragraph
                continue
            }

            let candidate = current + "\n" + paragraph
            if candidate.count <= maxCharacters {
                current = candidate
            } else {
                flush()
                current = paragraph
            }
        }

        flush()
        return result
    }

    /// Ends each piece after the last sentence that fits, or the last word, or mid-word when not even one does.
    private static func hardSplit(_ text: String, maxCharacters: Int) -> [String] {
        var pieces: [String] = []
        var rest = text[...]
        while let limit = rest.index(rest.startIndex, offsetBy: maxCharacters, limitedBy: rest.endIndex), limit < rest.endIndex {
            // The character after the limit tells whether something ends exactly there.
            let window = rest[...limit]
            let end = lastEnd(of: .bySentences, in: window, by: limit) ?? lastEnd(of: .byWords, in: window, by: limit) ?? limit
            pieces.append(String(rest[..<end]))
            rest = rest[end...]
        }
        pieces.append(String(rest))
        return pieces.compactMap(\.trimmedNonEmpty)
    }

    private static func lastEnd(of unit: String.EnumerationOptions, in text: Substring, by limit: String.Index) -> String.Index? {
        var end: String.Index?
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: [unit, .substringNotRequired]) { _, _, enclosing, _ in
            if enclosing.upperBound <= limit { end = enclosing.upperBound }
        }
        return end
    }
}
