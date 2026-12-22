import Foundation

// MARK: - SubQ (Subquadratic) Records
//
// Listed at https://docs.subq.ai/using-the-api/models/ and served by
// https://api.subq.ai/v1/models.
//
// SubQ Savant (`subq-savant-1.4` and alias `subq-savant-latest`) is a 4M-token
// long-context reasoning model supporting Chat Completions and Responses APIs,
// image input, inline PDF/document input, function calling, structured outputs,
// and automatic prompt caching. Reasoning is always on (`low`, `high` default,
// `max`) and temperature is fixed at 1. `subq-savant-1.5` (early access, 2026-12)
// lists the same features and limits; `subq-savant-latest` still points at 1.4.
//
// `subq-snap-1.3` / `subq-snap-latest` are Decisions-API-only models (not chat
// completions) and are intentionally excluded from the chat catalog.

extension ModelCatalog {

    static let subqRecords: [Record] = [
        Record(id: "subq-savant-1.4", displayName: "SubQ Savant 1.4",
               capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 4_194_304,
               maxOutputTokens: 4_194_304,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "subq-savant-1.5", displayName: "SubQ Savant 1.5",
               capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 4_194_304,
               maxOutputTokens: 4_194_304,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "subq-savant-latest", displayName: "SubQ Savant Latest",
               capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 4_194_304,
               maxOutputTokens: 4_194_304,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
    ]
}
