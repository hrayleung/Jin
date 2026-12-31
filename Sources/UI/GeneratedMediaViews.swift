import SwiftUI

enum GeneratedMediaMetrics {
    /// As wide as a generated image, so that everything a model makes lines up.
    static let maxWidth: CGFloat = 500
    static let compactWidth: CGFloat = 300

    private static let spacing = JinSpacing.small

    /// What songs and 3D models add to a row that hasn't been on screen yet. Close enough that the chat stays put when
    /// it scrolls into view.
    static func height(of item: MessageRenderItem, columnWidth: CGFloat) -> CGFloat {
        let bubble = item.isUser
            ? ChatConversationLayoutMetrics.userBubbleMaxWidth(for: columnWidth)
            : ChatConversationLayoutMetrics.assistantBubbleMaxWidth(for: columnWidth) - 2 * JinSpacing.small
        let available = max(0, bubble - 2 * JinSpacing.medium)
        let blocks = item.isUser ? item.renderedBlocks.map(MessageReplyBlock.plain) : MessageReplyBlock.grouping(item.renderedBlocks)
        return blocks.reduce(0) { height, block in
            switch block {
            case .audio(let audio, _), .plain(.content(_, .audio(let audio))):
                return height + spacing + (audio.title == nil ? 44 : 55)
            case .model3D(let files):
                return height + spacing + cardHeight(files.first, width: min(maxWidth, available))
            case .plain(.content(_, .file(let file))) where Model3DFileSupport.isModelFile(mimeType: file.mimeType, filename: file.filename):
                return height + spacing + cardHeight(file, width: min(compactWidth, available))
            case .plain:
                return height
            }
        }
    }

    private static func cardHeight(_ file: RenderedFileContent?, width: CGFloat) -> CGFloat {
        47 + (Model3DSceneLoader.canPreview(file?.url) ? width / Model3DSceneLoader.aspectRatio + 1 : 0)
    }
}

/// The three dots at the end of a media card.
struct MediaCardMenu<Items: View>: View {
    @ViewBuilder let items: () -> Items

    var body: some View {
        Menu(content: items) {
            Image(systemName: "ellipsis")
                .font(.system(size: JinControlMetrics.iconButtonGlyphSize, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        // Not `.plain`, which only reacts to the dots themselves: 14 by 5 points.
        .menuStyle(.button)
        .buttonStyle(JinIconButtonStyle(showBackground: false))
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More actions")
        .accessibilityLabel("More actions")
    }
}
