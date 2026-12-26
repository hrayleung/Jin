import Foundation

// MARK: - Databricks Foundation Model APIs

extension ModelCatalog {
    /// Databricks Model Serving (Foundation Model APIs) catalog.
    ///
    /// Databricks is workspace-scoped: each user points Jin at their own workspace host
    /// (for example `https://dbc-xxxx.cloud.databricks.com/serving-endpoints`) and the real
    /// set of available endpoints is discovered dynamically via
    /// `GET /api/2.0/serving-endpoints`. These records seed a representative set of the
    /// Databricks-hosted, pay-per-token foundation models and provide rich capability
    /// metadata (vision / reasoning / tools) for the ones a workspace commonly exposes.
    ///
    /// The serving-endpoint name is the OpenAI `model` value (for example
    /// `databricks-claude-sonnet-4-6`). Reasoning models accept `reasoning_effort`
    /// (`low`/`medium`/`high`). Model IDs and availability change per workspace and over
    /// time, so unseeded/unknown IDs fall back to conservative heuristics in the adapter.
    ///
    /// Verified against the Databricks "Databricks-hosted foundation models" supported-models
    /// docs (AWS/Azure/GCP), 2026-07.
    static let databricksRecords: [Record] = [
        // Unity Gateway only (supported-models and query-reasoning pages, 2026-12-26). Claude 5.6 is
        // documented for Chat Completions, but its effort setting only for the Messages API, so no
        // effort is sent and the model uses its `medium` default.
        Record(id: "system.ai.claude-opus-5-6", displayName: "Claude Opus 5.6",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "system.ai.claude-sonnet-5-6", displayName: "Claude Sonnet 5.6",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "system.ai.gemini-helium", displayName: "Gemini Helium",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Databricks supported-models, limits and reasoning pages, 2026-12-22. New models are
        // published as Unity Gateway model services (`system.ai.*`); some also keep a
        // `databricks-*` serving endpoint.
        Record(id: "databricks-deepseek-v4-1-flash-1214", displayName: "DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "system.ai.deepseek-v4-1-flash-1214", displayName: "DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-deepseek-v4-1-flash-1214-fast", displayName: "DeepSeek V4.1 Flash 1214 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 393_216,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "system.ai.deepseek-v4-1-flash-1214-fast", displayName: "DeepSeek V4.1 Flash 1214 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 393_216,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-deepseek-v4-1-flash-1017-fast", displayName: "DeepSeek V4.1 Flash 1017 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "system.ai.deepseek-v4-1-flash-1017-fast", displayName: "DeepSeek V4.1 Flash 1017 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-glm-5-4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "system.ai.glm-5-4", displayName: "GLM-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Responses API only, like the GPT-6.2 model services. The default effort is unpublished.
        Record(id: "system.ai.gpt-6-3-astra", displayName: "GPT-6.3 Astra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "system.ai.gemini-4-carbon", displayName: "Gemini 4 Carbon",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Documented only on the Anthropic Messages API, which DatabricksAdapter doesn't speak.
        Record(id: "system.ai.claude-fable-5-2", displayName: "Claude Fable 5.2",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Unity Gateway (supported-models.md + query-reason-models.md, 2026-12-04):
        // Amazon Ergo 1.0 is Unity Gateway only (`databricks-amazon-ergo-1-0` is unsupported).
        // Text-only input, Chat Completions, streaming, function calling, always-on
        // reasoning with `low`/`medium` (default)/`high`/`xhigh`/`max` (`none` rejected).
        Record(id: "system.ai.amazon-ergo-1-0", displayName: "Amazon Ergo 1.0",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Unity Gateway (supported-models.md + query-reason-models.md, 2026-11-25):
        // Gemini 4 Neon is Unity Gateway only (`databricks-gemini-4-neon` is unsupported).
        // Always-on reasoning with `low`/`medium` (default)/`high`; `none`/`minimal` rejected.
        // Databricks chat adapter sends text + image_url only (audio/video omitted).
        Record(id: "system.ai.gemini-4-neon", displayName: "Gemini 4 Neon",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Unity Gateway & FMAPI (supported-models.md + query-reason-models.md, 2026-11-25):
        // Kimi K3.1 Pro Fast shares Kimi K3.1 Pro's 1,048,576 context and hybrid reasoning
        // (`none`/`low`/`high`/`max`, default `max`).
        Record(id: "system.ai.kimi-k3-1-pro-fast", displayName: "Kimi K3.1 Pro Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-kimi-k3-1-pro-fast", displayName: "Kimi K3.1 Pro Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Unity Gateway documents only text input and does not list Hydrogen effort controls.
        Record(id: "system.ai.gemini-4-hydrogen", displayName: "Gemini 4 Hydrogen",
               capabilities: [.streaming],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Official supported-models, foundation-model-apis/limits, query-reason-models
        // (2026-11-05): hybrid reasoning, none/low/high/max, default max.
        Record(id: "databricks-kimi-k3-1-pro", displayName: "Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // MARK: Seeded — appear in the model picker on first launch

        // Anthropic Claude — exposed as vision chat models. Reasoning is intentionally omitted:
        // Databricks Claude hybrid reasoning is enabled with `thinking`/`budget_tokens`, not the
        // `reasoning_effort` the OpenAI-compatible adapter emits, so an effort control here would
        // send the wrong request shape. (The AI Gateway anthropic path routes through
        // AnthropicAdapter, which handles thinking natively.)
        Record(id: "databricks-claude-sonnet-4-6", displayName: "Claude Sonnet 4.6",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Databricks documents Opus 5 with a 1M context window (unlike the conservative
        // 200K the older Claude endpoints here carry).
        Record(id: "databricks-claude-opus-5", displayName: "Claude Opus 5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Claude Opus 5.5 (Databricks supported-models docs, updated 2026-09-24):
        // `databricks-claude-opus-5-5`, text+image input, reasoning effort
        // low/medium/high/xhigh/max with `medium` default and reasoning that
        // cannot be disabled. Context/output match Anthropic's published limits.
        Record(id: "databricks-claude-opus-5-5", displayName: "Claude Opus 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "databricks-claude-opus-4-8", displayName: "Claude Opus 4.8",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),

        // OpenAI GPT-OSS (reasoning, text-only)
        Record(id: "databricks-gpt-oss-120b", displayName: "GPT-OSS 120B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),

        // Google Gemini (vision + reasoning)
        Record(id: "databricks-gemini-3-1-pro", displayName: "Gemini 3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),

        // Alibaba Qwen (reasoning, text-only)
        Record(id: "databricks-qwen35-122b-a10b", displayName: "Qwen3.5 122B A10B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 256_000,
               maxOutputTokens: 8_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),

        // Meta Llama (vision, no reasoning)
        Record(id: "databricks-llama-4-maverick", displayName: "Llama 4 Maverick",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "databricks-meta-llama-3-3-70b-instruct", displayName: "Llama 3.3 70B Instruct",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),

        // Google Gemma (vision, no reasoning)
        Record(id: "databricks-gemma-3-12b", displayName: "Gemma 3 12B",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),

        // Unity Gateway model service names from the November 17 release.
        Record(id: "system.ai.gpt-6-2-astra", displayName: "GPT-6.2 Astra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),
        Record(id: "system.ai.gpt-6-2-sol", displayName: "GPT-6.2 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: true),

        // MARK: Catalog-only — recognized when fetched from the workspace

        // Anthropic Claude
        Record(id: "databricks-claude-fable-5-1", displayName: "Claude Fable 5.1",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-claude-fable-5", displayName: "Claude Fable 5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Claude Fable 5.2 (Databricks supported-models page, updated 2026-11-10):
        // endpoint `databricks-claude-fable-5-2`. Same catalog-only treatment as
        // the Fable 5.1 row — Databricks routes Claude through its Anthropic
        // Messages surface, which Jin's chat-completions DatabricksAdapter does
        // not use; upstream window/output mirror the Fable family (1M / 128K).
        Record(id: "databricks-claude-fable-5-2", displayName: "Claude Fable 5.2",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Claude Sonnet 5.5 (Databricks supported-models docs, 2026-09-29): endpoint
        // `databricks-claude-sonnet-5-5`, "Supported inputs: text", tool use "through the
        // Anthropic Messages API". Databricks publishes no context window, output limit or
        // effort band for it (absent from the reasoning and region pages too), and routes
        // Opus 5.5 / Fable 5.1 through `/serving-endpoints/anthropic/v1/messages`, which
        // Jin's chat-completions `DatabricksAdapter` does not use — so this is a
        // conservative catalog-only row (text + tools, the unknown-model default window)
        // pending a live probe, not a supported one.
        Record(id: "databricks-claude-sonnet-5-5", displayName: "Claude Sonnet 5.5",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Claude Haiku 5.5 (Databricks supported-models docs, published 2026-10-07):
        // endpoint `databricks-claude-haiku-5-5`. Inputs text and image. Tool use is
        // "through the Anthropic Messages API", which `DatabricksAdapter` chat
        // completions does not speak — same catalog-only posture as Sonnet 5.5.
        // Effort is only low/medium/high (omitted → medium; reasoning can be
        // disabled). Context window and max output are unpublished, so the window
        // stays the unknown-model default and no output cap is recorded. Not added
        // to `DatabricksGateway.curatedAnthropicModels` (that list is fully
        // supported BYOK vision chat, and this row is not).
        Record(id: "databricks-claude-haiku-5-5", displayName: "Claude Haiku 5.5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort,
                   defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]
               ),
               isFullySupported: false, isSeeded: false),
        Record(id: "databricks-claude-sonnet-5", displayName: "Claude Sonnet 5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-claude-sonnet-4-5", displayName: "Claude Sonnet 4.5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-claude-opus-4-7", displayName: "Claude Opus 4.7",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-claude-opus-4-6", displayName: "Claude Opus 4.6",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-claude-opus-4-5", displayName: "Claude Opus 4.5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-claude-haiku-4-5", displayName: "Claude Haiku 4.5",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),

        // OpenAI GPT
        Record(id: "databricks-gpt-6-astra", displayName: "GPT-6 Astra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Catalog-only — `databricks-gpt-6-sol` / `databricks-gpt-6-luna` (Databricks
        // supported-models docs, updated 2026-09-22) are Responses-API-only
        // endpoints; Jin's Databricks adapter posts to `chat/completions`, so they
        // are not selectable until a Responses path exists.
        Record(id: "databricks-gpt-6-sol", displayName: "GPT-6 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "databricks-gpt-6-luna", displayName: "GPT-6 Luna",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        // Catalog-only — `databricks-gpt-6-1-sol` (Databricks supported-models docs,
        // updated 2026-10-02) is also a Responses-API-only endpoint (text+image
        // input, OpenAI's 1,050,000 / 128,000 envelope, reasoning band low..max
        // with no `none`/`minimal`); same chat/completions blocker as the rows above.
        Record(id: "databricks-gpt-6-1-sol", displayName: "GPT-6.1 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: false, isSeeded: false),
        // GPT-6.1 Terra (docs.databricks.com supported-models + query-reason-models,
        // updated 2026-10-26): endpoint `databricks-gpt-6-1-terra` (`system.ai.gpt-6-1-terra`),
        // pay-per-token + priority pay-per-token. Unlike `databricks-gpt-6-1-sol`, this model
        // is supported on the Chat Completions API (`reasoning_effort` accepted values:
        // `none`, `low`, `medium`, `high`, `xhigh`, `max`; `minimal` is rejected). Text + image
        // input, function calling, 1,050,000 context / 128,000 max output.
        Record(id: "databricks-gpt-6-1-terra", displayName: "GPT-6.1 Terra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.none, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-oss-20b", displayName: "GPT-OSS 20B",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-6-sol", displayName: "GPT-5.6 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-6-terra", displayName: "GPT-5.6 Terra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-6-luna", displayName: "GPT-5.6 Luna",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // Google Gemini
        // Gemini 4 Argon (docs.databricks.com/aws/en/machine-learning/foundation-model-apis/supported-models,
        // updated 2026-10-16): endpoint `databricks-gemini-4-argon`, pay-per-token.
        // Upstream context window 1,048,576 / max output 65,536, text + image input
        // (`DatabricksAdapter` encodes text + image_url only), reasoning via
        // `reasoning_effort` low/medium/high (default medium), function calling,
        // structured outputs.
        Record(id: "databricks-gemini-4-argon", displayName: "Gemini 4 Argon",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Gemini 4 Carbon (Databricks supported-models page, updated 2026-11-10;
        // Vertex GA 2026-11-10): endpoint `databricks-gemini-4-carbon`,
        // pay-per-token. Same upstream 1,048,576 / 65,536 envelope and
        // low/medium/high (default medium) thinkingLevel band as Argon —
        // Databricks docs state Gemini limits match the origin provider.
        Record(id: "databricks-gemini-4-carbon", displayName: "Gemini 4 Carbon",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Gemini 4 Hydrogen GA'd on Vertex 2026-11-12 but is NOT yet listed on
        // the Databricks supported-models page (last updated 2026-11-10) —
        // deliberately not cataloged until the endpoint name is published.
        Record(id: "databricks-gemini-3-8-flash", displayName: "Gemini 3.8 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gemini-3-7-flash", displayName: "Gemini 3.7 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gemini-3-5-flash", displayName: "Gemini 3.5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gemini-3-1-flash-lite", displayName: "Gemini 3.1 Flash Lite",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 1_048_576,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gemini-2-5-pro", displayName: "Gemini 2.5 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gemini-2-5-flash", displayName: "Gemini 2.5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // Meta Llama
        Record(id: "databricks-meta-llama-3-1-8b-instruct", displayName: "Llama 3.1 8B Instruct",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),

        // Alibaba Qwen
        Record(id: "databricks-qwen3-next-80b-a3b-instruct", displayName: "Qwen3 Next 80B A3B Instruct",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 262_144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),

        // Zhipu GLM
        Record(id: "databricks-glm-5-3", displayName: "GLM-5.3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-glm-5-3-flash", displayName: "GLM-5.3-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4.1 Flash (docs.databricks.com "Databricks-hosted foundation
        // models" — added to the page 2026-09-11, pay-per-token). Endpoint
        // `databricks-deepseek-v4-1-flash`, inputs text+image, reasoning with
        // adjustable reasoning_effort. Docs publish no context cap for this
        // endpoint — model-native 1,048,576 used; output cap unpublished → omitted.
        Record(id: "databricks-deepseek-v4-1-flash", displayName: "DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4.1 Flash 1017 (docs.databricks.com/aws/en/machine-learning/
        // foundation-model-apis/supported-models, added 2026-10-20): pay-per-token
        // endpoint `databricks-deepseek-v4-1-flash-1017`, text + image input,
        // adjustable `reasoning_effort` (including `"none"` to disable reasoning),
        // function calling, structured outputs.
        Record(id: "databricks-deepseek-v4-1-flash-1017", displayName: "DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // xAI Grok
        // Grok 4.7 (docs.databricks.com/aws/en/machine-learning/foundation-model-apis/supported-models,
        // updated 2026-10-16): endpoint `databricks-grok-4-7`, pay-per-token.
        // Supported inputs: text + image. Supported features: always-on reasoning
        // ("reasoning is built into the model and cannot be disabled; use
        // reasoning_effort set to low, medium, high, or xhigh to control reasoning
        // depth"), function calling, structured outputs.
        Record(id: "databricks-grok-4-7", displayName: "Grok 4.7",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-grok-4-6", displayName: "Grok 4.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 500_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // MARK: Remaining pay-per-token endpoints
        // docs.databricks.com supported-models page (last updated 2026-09-15,
        // fetched 2026-09-20). For OpenAI/Gemini/Anthropic endpoints Databricks
        // says context window and max output match the upstream provider's
        // published values; reasoning endpoints accept reasoning_effort
        // (low/medium/high). Embedding and image-generation endpoints
        // (bge-large-en, gte-large-en, qwen3-embedding-0-6b,
        // gemini-3-1-flash-image, gemini-3-pro-image) are intentionally omitted —
        // no Jin surface.

        // Anthropic Claude
        Record(id: "databricks-claude-sonnet-4", displayName: "Claude Sonnet 4",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-claude-opus-4-1", displayName: "Claude Opus 4.1",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 200_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),

        // OpenAI GPT
        Record(id: "databricks-gpt-5-5", displayName: "GPT-5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-5-pro", displayName: "GPT-5.5 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-4", displayName: "GPT-5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-4-mini", displayName: "GPT-5.4 Mini",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-4-nano", displayName: "GPT-5.4 Nano",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-3-codex", displayName: "GPT-5.3 Codex",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-2", displayName: "GPT-5.2",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-1", displayName: "GPT-5.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5", displayName: "GPT-5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-mini", displayName: "GPT-5 Mini",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gpt-5-nano", displayName: "GPT-5 Nano",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 400_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // Google Gemini
        Record(id: "databricks-gemini-3-6-flash", displayName: "Gemini 3.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gemini-3-5-flash-lite", displayName: "Gemini 3.5 Flash Lite",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-gemini-3-flash", displayName: "Gemini 3 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // DeepSeek
        Record(id: "databricks-deepseek-v4-pro-0813", displayName: "DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-deepseek-v4-flash-0731", displayName: "DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // Zhipu GLM-5.2 (202,752 context on the upstream model card)
        Record(id: "databricks-glm-5-2", displayName: "GLM-5.2",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 202_752,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // Moonshot Kimi K3 + Thinking Machines Inkling
        Record(id: "databricks-kimi-k3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "databricks-inkling", displayName: "Inkling",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // Catalog-only — `databricks-gemini-3-1-flash-image` /
        // `databricks-gemini-3-pro-image` (Databricks supported-models docs,
        // updated 2026-09-24) are image-generation endpoints: text+image in,
        // generated images out, no function calling. Jin's Databricks adapter
        // posts to `chat/completions` and has no image-output path
        // (blocked-adapter). `databricks-geos` is a geospatial product, not a
        // model endpoint, and the bge/gte/qwen3-embedding IDs are embeddings —
        // all outside the text-chat catalog.
        Record(id: "databricks-gemini-3-1-flash-image", displayName: "Gemini 3.1 Flash Image",
               capabilities: [.vision, .imageGeneration],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "databricks-gemini-3-pro-image", displayName: "Gemini 3 Pro Image",
               capabilities: [.vision, .imageGeneration],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
    ]
}
