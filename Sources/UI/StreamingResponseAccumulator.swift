import Collections
import Foundation

private enum StreamedAssistantPartRef {
    case text(Int)
    case image(Int)
    case video(Int)
    case thinking(Int)
    case redacted(RedactedThinkingBlock)
    case attachment(ContentPart)
}

private struct ThinkingBlockAccumulator {
    var text: String
    var signature: String?
    var provider: String?
}

struct StreamingResponseSnapshot {
    let assistantParts: [ContentPart]
    let toolCalls: [ToolCall]
    let searchActivities: [SearchActivity]
    let codeExecutionActivities: [CodeExecutionActivity]

    var hasRenderableAssistantContent: Bool {
        !assistantParts.isEmpty
            || !searchActivities.isEmpty
            || !codeExecutionActivities.isEmpty
    }
}

/// Accumulates streaming response parts (text, images, videos, thinking, tool calls, search activities)
/// during a streaming response session.
///
/// Extracted from ChatView.startStreamingResponse to reduce that function's complexity.
struct StreamingResponseAccumulator {
    private var assistantPartRefs: [StreamedAssistantPartRef] = []
    private var assistantTextSegments: [String] = []
    private var assistantImageSegments: [ImageContent] = []
    private var assistantVideoSegments: [VideoContent] = []
    private var assistantThinkingSegments: [ThinkingBlockAccumulator] = []
    private var toolCallsByID: OrderedDictionary<String, ToolCall> = [:]
    private var searchActivitiesByID: OrderedDictionary<String, SearchActivity> = [:]
    private var codeExecutionActivitiesByID: OrderedDictionary<String, CodeExecutionActivity> = [:]

    /// The provider type string for tagging thinking blocks (e.g. "anthropic", "gemini").
    private let providerTypeRawValue: String?

    init(providerType: ProviderType? = nil) {
        self.providerTypeRawValue = providerType?.rawValue
    }

    mutating func appendTextDelta(_ delta: String) {
        guard !delta.isEmpty else { return }
        if let last = assistantPartRefs.last, case .text(let idx) = last {
            assistantTextSegments[idx].append(delta)
        } else {
            let idx = assistantTextSegments.count
            assistantTextSegments.append(delta)
            assistantPartRefs.append(.text(idx))
        }
    }

    mutating func appendImage(_ image: ImageContent) {
        let idx = assistantImageSegments.count
        assistantImageSegments.append(image)
        assistantPartRefs.append(.image(idx))
    }

    mutating func appendVideo(_ video: VideoContent) {
        let idx = assistantVideoSegments.count
        assistantVideoSegments.append(video)
        assistantPartRefs.append(.video(idx))
    }

    /// Audio and files arrive whole, so they stay as they came.
    mutating func appendAttachment(_ part: ContentPart) {
        assistantPartRefs.append(.attachment(part))
    }

    mutating func appendThinkingDelta(_ delta: ThinkingDelta) {
        switch delta {
        case .thinking(let textDelta, let signature):
            // Anthropic opens every thinking block with an empty signature. After a signed
            // block, that marks a second block in a row. Merging them would lose the first
            // signature, and the API then rejects or drops the block that followed it.
            if textDelta.isEmpty,
               let signature,
               let last = assistantPartRefs.last,
               case .thinking(let idx) = last,
               !signature.isEmpty || (assistantThinkingSegments[idx].signature ?? "").isEmpty {
                if assistantThinkingSegments[idx].signature != signature {
                    assistantThinkingSegments[idx].signature = signature
                }
                return
            }

            if let last = assistantPartRefs.last,
               case .thinking(let idx) = last,
               assistantThinkingSegments[idx].signature == signature {
                if !textDelta.isEmpty {
                    assistantThinkingSegments[idx].text.append(textDelta)
                }
                return
            }

            let idx = assistantThinkingSegments.count
            assistantThinkingSegments.append(
                ThinkingBlockAccumulator(text: textDelta, signature: signature)
            )
            assistantPartRefs.append(.thinking(idx))

        case .redacted(let data, let id):
            assistantPartRefs.append(.redacted(RedactedThinkingBlock(data: data, id: id)))
        }
    }

    mutating func upsertSearchActivity(_ activity: SearchActivity) {
        if let existing = searchActivitiesByID[activity.id] {
            searchActivitiesByID[activity.id] = existing.merged(with: activity)
        } else {
            searchActivitiesByID[activity.id] = activity
        }
    }

    mutating func upsertToolCall(_ call: ToolCall) {
        if toolCallsByID[call.id] == nil {
            toolCallsByID[call.id] = call
            return
        }

        let existing = toolCallsByID[call.id]
        let mergedArguments = (existing?.arguments ?? [:]).merging(call.arguments) { _, newValue in newValue }
        let mergedSignature = call.signature ?? existing?.signature
        let mergedName = call.name.isEmpty ? (existing?.name ?? call.name) : call.name
        let mergedProviderContext = (existing?.providerContext ?? [:]).merging(call.providerContext ?? [:]) { _, newValue in newValue }
        toolCallsByID[call.id] = ToolCall(
            id: call.id,
            name: mergedName,
            arguments: mergedArguments,
            signature: mergedSignature,
            providerContext: mergedProviderContext.isEmpty ? nil : mergedProviderContext
        )
    }

    func buildAssistantParts() -> [ContentPart] {
        var parts: [ContentPart] = []
        parts.reserveCapacity(assistantPartRefs.count)

        for ref in assistantPartRefs {
            switch ref {
            case .text(let idx):
                parts.append(.text(assistantTextSegments[idx]))
            case .image(let idx):
                parts.append(.image(assistantImageSegments[idx]))
            case .video(let idx):
                parts.append(.video(assistantVideoSegments[idx]))
            case .thinking(let idx):
                let thinking = assistantThinkingSegments[idx]
                parts.append(.thinking(ThinkingBlock(
                    text: thinking.text,
                    signature: thinking.signature,
                    provider: thinking.provider ?? providerTypeRawValue
                )))
            case .redacted(let redacted):
                let taggedRedacted = RedactedThinkingBlock(
                    data: redacted.data,
                    provider: redacted.provider ?? providerTypeRawValue,
                    id: redacted.id
                )
                parts.append(.redactedThinking(taggedRedacted))
            case .attachment(let part):
                parts.append(part)
            }
        }

        return parts
    }

    func buildSearchActivities() -> [SearchActivity] {
        Array(searchActivitiesByID.values)
    }

    mutating func upsertCodeExecutionActivity(_ activity: CodeExecutionActivity) {
        if let existing = codeExecutionActivitiesByID[activity.id] {
            codeExecutionActivitiesByID[activity.id] = existing.merged(with: activity)
        } else {
            codeExecutionActivitiesByID[activity.id] = activity
        }
    }

    func buildCodeExecutionActivities() -> [CodeExecutionActivity] {
        Array(codeExecutionActivitiesByID.values)
    }

    func buildToolCalls() -> [ToolCall] {
        Array(toolCallsByID.values)
    }

    func snapshot() -> StreamingResponseSnapshot {
        StreamingResponseSnapshot(
            assistantParts: buildAssistantParts(),
            toolCalls: buildToolCalls(),
            searchActivities: buildSearchActivities(),
            codeExecutionActivities: buildCodeExecutionActivities()
        )
    }
}
