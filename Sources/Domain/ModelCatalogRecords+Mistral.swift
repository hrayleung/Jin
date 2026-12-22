import Foundation

extension ModelCatalog {
    static let mistralRecords: [Record] = [
        // Seeded — appear in the model picker on first launch
        // Mistral Medium 3.5 is seeded as the legacy short alias `mistral-medium-3.5` below.
        Record(id: "mistral-medium-3-5-26-04", displayName: "Mistral Medium 3.5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "mistral-large-3-25-12", displayName: "Mistral Large 3",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Mistral 5 Flash / Nano (public preview 2026-12-17, docs.mistral.ai/models/mistral-5-{flash,nano}
        // + HF model cards): 1M context / 256K max output, text + image, function calling,
        // prefix caching, always-on reasoning_effort low/high/max (default high).
        Record(id: "mistral-5-flash", displayName: "Mistral 5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "mistral-5-0-flash", displayName: "Mistral 5.0 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "mistral-5-nano", displayName: "Mistral 5 Nano",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "mistral-5-0-nano", displayName: "Mistral 5.0 Nano",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Mistral Large 4 (public preview 2026-10-06, docs.mistral.ai changelog
        // + model card): 1M context, multimodal, function calling, structured
        // outputs. It always reasons: reasoning_effort low|medium|high (default high),
        // and `none` is rejected (docs.mistral.ai, 2026-12-22).
        Record(id: "mistral-large-4", displayName: "Mistral Large 4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        Record(id: "mistral-small-4-0-26-03", displayName: "Mistral Small 4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "magistral-medium-1-2-25-09", displayName: "Magistral Medium",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Catalog-only — recognized when fetched via the API
        Record(id: "mistral-medium-3-1-25-08", displayName: "Mistral Medium 3.1",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "ministral-3-14b-25-12", displayName: "Ministral 3 14B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "ministral-3-8b-25-12", displayName: "Ministral 3 8B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "ministral-3-3b-25-12", displayName: "Ministral 3 3B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "devstral-2-25-12", displayName: "Devstral 2",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 256_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "codestral-25-08", displayName: "Codestral",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 256_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Catalog-only — Z.ai GLM-5.4 (docs.mistral.ai/models/zai-glm-5-4, GA
        // 2026-12-02): third-party open-weight model hosted by Mistral.
        // Inputs: text (`inputs: ["text"]`), outputs: text + reasoning, 1M context /
        // 128K max output, function calling + structured outputs + prefix caching.
        // Reasoning effort is undocumented on Mistral's wrapper, so reasoningConfig stays nil.
        Record(id: "zai-glm-5-4", displayName: "Z.ai GLM-5.4",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Catalog-only — DeepSeek V4.1 Flash 1017 (docs.mistral.ai/models/deepseek-v4-flash-1017,
        // public preview 2026-10-28): third-party open-weight model hosted by Mistral.
        // Inputs: text + image, outputs: text + reasoning, 1M context / 128K max output,
        // function calling + structured outputs + prefix caching.
        Record(id: "deepseek-v4-1-flash-1017", displayName: "DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Catalog-only — Z.ai GLM 5.3 (docs.mistral.ai/models/zai-glm-5-3, GA
        // 2026-09-28): third-party open-weight model hosted unmodified by Mistral.
        // Text model on this endpoint (no vision), 1M context / 128K max output,
        // function calling + structured outputs + prefix caching. Reasoning is
        // always-on upstream (Z.AI rejects `thinking.type: disabled`); Mistral
        // does not document a reasoning-effort field for this hosted model, so
        // reasoningConfig stays nil — Jin sends no reasoning params and exposes
        // no effort menu (same posture as mandatory-thinking models elsewhere).
        Record(id: "zai-glm-5-3", displayName: "Z.ai GLM 5.3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Z.ai GLM 5.3 Flash (docs.mistral.ai/models/zai-glm-5-3-flash.md +
        // resources/changelogs.md, 2026-10-22): 1,000,000 context / 128,000 max
        // output; input modalities text + image; output modalities text + reasoning;
        // features chat-completions, function-calling, structured-outputs,
        // agents-conversations; cached input $0.03/M → promptCaching. Reasoning
        // effort is undocumented on Mistral's third-party wrapper, so reasoningConfig
        // stays nil like `zai-glm-5-3`.
        Record(id: "zai-glm-5-3-flash", displayName: "Z.ai GLM 5.3 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Catalog-only alias: Mistral also publishes the `mistral-large-4-0`
        // spelling (model card versioned ID); same specs as `mistral-large-4`.
        Record(id: "mistral-large-4-0", displayName: "Mistral Large 4.0",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Back-compat alias for the old short ID Jin previously seeded — keeps reasoning toggle
        // available for chats already pinned to this ID.
        Record(id: "mistral-medium-3.5", displayName: "Mistral Medium 3.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
    ]
}
