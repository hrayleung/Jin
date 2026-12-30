import Foundation

/// Puts generated songs and files into words before a chat goes to a chat model.
///
/// No chat API takes them in an assistant turn. A dropped song leaves an empty turn, which Anthropic rejects, and
/// Gemini would get the whole recording inline. 3D models are described whoever sent them, since no chat model reads
/// them.
enum GeneratedMediaHistorySupport {
    static func describingMedia(in messages: [Message]) -> [Message] {
        messages.map { message in
            message.replacingParts { description(of: $0, isGenerated: message.role == .assistant) }
        }
    }

    private static func description(of part: ContentPart, isGenerated: Bool) -> ContentPart? {
        switch part {
        case .audio where isGenerated:
            return .text("[Generated audio]")
        case .file(let file) where isGenerated || Model3DFileSupport.isModelFile(mimeType: file.mimeType, filename: file.filename):
            return .text(AttachmentPromptRenderer.fallbackText(for: file))
        default:
            return nil
        }
    }
}
