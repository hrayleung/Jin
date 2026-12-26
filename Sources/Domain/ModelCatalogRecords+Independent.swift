import Foundation

// MARK: - Independent Provider Records

extension ModelCatalog {

    // MARK: Anthropic

    static let anthropicRecords: [Record] = [
        // Fable/Mythos 5.2: official model/migration/effort docs, 2026-11-09.
        // Always-on adaptive thinking; prefix-bound replay uses the documented drop policy.
        Record(id: "claude-fable-5-2", displayName: "Claude Fable 5.2",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high, supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-mythos-5-2", displayName: "Claude Mythos 5.2",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high, supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),

        // Fable/Mythos 5.1 (2026-09-01): same 1M / 128k / always-on adaptive thinking /
        // effort low…max (default high) surface as Fable 5. Official IDs from
        // platform.claude.com/docs/en/models/fable-5-1/overview. Mythos 5.1 is
        // Project Glasswing only. Code execution is documented (C2PA on files the
        // tool produces). Thinking `{type:"disabled"}` still 400s.
        Record(id: "claude-fable-5-1", displayName: "Claude Fable 5.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-mythos-5-1", displayName: "Claude Mythos 5.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Fable/Mythos 5: adaptive thinking always on, effort low…max, no sampling params.
        // Official Supported features (2026-07) include code execution, memory tool, and PTC.
        // Fable may return stop_reason=refusal (HTTP 200). Mythos 5 is Project Glasswing only.
        Record(id: "claude-fable-5", displayName: "Claude Fable 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-mythos-5", displayName: "Claude Mythos 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Opus 5: successor to Opus 4.8 at the same $5/$25 pricing, 1M context (default AND
        // maximum — there is no separate 1M model ID) / 128k output. Same adaptive-thinking
        // surface as 4.8 with two flips handled in AnthropicModelLimits: thinking is ON when
        // `thinking` is omitted, and an explicit `{type: "disabled"}` is only accepted at
        // effort `high` or below. Full low…max effort ladder; fast mode supported.
        Record(id: "claude-opus-5", displayName: "Claude Opus 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Opus 5.6 (platform.claude.com opus-5-6 overview, what's-new and migration guide,
        // released 2026-12-21): 1M context / 128k output, low…max effort with `medium` as the
        // default. Thinking is always on: `disabled`, `between_tools` and `budget_tokens`
        // all 400. Thinking blocks are checked against the request prefix, so replay sends
        // the documented drop policy (AnthropicModelLimits.requiresThinkingBindingControls).
        // Fast mode is not offered on the Claude API, only on Google Cloud. Needs 30-day
        // data retention.
        Record(id: "claude-opus-5-6", displayName: "Claude Opus 5.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium, supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // Opus 5.5 (platform.claude.com opus-5-5 overview + what's-new, released
        // 2026-09-22): 1M context / 128k output, full low…max effort ladder, but the
        // default effort flips to `medium` and thinking is adaptive-ONLY — both
        // `{type:"disabled"}` and `budget_tokens` 400, handled in AnthropicModelLimits.
        // Fast mode (`speed:"fast"`) is supported on the Claude API. Feature list:
        // prompt caching (512 min), batch, Files API, PDF, vision, tools. Code
        // execution is not on the model page's feature list, but the code-execution
        // tool page's `supportedModels` names `claude-opus-5-5` (re-checked 2026-09-29),
        // and `code_execution_20250825` — the version Jin sends — is accepted by every
        // supported model. Forced tool use (`tool_choice` any/tool) 400s; Jin never
        // emits those anyway.
        Record(id: "claude-opus-5-5", displayName: "Claude Opus 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-opus-4-8", displayName: "Claude Opus 4.8",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-opus-4-7", displayName: "Claude Opus 4.7",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-opus-4-6", displayName: "Claude Opus 4.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Sonnet 5.6 (platform.claude.com sonnet-5-6 overview, what's-new and migration
        // guide, released 2026-12-21): same limits and always-on thinking surface as
        // Opus 5.6. The default effort is `medium`, not Sonnet 5.5's `high`. No fast mode.
        Record(id: "claude-sonnet-5-6", displayName: "Claude Sonnet 5.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium, supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // Sonnet 5.5 (platform.claude.com models/sonnet-5-5 overview + what's-new, released
        // 2026-09-28): 1M context / 128k output, text+image input, adaptive thinking on by
        // default with the full low…max effort ladder and `high` as the default effort.
        // Sonnet 5's always-on posture carries over: `{type:"disabled"}` and `budget_tokens`
        // both 400 (the new `between_tools` value is the only lower setting and is not
        // surfaced), so it joins the always-on set and Jin never emits either. Forced tool
        // use (`tool_choice` any/tool) 400s — Jin never emits those. Non-default sampling
        // params 400 (stripped by AnthropicModelLimits, which matches the `claude-sonnet-5`
        // family prefix). Not in fast mode. Code execution: named in the code-execution
        // tool page's `supportedModels`. Web search dynamic filtering: "Claude 4.6 and
        // later". Vertex lists the same ID as a partner model Jin's Vertex adapter cannot
        // call (see the note atop `vertexAIRecords`).
        Record(id: "claude-sonnet-5-5", displayName: "Claude Sonnet 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Sonnet 5: best speed/intelligence combination in the Sonnet tier, near-Opus quality
        // on coding and agentic work. Adaptive thinking is always on (model card 2026-09):
        // omit `thinking` for the default; `{type: "disabled"}` must not be sent (Fable-class).
        // Full effort range low...max (first Sonnet-tier model with xhigh). Unlike Fable 5,
        // Sonnet 5 DOES support server-side code execution and web search (incl. dynamic
        // filtering) at launch.
        Record(id: "claude-sonnet-5", displayName: "Claude Sonnet 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-sonnet-4-6", displayName: "Claude Sonnet 4.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-opus-4-5-20251101", displayName: "Claude Opus 4.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 1024),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-sonnet-4-5-20250929", displayName: "Claude Sonnet 4.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 1024),
               isFullySupported: true, isSeeded: true),
        // Haiku 5.5 (platform.claude.com models/haiku-5-5 overview + what's-new, released
        // 2026-10-07): 1M context / 128k output, text+image input. Adaptive thinking is on
        // by default and turns off with `{type:"disabled"}` at high or below; xhigh/max
        // paired with disabled 400s (clamped like Opus 5). Ladder low…max, default medium.
        // Non-default sampling params and `budget_tokens` 400. Thinking text stays omitted
        // unless `thinking.display` is "summarized". Not fast mode and not always-on.
        // Code execution: the migration guide accepts `code_execution_20250825` and later.
        // Dynamic filtering: the web-search tool page says "Claude 4.6 and later".
        // The overview modality line is text and images. PDF is still native: the
        // PDF support page says every active model accepts document blocks, and the
        // context-window page caps a Haiku 5.5 request at 600 PDF pages. The Vertex
        // partner card also lists PDF, but that adapter cannot call this ID (see the
        // note atop `vertexAIRecords`). Prompt caching is the same `cache_control`
        // surface as the other current Claude records.
        Record(id: "claude-haiku-5-5", displayName: "Claude Haiku 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-haiku-4-5-20251001", displayName: "Claude Haiku 4.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 1024),
               isFullySupported: true, isSeeded: true),
        Record(id: "claude-opus-4-1-20250805", displayName: "Claude Opus 4.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               maxOutputTokens: 32_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "claude-opus-4-20250514", displayName: "Claude Opus 4 (Legacy)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               maxOutputTokens: 32_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: false, isSeeded: false),
        Record(id: "claude-sonnet-4-20250514", displayName: "Claude Sonnet 4 (Legacy)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "claude-opus-4", displayName: "Claude Opus 4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "claude-sonnet-4", displayName: "Claude Sonnet 4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 200_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "claude-haiku-4", displayName: "Claude Haiku 4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 200_000,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 1024),
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: Perplexity

    static let perplexityRecords: [Record] = [
        // Seeded. `.nativePDF` is deliberately not claimed: the Perplexity adapter
        // only speaks Chat Completions and text-fallbacks `.file` parts, so Native
        // would send a filename stub.
        Record(id: "sonar", displayName: "Sonar",
               capabilities: [.streaming, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "sonar-pro", displayName: "Sonar Pro",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "sonar-reasoning-pro", displayName: "Sonar Reasoning Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "sonar-deep-research", displayName: "Sonar Deep Research",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Catalog-only
        Record(id: "sonar-reasoning", displayName: "Sonar Reasoning",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // `openai/gpt-6.1-sol` appeared on Perplexity's Agent API pricing
        // (2026-09-29) but is deliberately omitted: this adapter only speaks the
        // Sonar Chat Completions surface, so the ID is not callable through it.
    ]

    // MARK: DeepInfra

    static let deepInfraRecords: [Record] = [
        // DeepInfra model metadata and per-model chat schemas, 2026-12-26. GLM-5.4 and Ling 3.3 Flash
        // also list video input; `.videoInput` stays unclaimed until a live probe.
        Record(id: "zai-org/GLM-5.4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "tencent/Hy4.1-flash", displayName: "Hy4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionAI/Ling-3.3-flash", displayName: "Ling 3.3 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // DeepInfra model metadata and per-model chat schemas, 2026-12-22. It publishes no
        // output limit for either model.
        Record(id: "meta-models/Muse-Glimmer-1.5-30B", displayName: "Muse Glimmer 1.5 30B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionAI/Ling-3.2-flash", displayName: "Ling 3.2 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // DeepInfra live /models/list + model pages (2026-11-20 through 2026-11-26).
        // Toggle reasoning kept conservative where model-specific effort bands are
        // unpublished on DeepInfra. Video is omitted without a live video probe.
        Record(id: "inclusionAI/LingSante-3.1-air-VL", displayName: "LingSante 3.1 Air VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "thinkingmachines/Inkling-2-Mini", displayName: "Inkling 2 Mini",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "tencent/Hy4-flash", displayName: "Hy4 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "tencent/Hy4", displayName: "Hy4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "RadixArk/DaisyRose-27B", displayName: "DaisyRose 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Thinking Machines Inkling 2 Small (deepinfra.com/thinkingmachines/Inkling-2-Small):
        // DeepInfra caps context window at 262,144 tokens (model card is 1M upstream).
        // Text+image, tools, structured outputs, prompt caching; reasoning_effort
        // none/low/medium/high/xhigh (on by default; high default, none turns off).
        Record(id: "thinkingmachines/Inkling-2-Small", displayName: "Inkling 2 Small",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // The model card lists cached-input pricing and the exact-ID chat schema
        // accepts reasoning.enabled without a published model-specific effort band.
        Record(id: "Qwen/Qwen4-Max", displayName: "Qwen4 Max",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .videoInput],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Official model metadata + exact-ID schema/openai-chat-completions (Nov 5).
        // reasoning.enabled is documented. Keep a toggle until model-specific effort
        // levels are documented; the schema's effort enum is shared across models.
        Record(id: "moonshotai/Kimi-K3.1-Pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Seeded
        // Kimi K3 (live on DeepInfra serverless; verified against models.dev `deepinfra`
        // and Moonshot K3 docs, 2026-07-29): 1,048,576 context / 131,072 output,
        // text+image. Reasoning efforts low/high/max (default max). Video is not claimed
        // — OpenAI-compatible message translation has no video part builder here.
        Record(id: "moonshotai/Kimi-K3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4-Pro-0813 (DeepInfra serverless, 2026-08-15): official GA of
        // V4 Pro. Exact ID from deepinfra.com/deepseek-ai/DeepSeek-V4-Pro-0813.
        // 1,048,576 context, cached-input pricing, tools. reasoning_effort
        // low/high/max (HF + DeepSeek thinking docs). Preview
        // `deepseek-ai/DeepSeek-V4-Pro` stays catalog-only.
        Record(id: "deepseek-ai/DeepSeek-V4-Pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V4-Flash-0731", displayName: "DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4.1-Flash on DeepInfra (deepinfra.com model page, hosted with the
        // 2026-09-10 origin release). Exact ID `deepseek-ai/DeepSeek-V4.1-Flash`.
        // models.dev `deepinfra`: 1,048,576 ctx / 384,000 out, text+image input,
        // cached-input pricing → promptCaching, effort band none/low/high/xhigh/max.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4.1-Flash-1214 on DeepInfra (models.dev + live /v1/openai/models, 2026-12-14):
        // 1,048,576 / 384,000, text+image, tool calling, prompt caching, none/low/high/max.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1214", displayName: "DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // Qwen4-35B-A3B on DeepInfra (models.dev + live /v1/openai/models, 2026-12-04):
        // 1,048,576 / 262,144, text+image (`.videoInput` withheld until live-probed),
        // tools, prompt caching, reasoning none/low/high/xhigh.
        Record(id: "Qwen/Qwen4-35B-A3B", displayName: "Qwen4 35B A3B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // DeepSeek-V4.1-Flash-1017 on DeepInfra (deepinfra.com/deepseek-ai/DeepSeek-V4.1-Flash-1017,
        // listed 2026-10-17): 1,048,576 ctx / 384,000 out, text+image input,
        // Function Calling + JSON + Multimodal badges, cached-input pricing ($0.03/M),
        // effort band none/low/high/max (default high).
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1017", displayName: "DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "moonshotai/Kimi-K2.7-Code", displayName: "Kimi K2.7 Code",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Qwen3.8-2.4T-A95B (DeepInfra serverless, 2026-08-13): open-weight Max-class
        // MoE. Page lists 262,144 / JSON / function / cached-input. Text-only —
        // HF, Fireworks, and OpenRouter all withhold vision on these weights
        // (cloud `qwen3.8-max` is the multimodal product). Thinking always on;
        // HF `reasoning_effort` is low/medium/xhigh (xhigh default).
        Record(id: "Qwen/Qwen3.8-2.4T-A95B", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.8-27B", displayName: "Qwen3.8 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMaxAI/MiniMax-M3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMaxAI/MiniMax-M2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Nemotron 3.5 Lightning (DeepInfra serverless, 2026-08-11). Live page
        // shows 262,144 / JSON / function / cached-input. Tweet claimed 1M —
        // use the page window, not the tweet. No DeepInfra reasoning field is
        // documented, so reasoning is not claimed here (OpenRouter toggle is a
        // different gateway).
        Record(id: "nvidia/NVIDIA-Nemotron-3.5-Lightning", displayName: "Nemotron 3.5 Lightning",
               capabilities: [.streaming, .toolCalling, .promptCaching],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // GLM-5.3-Flash (DeepInfra serverless, 2026-08-26): first native multimodal
        // GLM-5. Exact ID from deepinfra.com/zai-org/GLM-5.3-Flash + models.dev
        // `deepinfra`. 1,048,576 / 131,072, tools, cached-input, image input.
        // Official band is always-on low/high/max (docs.z.ai/guides/vlm/glm-5.3-flash);
        // `thinking.type: disabled` is rejected. Video is listed in the modality
        // table — not claimed (same policy as ox-alpha: no live frame probe).
        Record(id: "zai-org/GLM-5.3-Flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.2", displayName: "GLM-5.2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.1", displayName: "GLM-5.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.6-35B-A3B", displayName: "Qwen3.6 35B A3B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "nvidia/Nemotron-3-Nano-Omni-30B-A3B-Reasoning", displayName: "Nemotron 3 Nano Omni 30B A3B Reasoning",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .videoInput, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5", displayName: "GLM-5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.5-397B-A17B", displayName: "Qwen3.5 397B A17B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.5-122B-A10B", displayName: "Qwen3.5 122B A10B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.5-35B-A3B", displayName: "Qwen3.5 35B A3B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.5-27B", displayName: "Qwen3.5 27B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.5-9B", displayName: "Qwen3.5 9B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Catalog-only
        Record(id: "moonshotai/Kimi-K2-Instruct-0905", displayName: "Kimi K2 Instruct 0905",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/DeepSeek-V3.2", displayName: "DeepSeek V3.2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 163_840,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/DeepSeek-V4-Flash", displayName: "DeepSeek V4 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/DeepSeek-V4-Pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMaxAI/MiniMax-M2.5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_608,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-oss-120b", displayName: "GPT-OSS 120B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "zai-org/GLM-4.7", displayName: "GLM-4.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "moonshotai/Kimi-K2.5", displayName: "Kimi K2.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "zai-org/GLM-4.7-Flash", displayName: "GLM-4.7 Flash",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 202_752,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/Nemotron-3-Nano-30B-A3B", displayName: "Nemotron 3 Nano 30B A3B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-oss-20b", displayName: "GPT-OSS 20B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/NVIDIA-Nemotron-3-Super-120B-A12B", displayName: "NVIDIA Nemotron 3 Super 120B A12B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "stepfun-ai/Step-3.5-Flash", displayName: "Step 3.5 Flash",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "Qwen/Qwen3-Max", displayName: "Qwen3 Max",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 256_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "Qwen/Qwen3-Max-Thinking", displayName: "Qwen3 Max Thinking",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 256_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // DeepInfra serverless (deepinfra.com model pages, fetched 2026-09-20):
        // Nemotron 3 Ultra 550B — 262,144 ctx, Function, Multimodal, cached-input
        // pricing. Reasoning present; no published effort band → toggle.
        Record(id: "nvidia/NVIDIA-Nemotron-3-Ultra-550B-A55B", displayName: "Nemotron 3 Ultra 550B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Gemma 4 26B A4B — 262,144 ctx, text+image, Function calling; Gemma 4
        // family ships configurable thinking modes → toggle.
        Record(id: "google/gemma-4-26B-A4B-it", displayName: "Gemma 4 26B A4B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // MiMo V2.5 Pro — 1,048,576 ctx, Function calling, cached-input pricing,
        // text-only on DeepInfra (no Multimodal badge on the model page).
        Record(id: "XiaomiMiMo/MiMo-V2.5-Pro", displayName: "MiMo V2.5 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // MiMo V2.6 Flash / Pro (deepinfra.com/models, listed 2026-09-21): 1,024K
        // context, cached-input pricing, ZDR fp8. The cards describe the weights as
        // omnimodal (text/image/video/audio), but DeepInfra shows no Multimodal badge
        // and no endpoint-level video verification exists — same conservative
        // text+reasoning shape as V2.5 Pro.
        Record(id: "XiaomiMiMo/MiMo-V2.6-Flash", displayName: "MiMo V2.6 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "XiaomiMiMo/MiMo-V2.6-Pro", displayName: "MiMo V2.6 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Claude Opus 5.5 on DeepInfra (deepinfra.com/anthropic/claude-opus-5-5,
        // listed 2026-09-23): Multimodal + Function Calling + JSON badges,
        // 1,000,000 context. Anthropic's upstream band is low…max (default
        // `medium`, reasoning cannot be disabled); DeepInfra forwards
        // `reasoning_effort`, so the native band is declared here.
        Record(id: "anthropic/claude-opus-5-5", displayName: "Claude Opus 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Claude Sonnet 5.5 on DeepInfra (listed 2026-09-30, hyphenated slug like
        // the Opus 5.5 row): Multimodal + Tools + Structured Output + Reasoning
        // badges, 1,000,000 context. Adaptive thinking is mandatory upstream
        // (added to deepInfraAlwaysOnReasoningModelIDs); band low…max.
        Record(id: "anthropic/claude-sonnet-5-5", displayName: "Claude Sonnet 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Tencent Hy4 preview on DeepInfra (deepinfra.com/tencent/Hy4-preview,
        // listed 2026-09-25): text-only, 1,048,576 context, Function Calling +
        // JSON. HF card (tencent/Hy4-preview) documents `no_think` toggle and a
        // high reasoning default; the only verified wire value is `high`, so the
        // band is pinned and disable means omitting the field.
        Record(id: "tencent/Hy4-preview", displayName: "Hy4 Preview",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.high]),
               isFullySupported: true, isSeeded: false),
        // NVIDIA Nemotron 3.5 Super VL on DeepInfra (api.deepinfra.com/models/list,
        // listed 2026-10-15): 262,144 context, Function Calling + JSON + Multimodal
        // badges, cached-input pricing ($0.075/M), reasoning toggle.
        Record(id: "nvidia/NVIDIA-Nemotron-3.5-Super-VL", displayName: "NVIDIA Nemotron 3.5 Super VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // StepFun Step 5 Preview on DeepInfra (api.deepinfra.com/models/list,
        // listed 2026-10-12): 1,048,576 context, Function Calling + JSON + Multimodal
        // badges, cached-input pricing ($0.07/M), reasoning effort low/medium/high.
        Record(id: "stepfun-ai/Step-5-Preview", displayName: "Step 5 Preview",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // inclusionAI Ling 3.1 Flash on DeepInfra (api.deepinfra.com/models/list,
        // listed 2026-10-02): 262,144 context, Function Calling + JSON + Reasoning
        // badges, cached-input pricing ($0.028/M), text-only, reasoning toggle.
        Record(id: "inclusionAI/Ling-3.1-flash", displayName: "Ling 3.1 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Catalog-only — `nvidia/Nemotron-3-Diarization` is an audio→text
        // diarization endpoint, not a chat model (blocked-adapter: no ASR
        // request surface exists).
        Record(id: "nvidia/Nemotron-3-Diarization", displayName: "Nemotron 3 Diarization",
               capabilities: [.audio],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
    ]

    // MARK: Together AI

    static let togetherRecords: [Record] = [
        // docs.together.ai serverless models and reasoning pages, 2026-12-22.
        Record(id: "tencent/Hy4", displayName: "Hy4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Together doesn't say how to control Ripple's reasoning.
        Record(id: "ricursive-ai/Ripple-65B-Preview", displayName: "Ripple 65B Preview",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 131_072,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // StepFun Step 5 (docs.together.ai/docs/serverless/models + changelog, 2026-12-02):
        // 1,048,576 context, NVFP4, text + image input, function calling, reasoning.
        // Max output and effort ladder are unpublished on Together's table -> conservative nil / toggle.
        Record(id: "stepfun-ai/Step-5", displayName: "Step 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Official serverless/models table (2026-11-05). Output limit and exact
        // K3.1 reasoning controls are not published; the K3 guide is not a K3.1 spec.
        Record(id: "moonshotai/Kimi-K3.1-Pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Thinking Machines Inkling 2 Small (docs.together.ai/docs/serverless-models,
        // verified 2026-11-13): 1,048,576 context, native image input ("Vision" tag),
        // function calling, cached-input pricing → promptCaching, variable reasoning
        // effort (low/medium/high, default high). Max output is unpublished -> unset.
        Record(id: "thinkingmachines/Inkling-2-Small", displayName: "Inkling 2 Small",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Elorian Labs Glimpse 1.0 (docs.together.ai/docs/serverless-models, Nov 10):
        // 262,144 context, text+image, function calling, JSON, cached input ($0.06/M).
        Record(id: "elorian-labs/glimpse-1.0", displayName: "Glimpse 1.0",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Seeded
        // Kimi K3 (Together serverless day-0; verified against together.ai/models/kimi-k3
        // and models.dev `togetherai`, 2026-07-29): 1,048,576 context / 131,072 output,
        // text+image (models.dev also lists video — not claimed: message translator has no
        // video part builder). Reasoning efforts low/high/max with top-level
        // `reasoning_effort`; default max. Cached-input pricing → promptCaching.
        Record(id: "moonshotai/Kimi-K3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // Together's November 17 serverless release documents reasoning but
        // does not list exact effort values or a maximum output length.
        Record(id: "Qwen/Qwen4-Max", displayName: "Qwen4 Max",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "moonshotai/Kimi-K2.5", displayName: "Kimi K2.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        // Thinking Machines Inkling (live on Together serverless since 2026-07-15;
        // verified against docs.together.ai serverless-models and the model page,
        // 2026-07-18): 524,288 context on Together's deployment (1M is model-level),
        // text+image+audio input, cached-input pricing. Reasoning uses Together's
        // low/medium/high effort (TML documents the same named presets; the model
        // card default is "high") and has no true off switch, so the ID joins the
        // resolver's togetherAlwaysOnReasoningModelIDs. Max output is unpublished.
        Record(id: "thinkingmachines/Inkling", displayName: "Inkling",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "moonshotai/Kimi-K2.7-Code", displayName: "Kimi K2.7 Code",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "meta/muse-spark-1.2", displayName: "Muse Spark 1.2",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.8-Flash", displayName: "Qwen3.8 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // GLM-5.3-Flash (Together serverless, 2026-08-26). Exact ID from the live
        // Together model list (`zai-org/GLM-5.3-Flash`). Official Z.ai spec is 1M /
        // 131K, image input, always-on low/high/max (docs.z.ai/guides/vlm/glm-5.3-flash).
        // Video is not claimed. Cached-input pricing is unpublished on Together, so
        // promptCaching is withheld.
        Record(id: "zai-org/GLM-5.3-Flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.2", displayName: "GLM-5.2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5", displayName: "GLM-5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V3.1", displayName: "DeepSeek V3.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4-Pro-0813 (Together serverless, 2026-08-16): official GA.
        // Endpoint + 1.05M window + cached-input + low/high/max effort from
        // together.ai/models/deepseek-v4-pro-0813. Thinking default on; non-thinking
        // is available, so this ID is not on the always-on list.
        Record(id: "deepseek-ai/DeepSeek-V4-Pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4-Flash-0731 (Together serverless): official Flash GA.
        // together.ai/models/deepseek-v4-flash-0731 + serverless table.
        Record(id: "deepseek-ai/DeepSeek-V4-Flash-0731", displayName: "DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4.1-Flash (Together serverless table, origin release
        // 2026-09-10): exact ID `deepseek-ai/DeepSeek-V4.1-Flash`. models.dev
        // `togetherai`: 1,048,576 / 384,000, text+image input, tools,
        // cached-input → promptCaching. Reasoning options are effort-only
        // (low/high/max, no toggle) → always-on, like the V4 GA family.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4.1-Flash-1017 (docs.together.ai/docs/serverless/models, added
        // 2026-10-18): exact ID `deepseek-ai/DeepSeek-V4.1-Flash-1017`. 1,000,000
        // context on Together's serverless table / 384,000 output, text+image input,
        // function calling + structured outputs, cached-input ($0.006/M) →
        // promptCaching. Same always-on low/high/max effort band (default high).
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1017", displayName: "DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4.1-Flash-1017-fast (docs.together.ai/docs/changelog, 2026-11-23):
        // High-throughput FP8 variant of DeepSeek-V4.1-Flash-1017 with the same
        // weights, 1,000,000 context, function calling, structured outputs, and
        // always-on low/high/max reasoning band.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1017-fast", displayName: "DeepSeek V4.1 Flash 1017 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // DeepSeek-V4.1-Flash-1214 family on Together (models.dev `togetherai`, 2026-12-14):
        // 1,048,576 / 384,000, text+image, tools, prompt caching, always-on low/high/max.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1214", displayName: "DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1214-fast", displayName: "DeepSeek V4.1 Flash 1214 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1214-spot", displayName: "DeepSeek V4.1 Flash 1214 Spot",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // DeepSeek-V4.1-Flash-1017-spot (docs.together.ai/docs/changelog, 2026-12-09):
        // Serverless NVFP4 spot tier, 1,000,000 context, function calling, structured
        // outputs, cached-input ($0.004/M) -> promptCaching, same low/high/max band.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1017-spot", displayName: "DeepSeek V4.1 Flash 1017 Spot",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-oss-120b", displayName: "GPT-OSS 120B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Qwen3.8-2.4T-A95B (Together serverless, 2026-08-14). Endpoint from
        // together.ai/models/qwen3-8-max. Together's own spec is 256K / 128K
        // (not OpenRouter's 1M). Text-only on these weights. Thinking is
        // always-on; Together documents low/high/xhigh (xhigh default) — not
        // the HF/Modal low/medium/xhigh band.
        Record(id: "Qwen/Qwen3.8-2.4T-A95B", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 256_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.8-27B", displayName: "Qwen3.8 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMaxAI/MiniMax-M3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // MiniMax M3.1 Flash (Together serverless-models + changelog, added 2026-10-22):
        // 1,048,576 context / 512,000 max output; Function calling: Yes, Structured
        // outputs: Yes, cached input $0.015/1M; multimodal image input; always-on
        // reasoning with `low|medium|high|xhigh|max` (default `max`).
        Record(id: "MiniMaxAI/MiniMax-M3.1-Flash", displayName: "MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMaxAI/MiniMax-M2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "nvidia/Nemotron-3.5-Lightning", displayName: "Nemotron 3.5 Lightning",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        // Reflection Beam 1.0 501B A23B (docs.together.ai/docs/serverless-models +
        // models.dev `togetherai`, added 2026-10-15): 1,048,576 / 131,072,
        // text-only, function calling, cached-input pricing ($0.26/M), always-on
        // reasoning effort low..max (default high).
        Record(id: "reflection/Beam-1.0-501B-A23B", displayName: "Beam 1.0 501B A23B",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // Meta Muse Spark Open 816B A42B (docs.together.ai/docs/serverless-models +
        // models.dev `togetherai`, added 2026-10-15): 1,048,576 / 131,072,
        // text+image input (`.videoInput` withheld — Together message translator
        // has no video part builder), function calling, cached-input pricing
        // ($0.45/M), always-on reasoning effort low..xhigh (default xhigh).
        Record(id: "meta-models/Muse-Spark-Open-816B-A42B", displayName: "Muse Spark Open",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        // NVIDIA Nemotron 3.5 Super VL (docs.together.ai/docs/serverless-models +
        // models.dev `togetherai`, added 2026-10-15): 262,144 / 262,144,
        // text+image input, function calling, cached-input pricing ($0.075/M),
        // reasoning toggle.
        Record(id: "nvidia/NVIDIA-Nemotron-3.5-Super-VL", displayName: "Nemotron 3.5 Super VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.5-397B-A17B", displayName: "Qwen3.5 397B A17B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3-235B-A22B-Instruct-2507-tput", displayName: "Qwen3 235B A22B Instruct 2507",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3-Coder-Next-FP8", displayName: "Qwen3 Coder Next",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Catalog-only
        // Preview V4 Pro ID kept so persisted chats still resolve. Together's
        // 0813 GA is the seeded replacement.
        Record(id: "deepseek-ai/DeepSeek-V4-Pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMaxAI/MiniMax-M2.5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 228_700,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "Qwen/Qwen3-Coder-480B-A35B-Instruct-FP8", displayName: "Qwen3 Coder 480B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 256_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "Qwen/Qwen3.5-9B", displayName: "Qwen3.5 9B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Together serverless table (docs.together.ai/docs/serverless-models,
        // 2026-08-28): 1,000,000 context. Tools/reasoning/max-output unpublished
        // on that table → conservative chat surface only.
        Record(id: "Qwen/Qwen3.6-Plus", displayName: "Qwen3.6 Plus",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "Qwen/Qwen3.7-Plus", displayName: "Qwen3.7 Plus",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Together serverless table: 524,288 context. Do not copy Inkling's
        // vision/audio/always-on band onto this smaller slug.
        // Removed from serverless 2026-09-15 (changelog) — dedicated endpoints
        // only. Kept catalog-only for persisted chats.
        Record(id: "thinkingmachines/Inkling-Small", displayName: "Inkling Small",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 524_288,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "zai-org/GLM-4.7", displayName: "GLM-4.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "zai-org/GLM-4.5-Air-FP8", displayName: "GLM 4.5 Air",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Removed from Together serverless 2026-09-15 (changelog) — dedicated
        // endpoints only. Kept catalog-only for persisted chats.
        Record(id: "openai/gpt-oss-20b", displayName: "GPT-OSS 20B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "Qwen/Qwen3-Next-80B-A3B-Instruct", displayName: "Qwen3 Next 80B A3B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "meta-llama/Llama-4-Maverick-17B-128E-Instruct-FP8", displayName: "Llama 4 Maverick",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_048_576,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Together Videos API (POST /v2/videos). Exact IDs from serverless catalog
        // + docs.together.ai Seedance quickstarts / model pages.
        Record(id: "ByteDance/Seedance-2.0", displayName: "Seedance 2.0",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "ByteDance/Seedance-2.5", displayName: "Seedance 2.5",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Tev1-4B-Experimental (Together serverless changelog 2026-09-23):
        // Together's own experimental 4B. Serverless table publishes 32,768
        // context and marks function calling / structured output "-", so only
        // streaming is claimed. Max output unpublished.
        Record(id: "together/Tev1-4B-experimental", displayName: "Tev1 4B Experimental",
               capabilities: [.streaming],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Muse Glimmer 30B (Together serverless table, fetched 2026-09-27):
        // Meta's image-capable reasoning model, 131,072 context. The table marks
        // function calling "-", so no .toolCalling. Reasoning effort levels are
        // documented by Meta but unverified over Together's chat-completions
        // surface — capability is claimed, no effort config is exposed.
        Record(id: "meta-models/Muse-Glimmer-30B", displayName: "Muse Glimmer 30B",
               capabilities: [.streaming, .vision, .reasoning],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: xAI

    // Verified against docs.x.ai/developers/models + grok-4-7 (2026-09-21):
    // Chat contexts are 500k (4.7 / 4.6 / 4.5), 1M (4.3 / 4.20 /
    // multi-agent), 256k (build). Multi-agent: built-in tools only (no client
    // function tools), effort = agent count. grok-4.6 reasoning is always-on
    // low/medium/high/xhigh (default high); grok-4.5 is the same band minus
    // xhigh. code_interpreter is documented in tools overview examples for
    // both. presence/frequency/stop rejected on reasoning. Imagine: pro is an
    // alias of quality; video-1.5 is image→video only (1080p supported).
    // Retired 4.1/* slugs still resolve (redirect to 4.3) but are catalog-only,
    // not seeded.
    static let xAIRecords: [Record] = [
        // Grok 4.7 (docs.x.ai/developers/grok-4-7, launched 2026-09-21).
        // 500k context, no published text output cap. Modalities are text and
        // image in, text out — native PDF and code execution are not on the
        // model page, so they are not claimed. Reasoning is low/medium/high
        // (default high) or xhigh, and cannot be disabled. Responses and Chat
        // Completions. The fast variant is Cursor/Grok Build only.
        Record(id: "grok-4.7", displayName: "Grok 4.7",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-4.6", displayName: "Grok 4.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-4.5", displayName: "Grok 4.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-4.3", displayName: "Grok 4.3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-4.20", displayName: "Grok 4.20",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-4.20-0309-non-reasoning", displayName: "Grok 4.20 (Non-Reasoning)",
               capabilities: [.streaming, .toolCalling, .vision, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-4.20-multi-agent", displayName: "Grok 4.20 Multi-Agent",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: true),
        // Reasoning is always-on and non-configurable for Build (no effort control).
        Record(id: "grok-build-0.1", displayName: "Grok Build 0.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 256_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Grok Imagine Image 2.0 (verified 2026-08-27):
        // https://docs.x.ai/developers/models/grok-imagine-image-2.0.md
        // https://docs.x.ai/developers/model-capabilities/images/generation.md
        // Flagship Imagine image model. `/v1/images/generations` + `/images/edits`.
        // n=1–10, aspect_ratio (incl. auto), resolution 1k/2k, quality low|medium
        // (default medium; only this ID accepts `quality`). Context window is
        // unpublished on the model page; catalog keeps the same 32,768 placeholder
        // as other Imagine Image IDs.
        Record(id: "grok-imagine-image-2.0", displayName: "Grok Imagine Image 2.0",
               capabilities: [.imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-imagine-image", displayName: "Grok Imagine Image",
               capabilities: [.imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-imagine-image-quality", displayName: "Grok Imagine Image Quality",
               capabilities: [.imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-imagine-video", displayName: "Grok Imagine Video",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "grok-imagine-video-1.5", displayName: "Grok Imagine Video 1.5",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Grok Imagine Video 1.5 Lite (docs.x.ai/developers/models/
        // grok-imagine-video-1.5-lite, released ~2026-09-30): the light tier of
        // the 1.5 video family, $0.020/s. Docs list text,image → video, but so do
        // the 1.5 siblings whose live API rejects text-to-video — the Lite row is
        // kept in the image-required set until a live probe proves t2v.
        Record(id: "grok-imagine-video-1.5-lite", displayName: "Grok Imagine Video 1.5 Lite",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Catalog-only (aliases / snapshots / retired discovery IDs)
        Record(id: "grok-4.20-multi-agent-0309", displayName: "Grok 4.20 Multi-Agent 0309",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-4.20-0309-reasoning", displayName: "Grok 4.20 0309 (Reasoning)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-imagine-image-pro", displayName: "Grok Imagine Image Pro",
               capabilities: [.imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-2-image-1212", displayName: "Grok 2 Image",
               capabilities: [.imageGeneration],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-imagine-video-1.5-preview", displayName: "Grok Imagine Video 1.5 (Preview)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-imagine-video-1.5-2026-05-30", displayName: "Grok Imagine Video 1.5 (2026-05-30)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Retired 2026-05-15 (still resolve via redirect to grok-4.3 / quality / build).
        Record(id: "grok-4-1-fast", displayName: "Grok 4.1 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-4-1", displayName: "Grok 4.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-4-1-fast-non-reasoning", displayName: "Grok 4.1 Fast (Non-Reasoning)",
               capabilities: [.streaming, .toolCalling, .vision, .promptCaching, .nativePDF],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "grok-4-1-fast-reasoning", displayName: "Grok 4.1 Fast (Reasoning)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // `grok-voice-transcribe-2.0` (docs.x.ai release notes, 2026-09) is
        // deliberately NOT cataloged: it is a speech-to-text ID and Jin's xAI
        // adapter has no STT request surface (blocked-adapter).
    ]

    // MARK: DeepSeek

    // Official Models & Pricing + news260910 (2026-09-10):
    // https://api-docs.deepseek.com/quick_start/pricing
    // https://api-docs.deepseek.com/news/news260910
    // DeepSeek-V4.1-Flash ships as the new primary ID `deepseek-flash`. 1M context /
    // 384K max output, native multimodal (image+text input → text), thinking on by
    // default with thinking.type=disabled for non-thinking mode, reasoning_effort
    // low/high/max (default high), cached-input pricing → promptCaching.
    // Per DeepSeek's notice, `deepseek-v4-flash` and `deepseek-v4-flash-vision-exp`
    // are retired IDs that now route to V4.1-Flash, and `deepseek-v4-pro` follows on
    // 2026-09-14 — records stay for persisted chats.
    // deepseek-chat / deepseek-reasoner are aliases of V4 Flash non/thinking modes and are
    // deprecated 2026-07-24 15:59 UTC — keep catalog-only for persisted chats.
    static let deepSeekRecords: [Record] = [
        Record(id: "deepseek-flash", displayName: "DeepSeek Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-v4-flash", displayName: "DeepSeek V4 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-v4-flash-0731", displayName: "DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Official Models & Pricing + Vision guide (2026-08-27):
        // https://api-docs.deepseek.com/quick_start/pricing
        // https://api-docs.deepseek.com/guides/vision
        // Experimental vision ID. 1M context / 384K max output, thinking default
        // high with low/high/max (same table as V4 Flash/Pro). Images only on user
        // messages (JPEG/PNG/GIF/WebP). Not seeded.
        Record(id: "deepseek-v4-flash-vision-exp", displayName: "DeepSeek V4 Flash Vision (Exp)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-v4-pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-v4-pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Legacy aliases (deprecated 2026-07-24)
        Record(id: "deepseek-chat", displayName: "DeepSeek Chat (Legacy)",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-reasoner", displayName: "DeepSeek Reasoner (Legacy)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-v3.2-exp", displayName: "DeepSeek V3.2 Exp",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: Zhipu Coding Plan

    static let zhipuCodingPlanRecords: [Record] = [
        // GLM-5.3 is live on the Coding Plan for all tiers (docs.z.ai/devpack/latest-model,
        // 2026-08-14; docs.bigmodel.cn/cn/guide/models/text/glm-5.3). Same two-ID scheme as
        // 5.2: plain `glm-5.3` is the standard 200K window, `glm-5.3[1m]` opts into the
        // full 1,000,000-token context. Official max output is 128K (131,072). Thinking
        // cannot be disabled; `reasoning_effort` is low/high/max (default max).
        Record(id: "glm-5.3[1m]", displayName: "GLM-5.3 (1M)",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "glm-5.3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 200_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // GLM-5.3-Flash (docs.z.ai/guides/vlm/glm-5.3-flash, 2026-08-26): first native
        // multimodal GLM-5, fully on the Coding Plan. Single ID `glm-5.3-flash` with a
        // 1M window (no `[1m]` twin). Text params match GLM-5.3: always-on thinking
        // (`thinking.type` only `enabled`), reasoning_effort low/high/max default max,
        // 131,072 max output, context caching. Image input is documented; video/PDF
        // are listed but not claimed (adapter text-fallbacks files; ox-alpha live
        // probe rejected every video shape). Seeded after glm-5.3 so the first-launch
        // default stays `glm-5.3[1m]`.
        Record(id: "glm-5.3-flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // GLM-5.4 (docs.z.ai/guides/llm/glm-5.4, z.ai/blog/glm-5.4, 2026-11-23):
        // Live on all GLM Coding Plan tiers (1M context, 128K / 131,072 max output,
        // text+image input, function calling, structured output, context caching,
        // reasoning effort low/high/max default max). Video/file input omitted
        // conservatively until live-probed on the coding-plan endpoint.
        Record(id: "glm-5.4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // Z.ai exposes GLM-5.2 via a two-ID scheme: plain `glm-5.2` runs the standard
        // 200K window, and `glm-5.2[1m]` opts into the full 1,000,000-token context.
        // Both take `reasoning_effort` (high/max). https://docs.z.ai/devpack/latest-model
        Record(id: "glm-5.2[1m]", displayName: "GLM-5.2 (1M)",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "glm-5.2", displayName: "GLM-5.2",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 200_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "glm-5", displayName: "GLM-5",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 200_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "glm-4.7", displayName: "GLM-4.7",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 200_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
    ]

    // MARK: MiniMax

    static let minimaxRecords: [Record] = [
        Record(id: "MiniMax-M3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        // MiniMax-M4 (platform.minimax.io/docs/guides/text-models-matrix,
        // released 2026-12-03): 1,000,000 context / 262,144 max output, native text+image
        // (`.videoInput` withheld until live-probed), tool calling, always-on adaptive thinking
        // (`reasoning_effort` low/medium/high/xhigh/max, default max).
        Record(id: "MiniMax-M4", displayName: "MiniMax M4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // MiniMax-M4-Highspeed (released 2026-12-14, same text-models-matrix specs).
        Record(id: "MiniMax-M4-Highspeed", displayName: "MiniMax M4 Highspeed",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Third-party DeepSeek-Flash hosted by MiniMax (text-models-matrix, 2026-12-14):
        // 1M / 393,216 (384K), text+image, toggleable reasoning low/high/max (default high).
        Record(id: "DeepSeek-Flash", displayName: "DeepSeek Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 393_216,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // MiniMax-M3.1-Flash GA (platform.minimax.io/docs/release-notes/models.md +
        // guides/text-generation.md + api-reference/text-openai-api.md, released
        // 2026-10-19): now available on both Pay-as-you-go (`minimax`) and Token Plan
        // (`minimaxCodingPlan`). 1,000,000 context / 524,288 max output, text + image
        // input (`.videoInput` withheld until live-probed), tool calling, and
        // always-on thinking (`thinking.type = "adaptive"` only; `reasoning_effort`
        // low/medium/high/xhigh/max, default max).
        Record(id: "MiniMax-M3.1-Flash", displayName: "MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.7-highspeed", displayName: "MiniMax M2.7 Highspeed",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2.5-highspeed", displayName: "MiniMax M2.5 Highspeed",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2.1", displayName: "MiniMax M2.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2.1-highspeed", displayName: "MiniMax M2.1 Highspeed",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2", displayName: "MiniMax M2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: MiniMax Coding Plan

    // The Token Plan uses MiniMax's unified OpenAI-compatible /v1 endpoint, where reasoning
    // is an enum toggle (thinking.type = disabled|adaptive), not an Anthropic thinking budget.
    static let minimaxCodingPlanRecords: [Record] = [
        Record(id: "MiniMax-M3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        // MiniMax-M4 on MiniMax Token Plan (platform.minimax.io/docs/guides/text-models-matrix,
        // released 2026-12-03): 1,000,000 context / 262,144 max output, native text+image
        // (`.videoInput` withheld until live-probed), tool calling, always-on adaptive thinking
        // (`reasoning_effort` / `output_config.effort` low/medium/high/xhigh/max, default max).
        Record(id: "MiniMax-M4", displayName: "MiniMax M4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // Third-party DeepSeek-Flash on MiniMax Token Plan (2026-12-14).
        Record(id: "DeepSeek-Flash", displayName: "DeepSeek Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 393_216,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // MiniMax-M3.1-Flash GA (platform.minimax.io/docs/release-notes/models.md +
        // coding-plan/intro.md, released 2026-10-19): GA replacement for
        // `MiniMax-M3.1-Flash-Preview` (which continues to resolve to `MiniMax-M3.1-Flash`).
        // 1,000,000 context / 524,288 max output, text + image input, tool calling,
        // always-on thinking (`thinking.type = "adaptive"` only; `reasoning_effort`
        // low/medium/high/xhigh/max, default max).
        Record(id: "MiniMax-M3.1-Flash", displayName: "MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // MiniMax-M3.1-Flash-Preview (platform.minimax.io text-generation + text-chat-openai
        // OpenAPI, announced 2026-09-27): "available only through Token Plan and MiniMax
        // Code for now", so it lives on this provider only. 1,000,000 context; 128K
        // recommended / 524,288 maximum `max_completion_tokens`; text+image+video input
        // (`image_url` accepts URL or Base64 data URLs up to 10 MB) — `.vision` is claimed,
        // `.videoInput` is not (needs a live known-answer probe; base64 video also wants
        // `video/mov`). Unlike M3's `thinking` toggle, it ALWAYS thinks: `disabled` and
        // effort `none` return HTTP 400, `thinking.type` only accepts `adaptive`, and depth
        // is `reasoning_effort` low/medium/high/xhigh/max with `max` as the default —
        // handled in OpenAICompatibleReasoningSupport. Seeded but not the default
        // (M3 stays first). Prompt caching / web search / code execution are undocumented
        // for this ID, so none are claimed.
        Record(id: "MiniMax-M3.1-Flash-Preview", displayName: "MiniMax M3.1 Flash Preview",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.7-highspeed", displayName: "MiniMax M2.7 Highspeed",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2.5-highspeed", displayName: "MiniMax M2.5 Highspeed",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2.1", displayName: "MiniMax M2.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2.1-highspeed", displayName: "MiniMax M2.1 Highspeed",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "MiniMax-M2", displayName: "MiniMax M2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: Fireworks

    static let fireworksRecords: [Record] = [
        // Fireworks model pages and serverless modes, 2026-12-26. GLM always reasons; Hy4.1 Flash is
        // on/off only.
        Record(id: "accounts/fireworks/models/glm-5p4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/glm-5p3-flash-ultrafast", displayName: "GLM-5.3-Flash Ultra-fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/hy4p1-flash", displayName: "Hy4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 524_288,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Fireworks model library and serverless modes, 2026-12-22. Neither model's default
        // effort is published.
        Record(id: "accounts/fireworks/models/qwen4-max", displayName: "Qwen4 Max",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/qwen4-max-spot", displayName: "Qwen4 Max (Spot)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // Built on GLM-5.3 Flash; its page lists function calling as not supported.
        // The `-us` ID is the older name for the same model.
        Record(id: "accounts/fireworks/models/ultramarine-1-flash", displayName: "Ultramarine 1 Flash",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/ultramarine-1-flash-us", displayName: "Ultramarine 1 Flash (US)",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Fireworks serverless additions (2026-11-20 through 2026-11-25):
        // Hy4 Flash (fireworks.ai/models/fireworks/hy4-flash, 524K context, image, tools).
        Record(id: "accounts/fireworks/models/hy4-flash", displayName: "Hy4 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Inkling 2 Mini & Small (fireworks.ai/models/fireworks/inkling-2-{mini,small},
        // 1,040k context, image, function calling, serverless).
        Record(id: "accounts/fireworks/models/inkling-2-mini", displayName: "Inkling 2 Mini",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/inkling-2-small", displayName: "Inkling 2 Small",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Nov 25 serverless router modes (docs.fireworks.ai/serverless/serverless-modes).
        Record(id: "accounts/fireworks/routers/kimi-k3p1-pro-ultrafast", displayName: "Kimi K3.1 Pro Ultra-fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/glm-5p3-flex", displayName: "GLM-5.3 (Flex)",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/glm-5p3-flash-flex", displayName: "GLM-5.3-Flash (Flex)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Nov 3 Ultra-fast preview route (official serverless-modes + model library).
        // Same DeepSeek V4.1 Flash 1017 model. Host contextLength is 1,048,576;
        // no route-specific output cap is published. Priority tier is unavailable.
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1017-ultrafast", displayName: "DeepSeek V4.1 Flash 1017 Ultra-fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort,
                                                     supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // `firerouter/opus` (fireworks.ai/models/fireworks/firerouter-opus, created
        // 2026-09-28) is deliberately omitted: it is a FireConnect router that fans
        // out to Claude Opus 5.5 + open models under BYOK Claude-plan auth, not a
        // standard serverless chat model Jin's adapter can address.
        // Seeded
        // Kimi K3 (Fireworks serverless; verified against fireworks.ai/models/fireworks/kimi-k3
        // and models.dev `fireworks-ai`, 2026-07-29): 1,048,576 context / 131,072 output,
        // text+image. Reasoning: toggle + effort low/medium/high/max via top-level
        // `reasoning_effort`. Seed the accounts/ path (canonical serverless ID) plus the
        // short fireworks/ alias used elsewhere in this catalog.
        Record(id: "accounts/fireworks/models/kimi-k3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/kimi-k3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/kimi-k3-fast", displayName: "Kimi K3 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        // Kimi K3.1 Pro (Fireworks model library, verified 2026-11-13):
        // `accounts/fireworks/models/kimi-k3p1-pro`, created 2026-11-02 on the
        // library card. 1M-class context (card: "1040k tokens"), text+image
        // input, function calling, cached-input pricing ($0.20/M) → promptCaching.
        // Moonshot's K3.1 Pro publishes a thinking-only low/high/max effort
        // ladder (same weights as the OpenCode Go / OpenRouter copies); max
        // output mirrors those catalog entries at 131,072.
        Record(id: "accounts/fireworks/models/kimi-k3p1-pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max, supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/kimi-k3p1-pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max, supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/kimi-k2p6", displayName: "Kimi K2.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_100,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/qwen3p6-plus", displayName: "Qwen3.6 Plus",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: true),
        // DeepSeek-V4-Pro-0813 (Fireworks serverless, 2026-08-13). Canonical path
        // from fireworks.ai/models/deepseek-ai/deepseek-v4-pro-0813: 1040k context,
        // tools, cached-input. Preview `deepseek-v4-pro` stays catalog-only.
        Record(id: "accounts/fireworks/models/deepseek-v4-pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Qwen3.8-2.4T-A95B (Fireworks serverless, 2026-08-12). Path
        // accounts/fireworks/models/qwen3p8-2p4t-a95b; tweet URL alias is
        // fireworks/qwen3p8-max. 262k, tools, no image, cached-input. Effort
        // band inherited from the same HF weights (low/medium/xhigh) — Fireworks
        // page does not list effort values.
        Record(id: "accounts/fireworks/models/qwen3p8-2p4t-a95b", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        // Qwen3.8 Flash Next (Fireworks serverless, 2026-08-30). FP8 and NVFP4 quantizations.
        // 262,144 context, 32,768 max output, text+vision, reasoning via reasoning_effort.
        Record(id: "accounts/fireworks/models/qwen3p8-flash-next-fp8", displayName: "Qwen3.8 Flash Next FP8",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/qwen3p8-flash-next-fp8", displayName: "Qwen3.8 Flash Next FP8",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/qwen3p8-flash-next-nvfp4", displayName: "Qwen3.8 Flash Next NVFP4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/qwen3p8-flash-next-nvfp4", displayName: "Qwen3.8 Flash Next NVFP4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/deepseek-v4-pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_600,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/deepseek-v3p2", displayName: "DeepSeek V3.2",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 163_800,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/kimi-k2-instruct-0905", displayName: "Kimi K2 Instruct 0905",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_100,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/glm-5", displayName: "GLM-5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_800,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/minimax-m2p5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_600,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/minimax-m2p7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_608,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "accounts/fireworks/models/glm-5p3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/glm-5p3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/glm-5p3-fast", displayName: "GLM-5.3 Fast",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        // GLM-5.3-Flash (Fireworks serverless, fireworks.ai/models/fireworks/glm-5p3-flash,
        // created 2026-08-26). Exact IDs `accounts/fireworks/models/glm-5p3-flash`
        // (seeded, same accounts/ prefix as glm-5p3) and `fireworks/glm-5p3-flash`
        // (catalog-only short alias). Fireworks model page: 1040k context, tools,
        // image input, serverless, cached-input pricing. Max output is unpublished
        // on Fireworks; use the official 131,072 from docs.z.ai/guides/vlm/glm-5.3-flash.
        // Always-on low/high/max (thinking.type disabled is rejected). Video is
        // listed on Z.ai's modality table — not claimed (no live frame probe).
        Record(id: "accounts/fireworks/models/glm-5p3-flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/glm-5p3-flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/deepseek-v4-flash-0731", displayName: "DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/deepseek-v4-flash-0731", displayName: "DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4.1 Flash (fireworks.ai/models → accounts/fireworks/models/
        // deepseek-v4p1-flash, hosted with the 2026-09-10 origin release). Serverless,
        // text+image input, function calling, cached-input pricing → promptCaching.
        // Fireworks publishes "1040k" context; effort band matches the V4 GA family
        // (low/high/max) via the shared GA set in ModelCapabilityRegistry.
        Record(id: "accounts/fireworks/models/deepseek-v4p1-flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/deepseek-v4p1-flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4.1 Flash 1214 & routers (models.dev `fireworks-ai`, 2026-12-14):
        // 1,048,576 / 384,000, text+image, tool calling, prompt caching, toggleable low/high/max.
        Record(id: "accounts/fireworks/models/deepseek-v4p1-flash-1214", displayName: "DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1214-us", displayName: "DeepSeek V4.1 Flash 1214 (US Router)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1214-us-spot", displayName: "DeepSeek V4.1 Flash 1214 Spot (US)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1214-spot", displayName: "DeepSeek V4.1 Flash 1214 Spot",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1214-ultrafast", displayName: "DeepSeek V4.1 Flash 1214 Ultra-fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1214-flex", displayName: "DeepSeek V4.1 Flash 1214 Flex",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1214-flex-spot", displayName: "DeepSeek V4.1 Flash 1214 Flex Spot",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // MiniMax-M4 on Fireworks (models.dev `fireworks-ai`, 2026-12-03):
        // 1,048,576 / 262,144, text+image, tool calling, always-on low..max (default max).
        Record(id: "accounts/fireworks/models/minimax-m4", displayName: "MiniMax M4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4.1 Flash 1017 (fireworks.ai/models/fireworks/deepseek-v4p1-flash-1017,
        // added 2026-10-17): 1,040,000 context / 384,000 output, serverless, image input,
        // cached-input pricing ($0.006/M). Note: Fireworks model page explicitly states
        // "Function Calling: Not supported" on this snapshot — .toolCalling is withheld.
        Record(id: "accounts/fireworks/models/deepseek-v4p1-flash-1017", displayName: "DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/deepseek-v4p1-flash-1017", displayName: "DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // US-region traffic router for DeepSeek V4.1 Flash 1017 (Fireworks changelog
        // 2026-10-19: `accounts/fireworks/routers/deepseek-v4p1-flash-1017-us`).
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1017-us", displayName: "DeepSeek V4.1 Flash 1017 (US Router)",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/deepseek-v4p1-flash-1017-us", displayName: "DeepSeek V4.1 Flash 1017 (US Router)",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Spot router for DeepSeek V4.1 Flash 1017 (models.dev `fireworks-ai`,
        // added 2026-10-17): `accounts/fireworks/routers/deepseek-v4p1-flash-1017-spot`,
        // 1,000,000 context / 384,000 max output, text+image, function calling (`tool_call: true`),
        // cached-input pricing ($0.0042/M), toggleable reasoning with low/high/max effort.
        Record(id: "accounts/fireworks/routers/deepseek-v4p1-flash-1017-spot", displayName: "DeepSeek V4.1 Flash 1017 Spot",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/deepseek-v4p1-flash-1017-spot", displayName: "DeepSeek V4.1 Flash 1017 Spot",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Muse Spark Open (fireworks.ai/models/fireworks/muse-spark-open, added 2026-10-16):
        // Meta's open-weights 816B-A42B multimodal reasoning MoE. 1,048,576 context /
        // 131,072 output, serverless, function calling, image input, cached-input pricing.
        // Always-on reasoning with low..xhigh effort (default xhigh).
        Record(id: "accounts/fireworks/models/muse-spark-open", displayName: "Muse Spark Open",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/muse-spark-open", displayName: "Muse Spark Open",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // DeepSeek Flash Latest (Fireworks router alias, models.dev `fireworks-ai`
        // release 2026-09-10): `accounts/fireworks/routers/deepseek-flash-latest`
        // resolves upstream to the current V4.1 Flash snapshot. Router listing:
        // 1,000,000 / 384,000, text+image, tools, cached-input, effort
        // low/high/max (toggleable, unlike the always-on Go copies).
        // NOTE: fireworksCanonicalModelID only strips `accounts/fireworks/models/`
        // — routers/* IDs are matched literally in the capability sets.
        Record(id: "accounts/fireworks/routers/deepseek-flash-latest", displayName: "DeepSeek Flash (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/deepseek-flash-latest", displayName: "DeepSeek Flash (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/minimax-m3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/minimax-m3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // MiniMax M3.1 Flash (fireworks.ai/models/fireworks/minimax-m3p1-flash +
        // changelog 2026-10-19): 1040k context / 512,000 max output; Serverless:
        // Supported, Function Calling: Supported, Image Input: Supported, Cached
        // input $0.015/1M; always-on reasoning with effort `low..max` (default `max`).
        Record(id: "accounts/fireworks/models/minimax-m3p1-flash", displayName: "MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/minimax-m3p1-flash", displayName: "MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/kimi-k2p7-code", displayName: "Kimi K2.7 Code",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/kimi-k2p7-code", displayName: "Kimi K2.7 Code",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/routers/kimi-k2p7-code-fast", displayName: "Kimi K2.7 Code Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/qwen3p8-27b", displayName: "Qwen3.8 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/qwen3p8-27b", displayName: "Qwen3.8 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/nemotron-3-5-lightning", displayName: "Nemotron 3.5 Lightning",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/nemotron-3-5-lightning", displayName: "Nemotron 3.5 Lightning",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/nemotron-3-ultra-nvfp4", displayName: "Nemotron 3 Ultra NVFP4",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/glm-5p2", displayName: "GLM-5.2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_040_384,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "fireworks/glm-5p1", displayName: "GLM-5.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Catalog-only
        Record(id: "fireworks/kimi-k2p5", displayName: "Kimi K2.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_100,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/qwen3-235b-a22b", displayName: "Qwen3 235B A22B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_100,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/glm-4p7", displayName: "GLM-4.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_800,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/deepseek-v4-pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_600,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/deepseek-v4-pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/deepseek-v4-pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/qwen3p8-2p4t-a95b", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/qwen3p8-max", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/kimi-k2-thinking", displayName: "Kimi K2 Thinking",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_100,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "accounts/fireworks/models/kimi-k2-thinking", displayName: "Kimi K2 Thinking",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_100,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Alternate "accounts/fireworks/models/" IDs (same capabilities, not seeded separately)
        Record(id: "accounts/fireworks/models/qwen3p6-plus", displayName: "Qwen3.6 Plus",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "accounts/fireworks/models/deepseek-v3p2", displayName: "DeepSeek V3.2",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 163_800,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/kimi-k2-instruct-0905", displayName: "Kimi K2 Instruct 0905",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_100,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/glm-5", displayName: "GLM-5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_800,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/minimax-m2p5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_600,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/kimi-k2p6", displayName: "Kimi K2.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_100,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/kimi-k2p5", displayName: "Kimi K2.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_100,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/qwen3-235b-a22b", displayName: "Qwen3 235B A22B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_100,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/glm-4p7", displayName: "GLM-4.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_800,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Additional models present in ModelSettingsResolver (not fully supported)
        Record(id: "fireworks/minimax-m2p1", displayName: "MiniMax M2.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "accounts/fireworks/models/minimax-m2p1", displayName: "MiniMax M2.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "fireworks/minimax-m2", displayName: "MiniMax M2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_600,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "accounts/fireworks/models/minimax-m2", displayName: "MiniMax M2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_600,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        // Long-form alternate IDs for newly-added flagship serverless models
        Record(id: "accounts/fireworks/models/minimax-m2p7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_608,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/glm-5p2", displayName: "GLM-5.2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_040_384,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/glm-5p1", displayName: "GLM-5.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // New serverless additions (Llama 3.3, Qwen3 8B)
        Record(id: "fireworks/llama-v3p3-70b-instruct", displayName: "Llama 3.3 70B Instruct",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/llama-v3p3-70b-instruct", displayName: "Llama 3.3 70B Instruct",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/qwen3-8b", displayName: "Qwen3 8B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 40_960,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "accounts/fireworks/models/qwen3-8b", displayName: "Qwen3 8B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 40_960,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Fireworks "New" rows (fireworks.ai/models, fetched 2026-09-20):
        // DeepSeek-V4-Flash-Vision-Exp — serverless, 1040k ctx, image input,
        // function calling, cached-input pricing. Same V4-Flash structure
        // (fireworks.ai/models/deepseek-ai/deepseek-v4-flash-vision-exp) →
        // V4 GA effort band via fireworksDeepSeekV4Pro0813ReasoningEffortModelIDs.
        Record(id: "accounts/fireworks/models/deepseek-v4-flash-vision-exp", displayName: "DeepSeek V4 Flash Vision Exp",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/deepseek-v4-flash-vision-exp", displayName: "DeepSeek V4 Flash Vision Exp",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_040_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Nemotron Lightning 3.5 30B-A3B — serverless, 262k, function calling, no
        // image input. Reasoning is a chat-template flag → toggle
        // (fireworks.ai/models/fireworks/nemotron-lightning-3p5-30b-a3b).
        Record(id: "accounts/fireworks/models/nemotron-lightning-3p5-30b-a3b", displayName: "Nemotron Lightning 3.5 30B A3B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "fireworks/nemotron-lightning-3p5-30b-a3b", displayName: "Nemotron Lightning 3.5 30B A3B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // kimi-pluto-v1 + ling-3-flash-fin are on-demand-deployment base models
        // ("Serverless: Not supported" on their model pages) — cataloged for
        // recognition only, not callable through the serverless endpoint.
        Record(id: "accounts/fireworks/models/kimi-pluto-v1", displayName: "Kimi Pluto v1",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_040_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "accounts/fireworks/models/ling-3-flash-fin", displayName: "Ling 3 Flash Fin",
               capabilities: [.streaming],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Ember-1 (fireworks.ai/models/fireworks/ember-1, serverless listing
        // 2026-09-22): Fireworks' own model built on Kimi K3 with ~40% shorter
        // reasoning traces. 1,048,576 context / 131,072 output, Vision badge,
        // function calling. Reasoning: toggle + effort low/medium/high/max +
        // budget_tokens (models.dev `fireworks-ai`); default is unpublished —
        // .medium is the conservative middle of the band.
        Record(id: "accounts/fireworks/models/ember-1", displayName: "Ember-1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Muse Glimmer 30B (fireworks.ai/models/fireworks/muse-glimmer-30b):
        // Meta's image-capable reasoning model, serverless + on-demand,
        // 131,000 context, function calling + image input. Meta documents
        // selectable low..xhigh reasoning effort; that band is kept but the
        // default is unpublished — .medium is the conservative middle.
        Record(id: "accounts/fireworks/models/muse-glimmer-30b", displayName: "Muse Glimmer 30B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 131_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // MiMo V2.6 Pro RL (fireworks.ai/models/fireworks/mimo-v2p6-pro-rl,
        // listed 2026-09-25) is on-demand-deployment only ("Serverless: Not
        // supported") — cataloged for recognition only, like kimi-pluto-v1.
        Record(id: "accounts/fireworks/models/mimo-v2p6-pro-rl", displayName: "MiMo V2.6 Pro RL",
               capabilities: [.streaming, .vision, .reasoning],
               contextWindow: 1_040_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
    ]

    // MARK: Groq

    static let groqRecords: [Record] = [
        // Seeded — appear in the model picker on first launch
        Record(id: "llama-3.3-70b-versatile", displayName: "Llama 3.3 70B Versatile",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "llama-3.1-8b-instant", displayName: "Llama 3.1 8B Instant",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_072,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "openai/gpt-oss-120b", displayName: "GPT-OSS 120B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131_072,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "openai/gpt-oss-20b", displayName: "GPT-OSS 20B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131_072,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "groq/compound", displayName: "Groq Compound",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_072,
               maxOutputTokens: 8_192,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Catalog-only
        Record(id: "groq/compound-mini", displayName: "Groq Compound Mini",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 131_072,
               maxOutputTokens: 8_192,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Groq Chat API (console.groq.com/docs/model/qwen/qwen3.8-27b + /docs/models
        // reasoning_effort, 2026-08-28): 131,042 context / 16,384 max output, tool
        // use. Effort is none/low/medium/high (default none); `high` is Groq's
        // label for native xhigh. Do not send `xhigh`/`max`.
        Record(id: "qwen/qwen3.8-27b", displayName: "Qwen3.8 27B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131_042,
               maxOutputTokens: 16_384,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: true),
        // Groq Chat API (console.groq.com/docs/model/qwen/qwen3.6-27b + /docs/models
        // reasoning_effort, 2026-08-28): 131,072 / 16,384. Qwen3 on Groq supports
        // `none` to disable and omitting/`default` for the model default — treat
        // as a toggle, not the 3.8 low/medium/high band.
        Record(id: "qwen/qwen3.6-27b", displayName: "Qwen3.6 27B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131_072,
               maxOutputTokens: 16_384,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // MiniMax M2.7 preview (console.groq.com/docs/models, fetched 2026-09-20):
        // 196,608 context / 131,072 max completion, Enterprise tier. Groq does
        // not publish an effort band for this model → toggle only.
        Record(id: "minimaxai/minimax-m2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_608,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Muse Spark Open preview (console.groq.com/docs/models, added 2026-10-16):
        // 131,072 context / 131,072 max completion, Preview Enterprise tier.
        // Multimodal (text + image input), tool use, always-on reasoning with
        // low/medium/high/xhigh effort (default xhigh). Unseeded per Preview
        // Enterprise tier policy.
        Record(id: "meta-models/muse-spark-open", displayName: "Muse Spark Open",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 131_072,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: Cerebras

    static let cerebrasRecords: [Record] = [
        // Cerebras public model catalog (inference-docs.cerebras.ai): 128,000 context (paid) / 64,000 (free),
        // 40,000 max output tokens (max_completion_tokens). Streaming, tool calling, reasoning,
        // and image input as base64 PNG or JPEG.
        // Reasoning configurable via reasoning_effort (.none, .low, .medium, .high, default high).
        Record(id: "qwen-3.8-27b", displayName: "Qwen 3.8 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 128_000,
               maxOutputTokens: 40_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   defaultEffort: .high,
                   supportedEfforts: [.none, .low, .medium, .high]
               ),
               isFullySupported: true, isSeeded: true),
        // Limited preview since 2026-12-09. Limits are for paid accounts; the free tier gets
        // 64K context and 32K output.
        Record(id: "inkling-2-small", displayName: "Inkling 2 Small",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 40_960,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Retires from Cerebras 2026-05-27 — keep record for in-flight chats but drop "fully supported" badge.
        Record(id: "qwen-3-235b-a22b-instruct-2507", displayName: "Qwen 3 235B A22B Instruct 2507 (Deprecated)",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 65_000,
               maxOutputTokens: 32_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "zai-glm-4.7", displayName: "ZAI GLM-4.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 64_000,
               maxOutputTokens: 40_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "gpt-oss-120b", displayName: "GPT-OSS 120B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
    ]

    // MARK: SambaNova

    static let sambaNovaRecords: [Record] = [
        // Limits from SambaNova's live /v1/models, 2026-12-22. Both models always reason.
        Record(id: "GLM-5.3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // SambaNova doesn't list its effort levels; these are MiniMax's own.
        Record(id: "MiniMax-M3.1-Flash", displayName: "MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Seeded — appear in the model picker on first launch
        Record(id: "MiniMax-M3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "MiniMax-M2.5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 160_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Kept unseeded/unsupported by default due unstable behavior in real-world usage.
        Record(id: "DeepSeek-V3.2", displayName: "DeepSeek V3.2",
               capabilities: [.streaming],
               contextWindow: 8_192,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "gpt-oss-120b", displayName: "GPT-OSS 120B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Catalog-only — recognized when fetched via the API
        Record(id: "DeepSeek-R1-0528", displayName: "DeepSeek R1 0528",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "DeepSeek-R1-Distill-Llama-70B", displayName: "DeepSeek R1 Distill Llama 70B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: false, isSeeded: false),
        Record(id: "DeepSeek-V3-0324", displayName: "DeepSeek V3 0324",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "DeepSeek-V3.1", displayName: "DeepSeek V3.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "DeepSeek-V3.1-Terminus", displayName: "DeepSeek V3.1 Terminus",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "Meta-Llama-3.3-70B-Instruct", displayName: "Llama 3.3 70B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "Meta-Llama-3.1-8B-Instruct", displayName: "Llama 3.1 8B",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 16_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "Llama-4-Maverick-17B-128E-Instruct", displayName: "Llama 4 Maverick 17B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "Qwen3-235B-A22B-Instruct-2507", displayName: "Qwen3 235B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "Qwen3-32B", displayName: "Qwen3 32B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 32_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Gemma 4 31B IT — badged Preview on the SambaNova model list
        // (docs.sambanova.ai/cloud supported-models, fetched 2026-09-20):
        // 128k context, text+image+video input. `.videoInput` stays unclaimed —
        // the modality table is not proof on this endpoint; needs a live probe.
        Record(id: "gemma-4-31B-it", displayName: "Gemma 4 31B IT",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: MorphLLM

    // MARK: Xiaomi MiMo Token Plan

    static let mimoTokenPlanOpenAIRecords: [Record] = [
        // MiMo-V2.6 (mimo.xiaomi.com/mimo-v2-6, 2026-09-21): live on the MiMo
        // API platform and Token Plan. Context 1,048,576 and max output
        // 131,072 are the Xiaomi-authored OpenRouter cards (one upstream
        // host) and Vercel's Pro page. Image input is documented there.
        // Audio and video are not claimed (no live probe). Thinking stays a
        // toggle, same envelope as V2.5. UltraSpeed is the same Pro
        // checkpoint on a faster tier.
        Record(id: MiMoModelIDs.v26Pro, displayName: "MiMo V2.6 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v26Flash, displayName: "MiMo V2.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v26ProUltraSpeed, displayName: "MiMo V2.6 Pro UltraSpeed",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v25Pro, displayName: "MiMo V2.5 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v25, displayName: "MiMo V2.5",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .videoInput, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v2Pro, displayName: "MiMo V2 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v2Omni, displayName: "MiMo V2 Omni",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .videoInput, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v2Flash, displayName: "MiMo V2 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
    ]

    static let mimoTokenPlanAnthropicRecords: [Record] = [
        // Same MiMo-V2.6 IDs as the OpenAI Token Plan. The Anthropic-compatible
        // surface takes images; audio and video are not claimed.
        Record(id: MiMoModelIDs.v26Pro, displayName: "MiMo V2.6 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v26Flash, displayName: "MiMo V2.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v26ProUltraSpeed, displayName: "MiMo V2.6 Pro UltraSpeed",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v25Pro, displayName: "MiMo V2.5 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v25, displayName: "MiMo V2.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v2Pro, displayName: "MiMo V2 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v2Omni, displayName: "MiMo V2 Omni",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: MiMoModelIDs.v2Flash, displayName: "MiMo V2 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
    ]

    // MARK: Kimi for Coding

    // The seven model IDs in the Kimi Code docs (kimi.com/code/docs, 2026-12-22). The 1M
    // context is an entitlement of `k3` (Allegretto+/Pro+), not a separate model ID,
    // so no `k3[1m]` record is seeded; `k3` context stays at the Moderato-tier
    // 262,144. Kimi marks `k3` and `k3-256k` as retiring soon.
    //
    // `kimi-for-coding` is upgraded in place to K2.8 Preview: 1,048,576 context,
    // `reasoning_effort` low/high/max defaulting to max. Docs describe image+video
    // input upstream, but only `.vision` is claimed — `.videoInput` needs an
    // endpoint-level probe on this Anthropic-shaped surface (repo rule). K2.8's
    // max output is unpublished so the record stays conservative (the 262,144 cap
    // in AnthropicModelLimits is carried over from K2.7 and still applies).
    // `kimi-for-coding-highspeed` remains K2.7 Code HighSpeed at 262,144.
    //
    // Thinking is always on for the whole lineup, so the resolver locks it on. Every model
    // except K2.7 Code HighSpeed takes low/high/max, sent as `output_config.effort`
    // (platform.kimi.ai/docs/api/messages and Kimi's own CLI).
    static let kimiForCodingRecords: [Record] = [
        // Kimi K3.1 Pro & K3.1 Pro HighSpeed (kimi.com/code/docs/kimi-code/models.html +
        // whats-new.html 2026-10-23 + models.dev `kimi-code-plan-global`):
        // 1,048,576 context / 262,144 max output, multimodal text+image(+video upstream,
        // `.vision` claimed)→text, always-on thinking (closing it returns 400).
        Record(id: "k3.1-pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "k3.1-pro-highspeed", displayName: "Kimi K3.1 Pro HighSpeed",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // Released 2026-12-21 and included in every coding plan.
        Record(id: "k3.2-flash", displayName: "Kimi K3.2 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "k3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "k3-256k", displayName: "Kimi K3 (256K)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "kimi-for-coding", displayName: "Kimi K2.8 Preview",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "kimi-for-coding-highspeed", displayName: "Kimi K2.7 Code HighSpeed",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
    ]

    // MARK: OpenCode Go

    static let opencodeGoRecords: [Record] = [
        // GLM-5.3 leads OpenCode Go's GLM line (verified on models.dev `opencode-go` and
        // opencode.ai/docs/go, 2026-08-14): 1M context, 131K output, reasoning via
        // OpenAI-style reasoning_effort on /chat/completions. Official Z.ai band is
        // low/high/max (default max); thinking cannot be disabled. Seeded first so it
        // is OpenCode Go's first-launch default (preferredModelID = models.first).
        Record(id: "glm-5.3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // OpenCode Go live model list, 2026-12-26. SubQ Savant is Responses-routed, in beta there,
        // and keeps `.nativePDF` off like `subq-savant-1.4-free`.
        Record(id: "kimi-k3.2-flash", displayName: "Kimi K3.2 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "subq-savant-1.5", displayName: "SubQ Savant 1.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 4_194_304,
               maxOutputTokens: 4_194_304,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "subq-savant-1.4", displayName: "SubQ Savant 1.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 4_194_304,
               maxOutputTokens: 4_194_304,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // OpenCode Go docs and /inference/go/openai/v1/models, 2026-12-22. LongCat 2.5 publishes
        // no reasoning control.
        Record(id: "glm-5.3-fast", displayName: "GLM-5.3 Fast",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "kimi-k3.1-pro-fast", displayName: "Kimi K3.1 Pro Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "longcat-2.5", displayName: "LongCat-2.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // OpenCode Go /inference/go/v1/models, December 2026 census additions.
        // `video` input modalities omitted without a live video probe.
        Record(id: "minimax-m4", displayName: "MiniMax M4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "glm-5.4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "beam-contributor", displayName: "Beam Contributor",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "step-5", displayName: "Step 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "hy4-flash", displayName: "HY4 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .high]),
               isFullySupported: true, isSeeded: false),
        // OpenCode Go /inference/go/v1/models, November 24.
        // `video` is listed in input modalities but omitted without a live video probe.
        Record(id: "hungerg-free", displayName: "HungerG Free",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        // OpenCode Go /inference/go/v1/models, November 16.
        Record(id: "hy4-flash-free", displayName: "Hy4 flash Free",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, supportedEfforts: [.none, .high]),
               isFullySupported: true, isSeeded: true),
        Record(id: "qwen4-max", displayName: "Qwen4 Max",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),

        // GLM-5.3-Flash (models.dev `opencode-go` + docs.z.ai/guides/vlm/glm-5.3-flash,
        // 2026-08-26). Exact ID `glm-5.3-flash` on /zen/go/v1/chat/completions — keep
        // it out of `anthropicMessagesModelIDs` and `openAIResponsesModelIDs`. 1M /
        // 131K, always-on low/high/max (Off → `low`), same as glm-5.3. Vision yes;
        // video/native PDF/prompt caching not claimed (ox-alpha probe + Go adapter
        // text-fallbacks files). Seeded after glm-5.3 so the first-launch default is
        // unchanged. This is the GA of the ox-alpha preview.
        Record(id: "glm-5.3-flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // Ox Alpha Free (limited-time; opencode.ai/docs/go + models.dev `opencode-go`,
        // 2026-08-22). Exact ID `ox-alpha-free` on /zen/go/v1/chat/completions via
        // @ai-sdk/openai-compatible — must stay out of `anthropicMessagesModelIDs`
        // and `openAIResponsesModelIDs`. 1,000,000 context / 131,072 output (Go's
        // numbers, not OpenRouter's 1,048,576). No audio / native PDF / prompt
        // caching. Reasoning is always-on with low/high/max (default max), same band
        // as glm-5.3; Off is sent as `low`.
        //
        // .videoInput is NOT claimed. models.dev and OpenRouter both advertise
        // `video` in this model's input modalities, but the upstream rejects every
        // video shape (live probe 2026-08-22: `video_url` object / bare string / raw
        // base64 / data URI / remote https all return `[1210] Invalid API parameter`,
        // and a remote URL comes back as `image input format/parsing error` — the video is being
        // pushed through the image decoder). An `image_url` part in the same request
        // answers 200. So: vision yes, video no. Do not re-add .videoInput from a
        // modality table; only a live probe that returns frame content counts.
        // Seeded after glm-5.3 so the first-launch default is unchanged.
        Record(id: "ox-alpha-free", displayName: "Ox Alpha Free",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // Omen Alpha (opencode.ai/docs/go + models.dev `opencode-go`, 2026-09-04).
        // Exact ID `omen-alpha` on /zen/go/v1/chat/completions via @ai-sdk/openai-compatible
        // — routes through default chat completions path in OpenCodeGoAdapter.
        // 500,000 context / 128,000 output. Text + image input (modalities.input: ["text", "image"]),
        // tool calling, streaming, interleaved reasoning_content.
        // Reasoning options: low/high (default high). Always-on reasoning (cannot disable).
        // Seeded after glm-5.3 so the first-launch default is unchanged.
        Record(id: "omen-alpha", displayName: "Omen Alpha",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 500_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   defaultEffort: .high,
                   supportedEfforts: [.low, .high]
               ),
               isFullySupported: true, isSeeded: true),
        // GLM-5.2 stays on the Go line (1M / 131K, high/max effort). Seeded after 5.3
        // so the first-launch default is the current flagship.
        Record(id: "glm-5.2", displayName: "GLM-5.2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Grok 4.7 (opencode.ai/docs/go endpoint table, 2026-09-22): exact ID
        // `grok-4.7` on /zen/go/v1/responses via @ai-sdk/openai, same route as
        // grok-4.6. 500k context and no separate output cap match
        // docs.x.ai/developers/grok-4-7. Reasoning is always-on
        // low/medium/high/xhigh (default high). native PDF, code execution,
        // and web search stay off on Go.
        Record(id: "grok-4.7", displayName: "Grok 4.7",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Grok 4.6 is now first on opencode.ai/docs/go's model list (page updated 2026-08-25).
        // That page's endpoint table routes grok-4.6 to /zen/go/v1/responses via @ai-sdk/openai
        // — NOT /chat/completions (that's still grok-4.5) and NOT /messages. Adding the ID
        // here is NOT sufficient: routing lives in OpenCodeGoAdapter.openAIResponsesModelIDs,
        // which forwards to an OpenAIAdapter delegate pinned to the Go base URL. Keep this ID
        // out of `anthropicMessagesModelIDs` and the Muse Spark set. 500K context / no separate
        // text output cap match docs.x.ai/developers/grok-4-6 (updated 2026-08-21) and Jin's
        // native xAI record; models.dev's `output: 500000` merely echoes the context window,
        // and recording it would make GenerationControlsResolver send a default
        // max_output_tokens equal to the whole window. Reasoning is always-on with the
        // low/medium/high/xhigh band (default high); `max` is not a Grok value and clamps to
        // xhigh. Temperature is accepted (models.dev `opencode-go` temperature:true), unlike
        // gpt-5.6-luna. .nativePDF/.codeExecution/.webSearch are deliberately not claimed: Go's
        // privacy note says ZDR disables Files/Collections, hosted `/files` on the gateway is
        // unverified, and `supportsCodeExecution` / `supportsWebSearch` are false for
        // .opencodeGo. Seeded after glm-5.3 so the first-launch default is unchanged.
        Record(id: "grok-4.6", displayName: "Grok 4.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Grok 4.5 remains on /zen/go/v1/chat/completions via @ai-sdk/openai-compatible
        // (opencode.ai/docs/go still lists the ID on models.dev even though 4.6 replaced it
        // at the top of the marketing list). A live unauthenticated probe of /zen/go/v1/messages
        // rejects it there ("Model grok-4.5 is not supported for format anthropic"), so it must
        // stay out of `anthropicMessagesModelIDs` and `openAIResponsesModelIDs`. 500K context is
        // the real upstream Grok 4.5 number (down from 4.3's 1M), matching Jin's native xAI
        // record. xAI publishes no separate max-output cap — models.dev's `output: 500000`
        // merely echoes the context window — so none is recorded here. Reasoning is always-on
        // with the low/medium/high band (docs.x.ai; no xhigh) and default high, which is
        // precisely what the shared `mapReasoningEffortNoneDisabled` already emits, so no
        // mapper arm is needed. .nativePDF/.codeExecution are deliberately not claimed: the Go
        // entry lists no PDF modality, this adapter's OpenAI-compatible translation renders
        // .file parts as text, and `supportsCodeExecution` is false for .opencodeGo.
        Record(id: "grok-4.5", displayName: "Grok 4.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Claude Haiku 5.5 (opencode.ai/docs/go endpoint table, 2026-10-07): exact ID
        // `claude-haiku-5-5` on /zen/go/v1/messages via the Anthropic delegate.
        // Routing is the exact ID in `OpenCodeGoAdapter.anthropicModelIDs` — a
        // `claude-haiku-5` prefix would also catch the unrelated fixture ID.
        // Origin limits: 1,000,000 / 128,000, text+image, adaptive thinking that
        // can be disabled at high or below, effort low…max, default medium.
        // Not always-on. `.nativePDF`, `.codeExecution`, and web search stay off
        // on Go (the gateway hosts none of those tools). Seeded after glm-5.3 so
        // the first-launch default is unchanged. Session-header behavior is unchanged.
        Record(id: "claude-haiku-5-5", displayName: "Claude Haiku 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]
               ),
               isFullySupported: true, isSeeded: true),
        // GPT-5.6 Luna is served on the OpenAI **Responses** API (alongside grok-4.6 and
        // Muse Spark): opencode.ai/docs/go's endpoint table maps it to /zen/go/v1/responses via
        // @ai-sdk/openai, while chat/completions remains the default for other OpenAI-shaped Go models.
        // Adding the ID here is NOT sufficient — routing lives in
        // OpenCodeGoAdapter.openAIResponsesModelIDs, which forwards to an OpenAIAdapter
        // delegate pinned to the Go base URL. 1,050,000 context / 128,000 output are OpenAI's
        // published Luna limits (models.dev `opencode-go` agrees); the 272K figure on the Go
        // pricing page is a billing-tier boundary, not a context cap. The effort band is
        // low/medium/high/xhigh/max with a medium default — `xhigh` and `max` come from the
        // provider-agnostic openAIStyle*EffortModelIDs sets, which already list this ID, and
        // the Responses mapper emits both verbatim. temperature/top_p are never sent
        // (models.dev marks the model temperature:false, and the Responses sampling gate
        // already excludes reasoning-enabled gpt-5* models).
        // .nativePDF is deliberately not claimed even though models.dev lists PDF input:
        // hosted `/files` on the Go gateway is unverified, and a failed upload used to
        // rethrow and kill the send. Muse Spark Contributor (below) is the exception —
        // it uses inline `file_data` and skips hosted upload. .codeExecution and
        // .webSearch are not claimed either: the gateway hosts neither tool.
        Record(id: "gpt-5.6-luna", displayName: "GPT-5.6 Luna",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Muse Ember 1.1 (live /zen/go/v1/models + models.dev `opencode-go`,
        // released 2026-12-16): Responses-routed via `@ai-sdk/openai`, 1M / 270,000,
        // always-on reasoning minimal..max (default max). `.nativePDF`/`.videoInput` stay off on Go.
        Record(id: "muse-ember-1.1", displayName: "Muse Ember 1.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 270_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   defaultEffort: .max,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]
               ),
               isFullySupported: true, isSeeded: true),
        // Muse Ember 1.1 Free (live /zen/go/v1/models + models.dev `opencode-go`,
        // released 2026-12-09): Responses-routed via `@ai-sdk/openai`, 1M context /
        // 270,000 output, always-on reasoning minimal..max (default max).
        // `.nativePDF` and `.videoInput` stay off on Go.
        Record(id: "muse-ember-1.1-free", displayName: "Muse Ember 1.1 Free",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 270_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   defaultEffort: .max,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]
               ),
               isFullySupported: true, isSeeded: true),
        // SubQ Savant 1.4 Free (models.dev `opencode-go`, released 2026-12-06):
        // Responses-routed via `@ai-sdk/openai` (`OpenCodeGoAdapter.openAIResponsesModelIDs`),
        // 4M context / 4M output, always-on reasoning effort low/high/max, temperature: false.
        // `.nativePDF` stays off on Go (hosted `/files` unverified, same as `gpt-5.6-luna`).
        Record(id: "subq-savant-1.4-free", displayName: "SubQ Savant 1.4 Free",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 4_194_304,
               maxOutputTokens: 4_194_304,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]
               ),
               isFullySupported: true, isSeeded: true),
        // Muse Spark 1.2 on OpenCode Go. Live `/zen/go/v1/models` (2026-08-20) lists BOTH
        // `muse-spark-1.2` (Standard) and `muse-spark-1.2-contributor`. The marketing
        // page currently highlights Contributor, but Fetch Models returns the Standard
        // ID too — omitting this record left persisted `muse-spark-1.2` on the
        // conservative fallback (no reasoningConfig), so the composer hid the thinking
        // effort control. Same Responses route, limits, and Meta effort band as
        // Contributor (dev.meta.ai/docs/models). `muse-spark-1.1` is NOT on Go
        // (gateway: "Model muse-spark-1.1 is not supported"). IDs must also be in
        // OpenCodeGoAdapter.openAIResponsesModelIDs. Seeded after glm-5.3 so the
        // first-launch default is unchanged.
        Record(id: "muse-spark-1.3", displayName: "Muse Spark 1.3",
               capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "muse-spark-1.3-contributor", displayName: "Muse Spark 1.3 Contributor",
               capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "muse-spark-1.2", displayName: "Muse Spark 1.2",
               capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "muse-spark-1.2-contributor", displayName: "Muse Spark 1.2 Contributor",
               capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "glm-5", displayName: "GLM-5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Kimi K3 (live on the Go /models list since 2026-07-16; verified against
        // models.dev `opencode-go` and Moonshot's K3 docs): 1,048,576 context /
        // 131,072 output, text+image input. Thinking is always-on and
        // reasoning_effort accepts only "max" (models.dev reasoning_options;
        // Moonshot docs) — the endpoint applies max when the field is omitted, so
        // reasoningConfig stays nil and Jin sends no reasoning shape.
        // .videoInput IS claimed: a live probe
        // (2026-08-22) of a four-segment colour clip sent as
        // `{"type":"video_url","video_url":{"url":"data:video/mp4;base64,…"}}` — the
        // exact part `openAIInputVideoPart` builds — answered "red, yellow, blue,
        // black", so the frames genuinely reach the model. Remote https URLs are
        // rejected ("unsupported video url"), which is fine: Jin only forwards a URL
        // for videos that already live remotely.
        Record(id: "kimi-k3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // K2.5 / K2.6 are the video exception in the Kimi line on Go: models.dev lists
        // video input for both, but the gateway has no video-capable upstream wired up
        // for them — a `video_url` part returns `[404] No endpoints found that support
        // input video` (live, 2026-08-22). Vision (image_url) works. Do not claim
        // .videoInput here just because the sibling K3 / K2.7 Code records do.
        Record(id: "kimi-k2.5", displayName: "Kimi K2.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "kimi-k2.6", displayName: "Kimi K2.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // LongCat-2.0 (live GET /zen/go/v1/models + opencode.ai/docs/go endpoint table,
        // 2026-08-28): exact ID `longcat-2.0` on /zen/go/v1/chat/completions via
        // @ai-sdk/openai-compatible — keep it out of `anthropicMessagesModelIDs` and
        // `openAIResponsesModelIDs`. Native LongCat docs (longcat.chat/platform/docs):
        // 1M context / 131,072 max output, text input only, temperature 0–1, thinking
        // via `{"thinking":{"type":"enabled|disabled"}}`. That thinking object is an
        // extra top-level field on stock OpenAI chat/completions; Go's gateway 400s
        // unknown extras, so it is unverified here and we do not send it. `.reasoning`
        // is claimed so streamed `reasoning_content` still renders; reasoningConfig
        // stays nil so Jin never emits an unhonored effort/thinking control (same
        // pattern as kimi-k2.7-code). No .vision/.videoInput/.nativePDF/.promptCaching.
        // Seeded after glm-5.3 so the first-launch default is unchanged.
        Record(id: "longcat-2.0", displayName: "LongCat-2.0",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // LongCat 2.5 Free (opencode.ai/zen/go/v1/models, released 2026-11-02):
        // 1,000,000 / 262,144, text+image, tools, toggle reasoning (effort_updates: false,
        // temperature: false, no paid caching).
        Record(id: "longcat-2.5-free", displayName: "LongCat 2.5 Free",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Kimi K2.7 Code (live on the Go /models list since 2026-06-12; verified against
        // models.dev `opencode-go`): 262,144 context AND output, reasoning always-on with
        // NO effort control (empty reasoning_options — the gateway ignores reasoning_effort
        // for it), thinking interleaved via `reasoning_content`. reasoningConfig stays nil
        // so Jin never sends an effort it can't honor. .videoInput verified live the same
        // way as kimi-k3 above (base64 `video_url` data URL → correct frame colours).
        Record(id: "kimi-k2.7-code", displayName: "Kimi K2.7 Code",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // MiMo-V2.6 (opencode.ai/docs/go endpoint table, 2026-09-22). Exact IDs
        // `mimo-v2.6-flash` and `mimo-v2.6-pro` on /zen/go/v1/chat/completions.
        // 1,048,576 / 131,072 match the Xiaomi-authored OpenRouter cards and
        // Vercel's MiMo V2.6 Pro page; Go does not publish a separate cap.
        // Image input is documented on those cards. Audio and video are not
        // claimed here (no live clip probe on this gateway). UltraSpeed is
        // not on the Go list. Seeded after glm-5.3 so the first-launch
        // default is unchanged.
        Record(id: "mimo-v2.6-pro", displayName: "MiMo V2.6 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "mimo-v2.6-flash", displayName: "MiMo V2.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "mimo-v2.5-pro", displayName: "MiMo V2.5 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // MiMo V2.5 on Go is the same full-modal checkpoint the MiMo Token Plan provider
        // serves, and Go proxies it faithfully: a live `video_url` data-URL probe
        // (2026-08-22) returned the clip's four segment colours in order. The Token Plan
        // record already claims .videoInput, so claim it here too rather than letting the
        // same model behave differently depending on which gateway it is reached through.
        Record(id: "mimo-v2.5", displayName: "MiMo V2.5",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .videoInput, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-v4-pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-v4-flash", displayName: "DeepSeek V4 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek V4 Flash Vision Exp on Go (live GET /zen/go/v1/models +
        // opencode.ai/docs/go endpoint + pricing tables, 2026-08-28). Exact ID
        // `deepseek-v4-flash-vision-exp` on /zen/go/v1/chat/completions via
        // @ai-sdk/openai-compatible — not /messages, not /responses. Go's own docs
        // say images are converted into tokens and billed as input; that is the
        // vision claim. 1M context / 384K output match api-docs.deepseek.com/guides/vision
        // for this exact ID (Go does not publish a separate cap). Reasoning is the same
        // always-on high/max band as Go's V4 Flash/Pro (`reasoning_effort` string; Off
        // is a lie because omitting the field still thinks). Images are user-message
        // `image_url` only. .videoInput is not claimed (no live colour-clip probe on
        // this gateway). Seeded after glm-5.3 so the first-launch default is unchanged.
        Record(id: "deepseek-v4-flash-vision-exp", displayName: "DeepSeek V4 Flash Vision Exp",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek V4.1 Flash on Go (opencode.ai/docs/go endpoint table + live
        // /zen/go/v1/models, hosted with the 2026-09-10 origin release). Exact ID
        // The 1017 Fast route has a separate inference host and supports low effort.
        Record(id: "deepseek-v4.1-flash-fast", displayName: "DeepSeek V4.1 Flash Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // `deepseek-v4.1-flash` on /zen/go/v1/chat/completions via
        // @ai-sdk/openai-compatible — NOT /messages, NOT /responses. Same multimodal
        // successor: image input, 1M context / 384K output per api-docs.deepseek.com
        // (Go does not publish a separate cap). Reasoning is the same always-on
        // high/max band as Go's V4 Flash/Pro. Images are user-message `image_url`
        // only. .videoInput is not claimed.
        Record(id: "deepseek-v4.1-flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "minimax-m3", displayName: "MiniMax M3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        Record(id: "minimax-m2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        Record(id: "minimax-m2.5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        Record(id: "glm-5.1", displayName: "GLM-5.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Qwen + MiniMax are served via OpenCode Go's Anthropic /messages endpoint, where
        // reasoning is an Anthropic thinking budget (matches the minimax-* rows below).
        // Qwen3.8 Max is Alibaba's new flagship (announced 2026-08-03: 2.4T-parameter sparse
        // MoE, 95B active, natively multimodal) and joined the Go /models list the same day.
        // opencode.ai/docs/go's endpoint table routes it to /zen/go/v1/messages via
        // @ai-sdk/anthropic, and a live unauthenticated probe agrees — /messages accepts the
        // model (it answers AuthError) while /responses rejects it outright ("Model
        // qwen3.8-max is not supported for format openai") — so the ID must also be listed in
        // OpenCodeGoAdapter.anthropicMessagesModelIDs; adding it here alone routes every send
        // to the wrong endpoint. 1,000,000 context / 131,072 output per models.dev
        // `opencode-go`, Alibaba Cloud's launch note ("context window of up to 1 million
        // tokens") and Qwen Cloud's model page. The output cap is the Max line's first move
        // off 65,536, so it is deliberately NOT mirrored from qwen3.7-max above.
        // Reasoning is the Anthropic thinking budget shape (models.dev reasoning_options =
        // toggle + budget_tokens up to 262,144), and it is genuinely toggleable — hence no
        // entry in ModelSettingsResolver.opencodeGoAlwaysOnReasoningModelIDs.
        // .videoInput is deliberately not claimed even though models.dev lists video input,
        // and even though this model demonstrably reads video: the capability is a property
        // of the (model, endpoint) pair, not the model. On /chat/completions a `video_url`
        // data URL returns the clip's colours correctly, but Jin routes this ID to
        // /messages, and a live probe there (2026-08-22, video/mp4 as an Anthropic
        // `document` block) answers "NOVIDEO" — Anthropic's Messages schema has no video
        // block, so the payload is accepted and ignored. Claiming .videoInput would light
        // up video attachments that silently do nothing. Re-routing qwen/minimax to
        // /chat/completions to unlock video is a separate change: it would also have to
        // move their thinking-budget reasoning shape to `reasoning_effort`.
        // .promptCaching is not claimed either, matching every
        // other /messages-routed Qwen/MiniMax row (.opencodeGo supports neither explicit cache
        // mode nor TTL in ChatAuxiliaryControlSupport). Seeded, but placed after glm-5.3 so
        // OpenCode Go's first-launch default (preferredModelID = models.first) is unchanged.
        Record(id: "qwen3.8-max", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        // Union Alpha Free (live GET /zen/go/v1/models, released 2026-09-16):
        // stealth agentic-coding model. Live metadata: 262,144 / 131,072,
        // text+image input, tools, reasoning. models.dev `opencode-go` reports
        // provider npm `@ai-sdk/anthropic` → served via /zen/go/v1/messages, so
        // the ID must also be listed in OpenCodeGoAdapter.anthropicMessagesModelIDs.
        // Reasoning is the Anthropic thinking-budget shape of that route
        // (reasoning_options is empty — no effort band; toggleable, so it is NOT
        // in ModelSettingsResolver.opencodeGoAlwaysOnReasoningModelIDs).
        // .promptCaching stays off like every /messages-routed row, and
        // .videoInput is not claimed (no video block on /messages).
        Record(id: "union-alpha", displayName: "Union Alpha Free",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        // Qwen3.8 Flash (live GET /zen/go/v1/models + opencode.ai/docs/go endpoint table,
        // 2026-08-28). Exact ID `qwen3.8-flash` on /zen/go/v1/messages via
        // @ai-sdk/anthropic — must also be listed in
        // OpenCodeGoAdapter.anthropicMessagesModelIDs; adding the catalog row alone
        // would send every request to /chat/completions. 1,000,000 context / 131,072
        // output is the Go-side row on models.dev `opencode-go` (Alibaba's fetched
        // Model Studio overview lists the ID under text generation and does not publish
        // a context table). Reasoning is the Anthropic thinking-budget shape of this
        // route (toggleable; not in opencodeGoAlwaysOnReasoningModelIDs).
        // .vision is deliberately not claimed: help.aliyun.com/zh/model-studio/models
        // lists qwen3.8-flash under text generation and omits it from image and video understanding (qwen3.8-max is
        // on that vision list). .videoInput is not claimed either — /messages has no
        // video block, same as qwen3.8-max. Seeded after glm-5.3 so the first-launch
        // default is unchanged.
        Record(id: "qwen3.8-flash", displayName: "Qwen3.8 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        Record(id: "qwen3.7-max", displayName: "Qwen3.7 Max",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        // Qwen3.7 Plus (live on the Go /models list since 2026-06-02; verified against
        // models.dev `opencode-go`): 1M context / 65,536 output, served via the Anthropic
        // /messages endpoint (@ai-sdk/anthropic) with a thinking budget like the other
        // qwen3.7 models — it must also be routed in
        // OpenCodeGoAdapter.anthropicMessagesModelIDs. models.dev also lists video input,
        // but the Anthropic /messages schema has no video block — the translation replaces
        // .video parts with a placeholder notice — so .videoInput is deliberately not
        // claimed. Same route-not-model rationale as qwen3.8-max above.
        Record(id: "qwen3.7-plus", displayName: "Qwen3.7 Plus",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: true),
        Record(id: "qwen3.6-plus", displayName: "Qwen3.6 Plus",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               maxOutputTokens: 65_536,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Hy3 (Tencent's Hunyuan 3 reasoning model) is on opencode.ai/docs/go's current model
        // list, pricing table and privacy table (page updated 2026-08-02), and its endpoint
        // table routes hy3 to /zen/go/v1/chat/completions via @ai-sdk/openai-compatible — so
        // it must NOT join `anthropicMessagesModelIDs`. 256K context / 64K output per
        // models.dev `opencode-go` (OpenRouter's tencent/hy3 reports 262,144/128,000 for a
        // different gateway — deliberately not imported here). Input is text-only
        // (modalities.input = [text], attachment false), so no .vision/.nativePDF/.videoInput.
        // reasoning_effort accepts only low/high — "medium" is NOT a valid value for this
        // family, hence `opencodeGoHy3ReasoningEffortModelIDs` in ModelCapabilityRegistry and
        // the matching mapper arm; "none" is expressed by disabling reasoning, which omits the
        // field entirely (the gateway then applies its own default), the same convention Jin
        // already uses for `tencent/hy3` on OpenRouter.
        Record(id: "hy3", displayName: "Hy3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 256_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Official inference/go/v1/models, released Nov 4, 2026. Chat Completions,
        // text+image, temperature supported; explicit none/high effort values.
        Record(id: "hy4", displayName: "Hy4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort,
                                                     supportedEfforts: [.none, .high]),
               isFullySupported: true, isSeeded: true),
        // Hy4 preview (live GET /zen/go/v1/models + opencode.ai/docs/go endpoint table,
        // 2026-08-29). Exact ID `hy4-preview` on /zen/go/v1/chat/completions via
        // @ai-sdk/openai-compatible — must NOT join `anthropicMessagesModelIDs` or
        // `openAIResponsesModelIDs`. Text-only (Tencent HF card + Go docs; no image
        // input). 1,000,000 context is Tencent's published Context Length on
        // huggingface.co/tencent/Hy4-preview; 64,000 max output is the cap TokenHub
        // and every live gateway publish for this ID (Go `/models` itself has no
        // limit fields). Reasoning defaults to high; disable by omitting
        // `reasoning_effort` (HF: `no_think`). Do not reuse Hy3's low/high band —
        // sending `low` is unverified on Go. Seeded after glm-5.3 so the
        // first-launch default is unchanged.
        Record(id: "hy4-preview", displayName: "Hy4 Preview",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Step 5 Preview (live GET /zen/go/v1/models + opencode.ai/docs/go endpoint
        // table, added 2026-10-12): exact ID `step-5-preview` (paid tier) and
        // `step-5-preview-free` (retained catalog-only for persisted chats) on
        // /zen/go/v1/chat/completions via @ai-sdk/openai-compatible — keep out of
        // `anthropicMessagesModelIDs` and `openAIResponsesModelIDs`. models.dev
        // `opencode-go`: 1,000,000 context / 65,536 output, text+image input,
        // tool calling, reasoning effort low/medium/high (default medium).
        // Seeded after glm-5.3 so the first-launch default is unchanged.
        Record(id: "step-5-preview", displayName: "Step 5 Preview",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        Record(id: "step-5-preview-free", displayName: "Step 5 Preview (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Beam Free (live GET /zen/go/v1/models + opencode.ai/docs/go endpoint table,
        // added 2026-10-16): exact ID `beam-free` on /zen/go/v1/chat/completions via
        // @ai-sdk/openai-compatible — keep out of `anthropicMessagesModelIDs` and
        // `openAIResponsesModelIDs`. Reflection AI's Beam 1.0 501B-A23B coding model:
        // 1,048,576 context / 131,072 output, text-only input, tool calling, always-on
        // reasoning with low..max effort (default high). Seeded after glm-5.3 so the
        // first-launch default is unchanged.
        Record(id: "beam-free", displayName: "Beam (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // MiniMax M3.1 Flash Free (live GET /zen/go/v1/models + opencode.ai/docs/go
        // endpoint table, added 2026-10-19): exact ID `minimax-m3.1-flash-free` on
        // /zen/go/v1/chat/completions via @ai-sdk/openai-compatible — keep out of
        // `anthropicMessagesModelIDs` and `openAIResponsesModelIDs`. 1,000,000 context /
        // 512,000 output per models.dev `opencode`, text + image input (`.videoInput`
        // withheld on this gateway), tool calling, always-on reasoning with low..max
        // effort (default max).
        Record(id: "minimax-m3.1-flash-free", displayName: "MiniMax M3.1 Flash (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // MiniMax M3.1 Flash (paid, live GET /zen/go/v1/models + opencode.ai/docs/go
        // endpoint table, added 2026-10-19): exact ID `minimax-m3.1-flash` on
        // /zen/go/v1/chat/completions via @ai-sdk/openai-compatible — keep out of
        // `anthropicMessagesModelIDs` and `openAIResponsesModelIDs`. Same 1,000,000 /
        // 512,000 limits and always-on `low..max` (default `max`) effort band.
        Record(id: "minimax-m3.1-flash", displayName: "MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // Kimi K3.1 Pro (live GET /zen/go/v1/models + opencode.ai/docs/go +
        // models.dev `opencode-go`, added 2026-10-23): exact ID `kimi-k3.1-pro` on
        // /zen/go/v1/chat/completions via @ai-sdk/openai-compatible — keep out of
        // `anthropicMessagesModelIDs` and `openAIResponsesModelIDs`. 1,048,576 context /
        // 131,072 output, text+image(+video upstream, withheld on Go without live probe),
        // tool calling, cached-input pricing ($0.20/M) → promptCaching, always-on
        // reasoning with `low`/`high`/`max` effort (default `max`), `temperature: false`.
        Record(id: "kimi-k3.1-pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // Catalog-only — recognized when fetched via the API
        // .videoInput dropped: qwen3.5-plus is in `anthropicMessagesModelIDs`, and the
        // Anthropic /messages translation replaces a .video part with an
        // `unsupportedVideoInputNotice` text block rather than encoding it — so claiming it
        // only made the attachment picker accept videos that were silently swapped for a
        // sentence. Same policy the qwen3.7-plus record above already documents; this record
        // predates it.
        Record(id: "qwen3.5-plus", displayName: "Qwen3.5 Plus",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // MiMo V2 (pro/omni) are still served but deprecated on OpenCode Go (superseded by
        // the seeded V2.5 variants), so they are recognized-when-fetched rather than seeded.
        Record(id: "mimo-v2-pro", displayName: "MiMo V2 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "mimo-v2-omni", displayName: "MiMo V2 Omni",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Still served on the Go /models list but absent from the docs' current-model list —
        // superseded by the seeded `hy3` above, so recognized-when-fetched rather than seeded.
        // Shares Hy3's low/high-only effort band (see `opencodeGoHy3ReasoningEffortModelIDs`),
        // so its default moves off the invalid `medium` it used to carry.
        Record(id: "hy3-preview", displayName: "Hy3 Preview",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 256_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "big-pickle", displayName: "Big Pickle",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "deepseek-v4-flash-free", displayName: "DeepSeek V4 Flash (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 256_000,
               maxOutputTokens: 256_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax-m2.5-free", displayName: "MiniMax M2.5 (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 204_800,
               maxOutputTokens: 204_800,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 10_000),
               isFullySupported: true, isSeeded: false),
        Record(id: "ring-2.6-1t-free", displayName: "Ring 2.6 1T (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "trinity-large-preview-free", displayName: "Trinity Large Thinking (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 80_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "nemotron-3-super-free", displayName: "Nemotron 3 Super (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // GPT-6 Luna on OpenCode Go (live /zen/go/v1/models + opencode.ai/docs/go
        // endpoint table, 2026-09-22): routes to `/responses` — exact ID added to
        // `openAIResponsesModelIDs`. Same 1,050,000 / 128,000 limits and
        // none..max effort band as gpt-5.6-luna (models.dev `opencode-go`).
        Record(id: "gpt-6-luna", displayName: "GPT-6 Luna",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Space Bunny Free (live /zen/go/v1/models, released 2026-09-23):
        // /chat/completions path (not in the Anthropic/Responses ID sets).
        // models.dev `opencode-go`: 1,048,576 context / 524,288 output,
        // text+image, tools, reasoning_effort low..max (default unpublished —
        // .high is the conservative middle). Video is NOT claimed.
        Record(id: "space-bunny-free", displayName: "Space Bunny (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Space Bunny (live /zen/go/v1/models, created 2026-10-07): the
        // `-free` suffix was dropped upstream — same stealth model, same
        // /chat/completions path, same 1,048,576 / 524,288 envelope and
        // low…max effort band. `space-bunny-free` stays cataloged above for
        // persisted conversations; the gateway may 404 the old slug.
        Record(id: "space-bunny", displayName: "Space Bunny",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // LongCat 2.5 Preview Free (live /zen/go/v1/models, released 2026-09-25):
        // /chat/completions path. 1,000,000 context / 131,072 output, text+image,
        // tools. Reasoning is toggle-only on this free tier (same shape as
        // longcat-2.0), so reasoningConfig stays nil — Jin claims `.reasoning`
        // for streamed thinking but emits no effort it can't honor.
        Record(id: "longcat-2.5-preview-free", displayName: "LongCat 2.5 Preview (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // `deepseek-flash` on Go (live /zen/go/v1/models) is DeepSeek's official
        // alias for V4.1 Flash — same /chat/completions path, same multimodal
        // successor caps and high/max band as `deepseek-v4.1-flash`
        // (deepSeekV4ReasoningEffortModelIDs already covers the alias).
        // Unseeded alias — the canonical V4.1 Flash record stays the picker entry.
        Record(id: "deepseek-flash", displayName: "DeepSeek Flash (Alias)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Cat Jam Free (live GET /zen/go/v1/models, added 2026-10-08):
        // /chat/completions path (models.dev `opencode-go`: @ai-sdk/openai-compatible).
        // 262,144 context / 131,072 output, text-only input, tool calling,
        // reasoning effort low..max (default high). Absent from the docs'
        // current-model table, so recognized-when-fetched (`isSeeded: false`).
        Record(id: "cat-jam-free", displayName: "Cat Jam (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Gemini 4 Argon Contributor (live GET /zen/go/v1/models + opencode.ai/docs/go
        // endpoint table, added 2026-10-12): routes to
        // `https://opencode.ai/inference/go/google/v1beta/models/gemini-4-argon-contributor`
        // via `@ai-sdk/google` (Google Generative AI v1beta wire format), NOT `/zen/go/v1/*`.
        // OpenCodeGoAdapter currently delegates only to OpenAI /chat/completions,
        // OpenAI /responses, and Anthropic /messages, so this row is cataloged with
        // `isFullySupported: false, isSeeded: false` until a Google v1beta delegate is wired.
        Record(id: "gemini-4-argon-contributor", displayName: "Gemini 4 Argon Contributor",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: false, isSeeded: false),
        // Gemini 4 Argon (live GET /zen/go/v1/models + opencode.ai/docs/go endpoint
        // table, added 2026-10-24): routes to
        // `https://opencode.ai/inference/go/google/v1beta/models/gemini-4-argon`
        // via `@ai-sdk/google`, same Google Generative AI v1beta wire format as
        // `gemini-4-argon-contributor`. Kept `isFullySupported: false, isSeeded: false`
        // until OpenCodeGoAdapter gains a Google v1beta delegate.
        Record(id: "gemini-4-argon", displayName: "Gemini 4 Argon",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: false, isSeeded: false),
        // Iceman Contributor Free (live GET /zen/go/v1/models + models.dev
        // `opencode-go`, added 2026-10-24): `/chat/completions` path
        // (`provider.api: "https://opencode.ai/inference/go/openai/v1"` — keep
        // out of `anthropicMessagesModelIDs` and `openAIResponsesModelIDs`).
        // 262,144 context / 131,072 max output, text-only input (`attachment: false`),
        // tool calling, `reasoning: true` with `reasoning_options: []` (no effort
        // band, so `reasoningConfig` stays nil to render streamed thinking without
        // emitting an unhonored `reasoning_effort`). Absent from `opencode.ai/docs/go`
        // current-model table, so recognized-when-fetched (`isSeeded: false`).
        Record(id: "iceman-contributor-free", displayName: "Iceman Contributor (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: Meta

    // Muse family (Meta Model API, verified against dev.meta.ai/docs/models +
    // dev.meta.ai/docs/reasoning, 2026-10-08): all IDs share modalities and a
    // 1,048,576-token context window, 131,072 max output. Jin targets the
    // Responses API for Meta: text/image/video/PDF input, tool calling,
    // web_search grounding, and always-on reasoning ("none" is rejected — omit
    // the field instead). `muse-wonder-1.0` (released 2026-10-08) and
    // `muse-spark-1.3` support `minimal..max` (`max` triggers parallel
    // multi-agent heavy thinking per dev.meta.ai/docs/reasoning); Contributor
    // and 1.1/1.2 tiers support `minimal..xhigh`.
    static let metaRecords: [Record] = [
        Record(id: "muse-wonder-1.0", displayName: "Muse Wonder",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // dev.meta.ai/docs/muse-ember (2026-12-08). Standard only; no Contributor alias.
        // Video input is documented upstream, but `.videoInput` stays withheld until a live synthetic-clip probe.
        Record(id: "muse-ember-1.1", displayName: "Muse Ember 1.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .audio, .nativePDF, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max, supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // dev.meta.ai/docs/muse-ember (2026-11-09). Standard only; no Contributor alias.
        Record(id: "muse-ember-1.0", displayName: "Muse Ember",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .videoInput, .audio, .nativePDF, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max, supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),

        Record(id: "muse-spark-1.3", displayName: "Muse Spark 1.3",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "muse-spark-1.3-contributor", displayName: "Muse Spark 1.3 Contributor",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "muse-spark-1.2", displayName: "Muse Spark 1.2",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "muse-spark-1.1", displayName: "Muse Spark 1.1",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "muse-spark-1.2-contributor", displayName: "Muse Spark 1.2 Contributor",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
    ]

    // MARK: MorphLLM

    static let morphLLMRecords: [Record] = [
        // Morph model feed and chat docs, 2026-12-26: each model takes images, tools and its own
        // effort band, and rejects other effort values. K3.1 Fast has a 256K window.
        Record(id: "morph-glm54", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-glm54-fast", displayName: "GLM-5.4 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-kimik31", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-kimik31-fast", displayName: "Kimi K3.1 Pro Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Seeded — appear in the model picker on first launch
        Record(id: "morph-kimik3", displayName: "Kimi K3 (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "morph-glm53-744b", displayName: "GLM-5.3 744B (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "morph-glm53flash", displayName: "GLM-5.3-Flash (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "morph-dsv4flash", displayName: "DeepSeek V4 Flash (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "auto", displayName: "Morph Auto",
               capabilities: [.streaming],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "morph-v3-large", displayName: "Morph v3 Large",
               capabilities: [.streaming],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "morph-v3-fast", displayName: "Morph v3 Fast",
               capabilities: [.streaming],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "morph-compactor", displayName: "Morph Compactor",
               capabilities: [.streaming],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-qwen4-35b-a3b", displayName: "Qwen4 35B A3B (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Morph general inference uses OpenAI chat messages, tools and effort controls.
        Record(id: "morph-dsv41flash-1214", displayName: "DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .vision, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-dsv41flash-1214-fast", displayName: "DeepSeek V4.1 Flash 1214 Ultrafast",
               capabilities: [.streaming, .vision, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-dsv41flash-1017-fast", displayName: "DeepSeek V4.1 Flash 1017 Ultrafast",
               capabilities: [.streaming, .vision, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Live on morphllm.com/api/models/json (verified 2026-09 / 2026-10-18):
        // `morph-dsv41flash` and `morph-dsv41flash-1017` are Morph's hosted copies of
        // DeepSeek-V4.1-Flash (0910 and 1017 snapshots); `morph-glm52-744b`,
        // `morph-kimik3-fast`, and `morph-dsv4flash-0731` are live variants absent from
        // the seeded lineup. Morph records intentionally claim streaming only — the
        // API is a code-edit surface without Jin's standard tool/reasoning controls.
        Record(id: "morph-dsv41flash", displayName: "DeepSeek V4.1 Flash (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-dsv41flash-1017", displayName: "DeepSeek V4.1 Flash 1017 (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-glm52-744b", displayName: "GLM-5.2 744B (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-kimik3-fast", displayName: "Kimi K3 Fast (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-dsv4flash-0731", displayName: "DeepSeek V4 Flash 0731 (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Morph Kimi K3.1 Abliterated (morphllm.com/blog/kimi-k3-1-abliterated + live feed,
        // 2026-11-23): 1,048,576 context / 1,048,576 output, text-only. Morph adapter
        // stays streaming-only without Jin's tool/reasoning controls.
        Record(id: "morph-kimik3-abliterated", displayName: "Kimi K3.1 Abliterated (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Morph December 2026 feed additions (morphllm.com/api/models/json + blog/amazon-ergo-abliterated):
        // streaming-only without Jin's tool/reasoning controls.
        Record(id: "morph-ergo-abliterated", displayName: "Amazon Ergo Abliterated (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "morph-ergo", displayName: "Amazon Ergo (Fast)",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: Baseten Model APIs

    // Official Model APIs catalog (docs.baseten.co/inference/model-apis/overview +
    // reasoning/vision pages, verified 2026-10-18). Context/output limits are Baseten's
    // live serving caps (not always the model-native maximum). Automatic KV-cache
    // discount → promptCaching on all seeded models. Reasoning wire shapes differ by
    // family — see BasetenRequestSupport.
    static let basetenRecords: [Record] = [
        // Official decision-models guide: System One scoring endpoint (blocked-adapter).
        Record(id: "decision-models/baseten-joey-2b-latest", displayName: "Joey 2B",
               capabilities: [],
               contextWindow: 16_384,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Z.ai GLM-5.4 (baseten.co/resources/changelog/glm-54-available-on-baseten/,
        // released 2026-12-01): 1M context, 262K max output, vision (`.videoInput` withheld
        // until live-probed), tools, always-on reasoning_effort low/high/max.
        Record(id: "zai-org/GLM-5.4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Seeded — Kimi K3 first so it is the default preferred model.
        Record(id: "moonshotai/Kimi-K3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // Kimi K3.1 Pro (docs.baseten.co/inference/model-apis/overview + reasoning.md):
        // 1,000k (1,000,000) context / 1,048k (1,048,576) max output, text+image (no video),
        // sampling parameters temperature/stop (no top_p), reasoning_effort none/low/high/max
        // (default max; `none` disables).
        Record(id: "moonshotai/Kimi-K3.1-Pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "moonshotai/Kimi-K2.7-Code", displayName: "Kimi K2.7 Code",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "moonshotai/Kimi-K2.6", displayName: "Kimi K2.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "thinkingmachines/inkling", displayName: "Inkling",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "thinkingmachines/inkling-small", displayName: "Inkling Small",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V4-Pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V4-Pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V4-Flash-0731", displayName: "DeepSeek V4 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4.1-Flash (Baseten Model APIs, hosted with the 2026-09-10 origin
        // release). Exact ID from baseten.co/library/deepseek-v41-flash. 1,048,576 ctx /
        // 32,768 max output (models.dev `baseten` — Baseten's serving cap, not the
        // model-native 384K). Text+image input, $0.03/M cached-input rate →
        // promptCaching. Effort band none/low/high/max (models.dev) → same arm as
        // V4-Pro-0813 in ModelCapabilityRegistry.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // DeepSeek-V4.1-Flash-Fast (Baseten Model APIs, released 2026-10-08):
        // Exact ID from docs.baseten.co/inference/model-apis/overview +
        // baseten.co/library/deepseek-v41-flash-fast. 1,048,576 context /
        // 131,072 max output (models.dev `baseten`), text+image input,
        // $0.14/M cached-input rate → promptCaching. Effort band none/high/max
        // (models.dev `baseten`; default high).
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-Fast", displayName: "DeepSeek V4.1 Flash Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // DeepSeek V4.1 Flash 1214 + 1214 Fast (models.dev `baseten`, 2026-12-14):
        // 1,048,576 / 262,144, text+image, tool calling, prompt caching, none/low/high/max.
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1214", displayName: "DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1214-Fast", displayName: "DeepSeek V4.1 Flash 1214 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // DeepSeek V4.1 Flash 1017 + 1017 Fast (docs.baseten.co/inference/model-apis/overview.md +
        // reasoning.md + vision.md + prompt-caching.md, updated 2026-10-19): both are now on
        // the published Baseten Supported Models table. 1,048,576 context / 262,144 max output,
        // text + image input, tool calling, automatic KV-cache discount, reasoning effort
        // none/high/max (default high).
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1017", displayName: "DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .high, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash-1017-Fast", displayName: "DeepSeek V4.1 Flash 1017 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .high, .max]),
               isFullySupported: true, isSeeded: true),
        // Reflection Beam 1.0 (docs.baseten.co/inference/model-apis/overview +
        // reasoning.md, added 2026-10-16): 1,048,576 context / 131,072 max output,
        // text-only, tool calling, automatic KV-cache discount. Always-on reasoning
        // (`enable_thinking=false` is NOT supported) with minimal/low/medium/high/xhigh/max
        // effort (default high).
        Record(id: "reflection/Beam-1.0", displayName: "Beam",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // Meta Muse Spark Open (docs.baseten.co/inference/model-apis/overview +
        // reasoning.md + vision.md, added 2026-10-16): 1,048,576 context /
        // 1,048,576 max output, text + image input, tool calling, automatic KV-cache
        // discount. Always-on reasoning (`enable_thinking=false` is NOT supported)
        // with low/medium/high/xhigh effort (default xhigh).
        Record(id: "meta-models/muse-spark-open", displayName: "Muse Spark Open",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        // NVIDIA Nemotron 3.5 Super VL 120B-A12B (docs.baseten.co/inference/model-apis/overview +
        // reasoning.md + vision.md, added 2026-10-16): 1,048,576 context / 1,048,576 max
        // output, text + image input, tool calling, automatic KV-cache discount.
        // Reasoning is OFF by default (`defaultEffort: .none`) and supports
        // none/minimal/low/medium/high/xhigh/max via `reasoning_effort` (`enable_thinking`
        // is NOT supported).
        Record(id: "nvidia/NVIDIA-Nemotron-3.5-Super-VL-120B-A12B", displayName: "Nemotron 3.5 Super VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: ReasoningEffort.none,
                   supportedEfforts: [.none, .minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        // GLM-5.3-Flash (Baseten Model APIs, 2026-08-26). Exact ID from models.dev
        // `baseten` + baseten.co/library/glm-53-flash. 1,048,576 / 131,072,
        // text+image, always-on low/high/max. No cached-input rate on the Baseten
        // card, so promptCaching is withheld. Video is not claimed.
        Record(id: "zai-org/GLM-5.3-Flash", displayName: "GLM 5.3 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        // GLM-5.3 / GLM-5.3-Fast / GLM-5.2 / GLM-5.2-Fast: docs.baseten.co/inference/model-apis/vision.md
        // explicitly lists all four under vision-supported models (Image input).
        Record(id: "zai-org/GLM-5.3", displayName: "GLM 5.3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.3-Fast", displayName: "GLM 5.3 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.2", displayName: "GLM 5.2",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-5.2-Fast", displayName: "GLM 5.2 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.8-2.4T-A95B", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        Record(id: "Qwen/Qwen3.8-27B", displayName: "Qwen3.8 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: true),
        Record(id: "meta/muse-spark-1.2", displayName: "Muse Spark 1.2",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "zai-org/GLM-4.7", displayName: "GLM 4.7",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 200_000,
               maxOutputTokens: 200_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "nvidia/NVIDIA-Nemotron-3-Ultra-550B-A55B", displayName: "Nemotron Ultra",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 202_000,
               maxOutputTokens: 202_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: true),
        Record(id: "openai/gpt-oss-120b", displayName: "OpenAI GPT 120B",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 128_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),

        // Additional Model API IDs returned by live GET /v1/models (verified against
        // the Baseten account model list + models.dev / OpenRouter metadata, 2026-07-29).
        // Not on the published overview table, so they are catalog-enriched
        // rather than first-launch seeds — full support when the user adds them.
        //
        // Mercury 2 (Inception dLLM): 128k context / 50k output, text-only, tool calling,
        // tunable reasoning via reasoning_effort low/medium/high (OpenRouter also lists
        // "none"). Cached-input pricing on OpenRouter → promptCaching.
        Record(id: "inception/mercury-2", displayName: "Mercury 2",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 128_000,
               maxOutputTokens: 50_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // SID-1 (SID AI agentic retrieval): specialized search/retrieval model exposed
        // on Baseten Model APIs as `sid/sid-1`. Baseten has not published a dedicated
        // context/effort matrix for this slug — keep text + tools only, conservative
        // 128k window, no reasoning/vision claims until docs confirm them.
        Record(id: "sid/sid-1", displayName: "SID-1",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
    ]

    // MARK: Modal Shared API

    // These IDs are recognized when Fetch / Add Endpoint actually returns them.
    // They are NOT first-launch seeds: a proxy token only reaches the endpoints
    // that workspace deployed (or Shared Endpoints the token is allowed to hit).
    // modal.com/docs/guide/endpoints — one token, many endpoint URLs.
    static let modalRecords: [Record] = [
        // Qwen4 35B A3B (Modal Shared Endpoints, released Dec 2026):
        // 1M context, text+image (`.videoInput` withheld until live-probed), tools,
        // reasoning effort none/low/high/xhigh.
        Record(id: "Qwen/Qwen4-35B-A3B", displayName: "Qwen4 35B A3B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // Z.ai GLM-5.4 (modal.com/library/zai/glm-5-4.md, released Nov 2026):
        // 1M context, text + image (`.videoInput` withheld until live-probed), tools,
        // always-on reasoning_effort low/high/max. Max output unpublished -> nil.
        Record(id: "zai-org/GLM-5.4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Thinking Machines Inkling 2 Small (modal.com/library/thinking-machines/inkling-2-small):
        // 1,048,576 / 131,072, text+image, tools, cached input ($0.03/M), adjustable effort
        // none/minimal/low/medium/high (default)/max.
        Record(id: "thinkingmachines/inkling-2-small", displayName: "Inkling 2 Small",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .minimal, .low, .medium, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Kimi K3: 2.8T MoE with native vision and a 1M window (config.json
        // max_length 1048576). Reasoning is effort-controlled, not a true toggle.
        Record(id: "moonshotai/Kimi-K3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        // Kimi K3.1 Pro (Modal Shared Endpoints, changelog 2026-11-04 +
        // supported-models page): text+image input, 1M-token context,
        // cached-input pricing ($0.20/M) → promptCaching. Moonshot publishes a
        // thinking-only low/high/max ladder for K3.1 Pro; max output mirrors
        // the other gateways' catalog entries at 131,072.
        Record(id: "moonshotai/Kimi-K3.1-Pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max, supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "zai-org/GLM-5.3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        // GLM-5.3-Flash (Modal Shared Endpoint, library 2026-08-28):
        // modal.com/library/zai/glm-5-3-flash + /endpoints?model=zai-org/GLM-5.3-Flash.
        // Specs on that page: 1M context, text+image+video modalities, cached-prompt
        // pricing, OpenAI-compatible. Video is listed — not claimed (no live frame
        // probe). maxOutputTokens is not published on the Modal card → nil.
        // Effort band is not on the Modal page; use the official Flash band
        // low/high/max, always-on (docs.z.ai/guides/vlm/glm-5.3-flash) so we do
        // not send `none`.
        Record(id: "zai-org/GLM-5.3-Flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/DeepSeek-V4-Pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek-ai/DeepSeek-V4-Flash-0731", displayName: "DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/Nemotron-3.5-Lightning", displayName: "Nemotron 3.5 Lightning",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Qwen3.8-2.4T-A95B (Modal Shared Endpoint, announced 2026-08-12): the
        // open-weight Max-class text model, NOT Alibaba Cloud's multimodal
        // `qwen3.8-max`. Exact HF repo ID is what Modal's library page and
        // `/endpoints?model=Qwen/Qwen3.8-2.4T-A95B` publish. Text-only — the HF
        // card and Modal copy both say multimodal input is unsupported (cloud
        // Qwen3.8-Max adds vision / non-thinking / built-in tools on top of
        // these weights). Thinking cannot be disabled; `reasoning_effort` is
        // only low / medium / xhigh (xhigh default). Context is Modal's 1M
        // Shared Endpoint window (HF native 262,144, extensible to 1,010,000;
        // OpenRouter lists 1,000,000 for the same weights). maxOutputTokens is
        // the HF "Reasoning Content" generation ceiling of 262,144 — the 131,072
        // figure is the recommended *final* answer budget when a runtime splits
        // the two, which Chat Completions `max_tokens` does not.
        Record(id: "Qwen/Qwen3.8-2.4T-A95B", displayName: "Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        // Thinking Machines Inkling, NVFP4 build. Note the ID differs from the
        // `thinkingmachines/inkling` slug other providers use — catalog lookup is by
        // exact ID, so this one must stay verbatim. Text + image + audio input per
        // models.dev's Modal entry; 1M context / 256k output.
        Record(id: "thinkingmachines/Inkling-NVFP4", displayName: "Inkling",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Modal library (modal.com/library, fetched 2026-09-20) also lists these —
        // cataloged so a Shared Endpoint token that exposes them resolves metadata.
        // DeepSeek-V4.1-Flash (2026-09-10 origin release): 1M ctx, text+image,
        // thinking always-on; effort band none/low/high/max per the Baseten card
        // (Modal publishes no effort matrix — the `.modal` arm reuses that band).
        Record(id: "deepseek-ai/DeepSeek-V4.1-Flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-oss-120b", displayName: "GPT-OSS 120B",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 131_072,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemma-4-31b-it", displayName: "Gemma 4 31B IT",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Modal library additions (modal.com/library/meta/muse-spark-open,
        // modal.com/library/qwen/qwen3-8-max-vl, modal.com/library/zai/glm-5-3-flash-nvfp4
        // + models.dev `modal`, 2026-10-16..20):
        // - meta-models/Muse-Spark-Open-816B-A42B: 1,048,576 context / 131,072 output,
        //   text+image, tools, cached input, always-on reasoning low/medium/high/xhigh
        //   (default xhigh).
        // - Qwen/Qwen3.8-Max-VL-Thinking: 1,000,000 context / 262,144 output,
        //   text+image, tools, cached input, always-on reasoning low/medium/xhigh
        //   (default xhigh).
        // - nvidia/GLM-5.3-Flash-NVFP4: 1,048,576 context, text+image, tools,
        //   cached input ($0.014/M), always-on reasoning low/high/max (default max).
        Record(id: "meta-models/Muse-Spark-Open-816B-A42B", displayName: "Muse Spark Open",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "Qwen/Qwen3.8-Max-VL-Thinking", displayName: "Qwen3.8-Max VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/GLM-5.3-Flash-NVFP4", displayName: "GLM 5.3 Flash NVFP4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
    ]
}
