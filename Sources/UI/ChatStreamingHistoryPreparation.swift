import Foundation

extension ChatStreamingOrchestrator {
    static func prepareHistory(from ctx: SessionContext) -> [Message] {
        var history: [Message]
        if let prebuilt = ctx.prebuiltHistory {
            // Already ordered domain messages from the render cache — no
            // SwiftData fault + JSON decode round-trip on the send path.
            history = prebuilt
        } else {
            let decoder = JSONDecoder()
            history = ctx.messageSnapshots
                .sorted { lhs, rhs in
                    if lhs.timestamp != rhs.timestamp {
                        return lhs.timestamp < rhs.timestamp
                    }
                    return lhs.id.uuidString < rhs.id.uuidString
                }
                .compactMap { $0.toDomain(using: decoder) }
        }

        if let systemPrompt = ctx.systemPrompt, !systemPrompt.isEmpty {
            history.insert(Message(role: .system, content: [.text(systemPrompt)]), at: 0)
        }

        if let maxMessages = ctx.maxHistoryMessages, ctx.shouldTruncateMessages {
            history = ChatContextUsageEstimator.historyCappedByMessageCount(
                history,
                maxHistoryMessages: maxMessages
            )
        }

        if ctx.shouldTruncateMessages {
            history = ChatHistoryTruncator.truncatedHistory(
                history,
                contextWindow: ctx.modelContextWindow,
                reservedOutputTokens: ctx.reservedOutputTokens
            )
        }

        // Replace any attachments whose files were deleted/moved with text
        // placeholders so a single lost attachment can't abort the whole request.
        history = MissingAttachmentSanitizer.sanitize(history)

        // A media model can use an earlier song or 3D model as its input. A chat model only needs to know of it.
        let isMediaJob = ctx.providerType == .ompPass && OMPPassModelSupport.runsAsMediaJob(ctx.modelID)
        return isMediaJob ? history : GeneratedMediaHistorySupport.describingMedia(in: history)
    }
}
