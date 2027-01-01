import Foundation
import JinSearchKernel

/// What one chat's user and assistant messages say: text, quotes and file names. Thinking, images and tool output are
/// not searched.
struct ConversationSearchText {
    /// Lines where comparing bytes isn't always right. Neighbors of the same kind are one entry.
    struct SpecialLines: Equatable {
        var range: Range<Int>
        let kind: JinTextKind
    }

    static let lineBreak = UInt8(ascii: "\n")

    /// The messages, oldest first, with a line break between them. Valid UTF-8.
    private(set) var bytes: [UInt8] = []
    private(set) var specialLines: [SpecialLines] = []

    /// Adds a message from its stored content, a JSON-encoded `[ContentPart]`.
    /// - Parameter scratch: Room for one message's text. It grows when needed, so reuse it between messages.
    mutating func append(storedContent json: UnsafeBufferPointer<UInt8>, scratch: inout [UInt8]) {
        guard let count = Self.extract(json, into: &scratch), count > 0 else { return }
        if !bytes.isEmpty { bytes.append(Self.lineBreak) }
        let start = bytes.count
        if jin_search_classify(scratch, count) == .plain {
            bytes += scratch[..<count]
        } else {
            // Through String, which repairs broken UTF-8.
            bytes += String(decoding: scratch[..<count], as: UTF8.self).utf8
            noteSpecialLines(from: start)
        }
    }

    /// Gives back the room that growing left over, which can be as much as the text itself.
    mutating func trim() {
        bytes = bytes.withUnsafeBufferPointer { Array($0) }
        specialLines = specialLines.withUnsafeBufferPointer { Array($0) }
    }

    /// The line around `offset`, without its line break.
    func line(around offset: Int) -> Range<Int> {
        let start = bytes[..<offset].lastIndex(of: Self.lineBreak).map { $0 + 1 } ?? 0
        return start..<(bytes[offset...].firstIndex(of: Self.lineBreak) ?? bytes.count)
    }

    private mutating func noteSpecialLines(from start: Int) {
        var start = start
        while start < bytes.count {
            let end = bytes[start...].firstIndex(of: Self.lineBreak) ?? bytes.count
            let kind = bytes.withUnsafeBufferPointer { jin_search_classify($0.baseAddress! + start, end - start) }
            if kind != .plain {
                if let last = specialLines.last, last.kind == kind, last.range.upperBound + 1 == start {
                    specialLines[specialLines.count - 1].range = last.range.lowerBound..<end
                } else {
                    specialLines.append(SpecialLines(range: start..<end, kind: kind))
                }
            }
            start = end + 1
        }
    }

    // MARK: - Reading stored content

    /// Writes the message's text to `scratch` and returns its length, or nil when the content can't be read.
    private static func extract(_ json: UnsafeBufferPointer<UInt8>, into scratch: inout [UInt8]) -> Int? {
        while true {
            let length = scratch.withUnsafeMutableBufferPointer {
                jin_search_extract(json.baseAddress, json.count, $0.baseAddress, $0.count)
            }
            if length < 0 { break }
            if length <= scratch.count { return length }
            scratch = [UInt8](repeating: 0, count: max(length, scratch.count * 2))
        }

        // Not what JSONEncoder writes. Let JSONDecoder have the last word.
        guard let text = decodedText(of: Data(json)) else { return nil }
        let bytes = Array(text.utf8)
        if scratch.count < bytes.count { scratch = bytes } else { scratch.replaceSubrange(..<bytes.count, with: bytes) }
        return bytes.count
    }

    /// The reference for `jin_search_extract`: the same text by way of `ContentPart`, decoding the images as well.
    static func decodedText(of content: Data) -> String? {
        guard let parts = try? JSONDecoder().decode([ContentPart].self, from: content) else { return nil }
        let texts = parts.compactMap { part -> String? in
            switch part {
            case .text(let text): text
            case .quote(let quote): quote.quotedText
            case .file(let file): file.filename
            case .image, .video, .audio, .thinking, .redactedThinking: nil
            }
        }
        return texts.isEmpty ? nil : texts.joined(separator: " ")
    }
}
