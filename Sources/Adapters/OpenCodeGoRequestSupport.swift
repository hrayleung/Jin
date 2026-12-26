import Foundation

extension OpenCodeGoAdapter {
    /// Header OpenCode Go requires on every inference request.
    /// https://opencode.ai/docs/go/ — a missing value is
    /// `400 {"type":"MissingSessionID"}` ("cannot be routed efficiently").
    /// Any stable opaque string is accepted; Jin sends the conversation id.
    static let sessionHeaderField = "x-opencode-session"

    /// Key probes are not part of a conversation. One stable id keeps those
    /// requests from being rejected before the gateway checks the key.
    static let keyValidationSessionID = "jin-opencode-go-key-validation"

    /// `User-Agent` plus the per-conversation session header.
    /// Go asks clients to identify themselves (`Jin/<version>`) instead of a
    /// generic HTTP-library name, and to keep `x-opencode-session` stable
    /// for the life of a conversation so routing and prompt cache stick.
    static func outboundHeaders(fallbackSessionID: String? = nil) -> [String: String] {
        var headers = ["User-Agent": openCodeGoUserAgent]
        if let sessionID = resolvedSessionID(fallback: fallbackSessionID) {
            headers[sessionHeaderField] = sessionID
        }
        return headers
    }

    static var openCodeGoUserAgent: String {
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmedNonEmpty
        if let version {
            return "Jin/\(version)"
        }
        return jinUserAgent
    }

    static func resolvedSessionID(fallback: String? = nil) -> String? {
        NetworkDebugLogScope.current?.conversationID?.trimmedNonEmpty
            ?? fallback?.trimmedNonEmpty
    }

    /// Models OpenCode Go serves via the Anthropic-style `/messages` endpoint
    /// (per opencode.ai/docs/go + models.dev `opencode-go` → `@ai-sdk/anthropic`).
    /// Besides Claude, OpenCode Go routes the MiniMax and Qwen families through
    /// `/messages`; everything else (DeepSeek, GLM, Kimi, MiMo, …) uses `/chat/completions`.
    /// Matched by exact ID (see `anthropicMessagesModelIDs`), never by prefix.
    static func usesAnthropicMessagesEndpoint(_ modelID: String) -> Bool {
        anthropicMessagesModelIDs.contains(modelID.lowercased())
    }

    static func inferenceBaseURL(for modelID: String, defaultBaseURL: String? = nil) -> String {
        switch modelID.lowercased() {
        case "qwen4-max":
            return "https://opencode.ai/inference/go/anthropic/v1"
        case "hy4-flash-free", "deepseek-v4.1-flash-fast", "glm-5.3-fast", "kimi-k3.1-pro-fast", "longcat-2.5",
             "kimi-k3.2-flash", "subq-savant-1.4", "subq-savant-1.5":
            return "https://opencode.ai/inference/go/openai/v1"
        default:
            return defaultBaseURL ?? hardcodedBaseURL
        }
    }

    /// Models OpenCode Go serves via the OpenAI Responses `/responses` endpoint (per
    /// opencode.ai/docs/go's endpoint table + models.dev `opencode-go` → `@ai-sdk/openai`):
    /// GPT-5.6 Luna, Grok 4.6, and Muse Spark 1.2 / 1.2 Contributor. Matched by exact ID
    /// (see `openAIResponsesModelIDs`), never by prefix. Muse Spark still matches so
    /// `validateAPIKey` probes `/responses`; `sendMessage` then forwards Muse IDs
    /// to `MetaAdapter` (see `usesMuseSparkResponsesEndpoint`). Grok 4.5 is not in this
    /// set — it stays on `/chat/completions`.
    static func usesOpenAIResponsesEndpoint(_ modelID: String) -> Bool {
        openAIResponsesModelIDs.contains(modelID.lowercased())
    }

    /// Muse Spark IDs that need Meta's encrypted-reasoning request/replay on
    /// `/responses`. Exact IDs from live Go `/models`.
    static func usesMuseSparkResponsesEndpoint(_ modelID: String) -> Bool {
        ModelCapabilityRegistry.isOpenCodeGoMuseSparkModelID(modelID.lowercased())
    }

    /// Whether this `/chat/completions` model accepts a caller-supplied `temperature`.
    /// Matched by exact ID (see `temperatureUnsupportedChatCompletionsModelIDs`).
    static func supportsCustomTemperature(_ modelID: String) -> Bool {
        !temperatureUnsupportedChatCompletionsModelIDs.contains(modelID.lowercased())
    }

    func buildOpenAIRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) throws -> URLRequest {
        var body: [String: Any] = [
            "model": modelID,
            "messages": try translateMessages(messages, modelID: modelID),
            "stream": streaming
        ]

        // Moonshot Kimi models on Go reject non-default temperatures with HTTP 400
        // ("invalid temperature: only 1 is allowed for this model"). Jin's assistant
        // default is 0.1, so always omit rather than force 1.0 — the gateway applies the
        // only legal value (and the mode-correct 1.0/0.6 pair for K2.5/K2.6).
        let supportsTemperature = Self.supportsCustomTemperature(modelID)
        if supportsTemperature, let temperature = controls.temperature {
            body["temperature"] = temperature
        }
        if let maxTokens = controls.maxTokens {
            body["max_tokens"] = maxTokens
        }
        let supportsTopP = !Self.topPUnsupportedChatCompletionsModelIDs.contains(modelID.lowercased())
        if supportsTopP, let topP = controls.topP {
            body["top_p"] = topP
        }

        // OpenCode Go's gateway is a strict OpenAI-compatible /chat/completions proxy that
        // rejects unknown top-level fields ("Extra inputs are not permitted"). The nested
        // {"reasoning": {"effort": …}} object is the OpenAI Responses-API / OpenRouter shape,
        // not a chat/completions field, so it 400s. Send the standard top-level
        // `reasoning_effort` STRING instead. These models (GLM, DeepSeek, Kimi, MiMo) reason
        // by default, so to disable we omit the field entirely rather than send an
        // unsupported value — `reasoning_content` still streams back in the response.
        // GLM-5.3 and Ox Alpha Free cannot disable thinking, so a disabled/legacy Off
        // control is sent as `low` rather than omitted (default max).
        // LongCat and Iceman Contributor Free have no published effort band on Go
        // (`reasoning_options: []`) and their catalog entries keep `reasoningConfig` nil;
        // do not emit `reasoning_effort` for them.
        let lowerModelID = modelID.lowercased()
        let omitReasoningEffort = lowerModelID == "longcat-2.0"
            || lowerModelID == "longcat-2.5"
            || lowerModelID == "longcat-2.5-free"
            || lowerModelID == "iceman-contributor-free"

        if lowerModelID == "deepseek-v4.1-flash-fast", let reasoning = controls.reasoning {
            body["reasoning_effort"] = reasoning.enabled && reasoning.effort != .some(.none)
                ? mapReasoningEffort(reasoning.effort ?? .high, modelID: modelID) : "none"
        } else if ["hy4", "hy4-flash-free"].contains(lowerModelID), let reasoning = controls.reasoning {
            body["reasoning_effort"] = reasoning.enabled && reasoning.effort != .some(.none)
                ? "high" : "none"
        } else if omitReasoningEffort {
            // Leave thinking to the gateway default.
        } else if Self.usesAlwaysOnLowHighMaxReasoningEffort(modelID) {
            let effort: ReasoningEffort
            if let reasoning = controls.reasoning, reasoning.enabled, let requested = reasoning.effort, requested != ReasoningEffort.none {
                effort = requested
            } else if let reasoning = controls.reasoning, !reasoning.enabled || reasoning.effort == ReasoningEffort.none {
                effort = .low
            } else {
                effort = ModelCatalog.entry(for: modelID, provider: .opencodeGo)?.reasoningConfig?.defaultEffort ?? .max
            }
            body["reasoning_effort"] = mapReasoningEffort(effort, modelID: modelID)
        } else if let reasoning = controls.reasoning,
           reasoning.enabled,
           let effort = reasoning.effort,
           effort != .none {
            body["reasoning_effort"] = mapReasoningEffort(effort, modelID: modelID)
        }

        var toolObjects: [[String: Any]] = []

        if controls.webSearch?.enabled == true,
           ModelCapabilityRegistry.supportsWebSearch(for: providerConfig.type, modelID: modelID) {
            toolObjects.append(buildWebSearchTool(from: controls.webSearch))
        }

        if !tools.isEmpty, let functionTools = translateTools(tools) as? [[String: Any]] {
            toolObjects.append(contentsOf: functionTools)
        }

        if !toolObjects.isEmpty {
            body["tools"] = toolObjects
        }

        for (key, value) in controls.providerSpecific {
            // Never let a custom param reintroduce the nested `reasoning` object the strict
            // gateway rejects (HTTP 400); reasoning is controlled via `reasoning_effort` above.
            guard key != "reasoning" else { continue }
            // Same for temperature on fixed-temp models — a stale providerSpecific value
            // would re-trigger the gateway's "only 1 is allowed" 400.
            if !supportsTemperature, key == "temperature" { continue }
            if !supportsTopP, key == "top_p" { continue }
            body[key] = value.value
        }

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(Self.inferenceBaseURL(for: modelID))/chat/completions"),
            apiKey: apiKey,
            body: body,
            additionalHeaders: Self.outboundHeaders()
        )
    }

    /// Exact IDs whose thinking cannot be turned off and whose `reasoning_effort`
    /// band is low/high/max. Off maps to `low`.
    static func usesAlwaysOnLowHighMaxReasoningEffort(_ modelID: String) -> Bool {
        switch modelID.lowercased() {
        case "glm-5.4", "glm-5.3", "glm-5.3-fast", "glm-5.3-flash", "ox-alpha-free",
             "kimi-k3.1-pro", "kimi-k3.1-pro-fast", "kimi-k3.2-flash":
            return true
        default:
            return false
        }
    }

    private func translateMessages(_ messages: [Message], modelID: String) throws -> [[String: Any]] {
        let includeVideo = modelSupportsVideoInput(providerConfig: providerConfig, modelID: modelID)
        // DeepSeek vision IDs restrict images to user messages (api-docs.deepseek.com/guides/vision).
        let visionUserImagesOnly = modelID.lowercased() == "deepseek-v4-flash-vision-exp"
            || modelID.lowercased() == "deepseek-v4.1-flash"
            || modelID.lowercased() == "deepseek-v4.1-flash-fast"
        return try translateMessagesToOpenAIFormat(messages) { message in
            try translateNonToolMessage(
                message,
                includeVideo: includeVideo,
                includeImages: !visionUserImagesOnly || message.role == .user
            )
        }
    }

    private func translateNonToolMessage(
        _ message: Message,
        includeVideo: Bool,
        includeImages: Bool
    ) throws -> [String: Any] {
        let split = splitContentParts(
            message.content,
            includeImages: includeImages,
            includeAudio: true,
            includeVideo: includeVideo
        )

        var dict: [String: Any] = ["role": message.role.rawValue]

        switch message.role {
        case .system:
            dict["content"] = split.visible

        case .user:
            if split.hasRichUserContent {
                dict["content"] = try translateUserContentPartsToOpenAIFormat(
                    message.content,
                    videoPartBuilder: includeVideo ? openAIInputVideoPart : nil
                )
            } else {
                dict["content"] = split.visible
            }

        case .assistant:
            let hasToolCalls = (message.toolCalls?.isEmpty == false)
            if split.visible.isEmpty {
                dict["content"] = hasToolCalls ? NSNull() : ""
            } else {
                dict["content"] = split.visible
            }

            if !split.thinking.isEmpty {
                dict["reasoning_content"] = split.thinking
            }

            if let toolCalls = message.toolCalls, !toolCalls.isEmpty {
                dict["tool_calls"] = translateToolCallsToOpenAIFormat(toolCalls)
            }

        case .tool:
            dict["content"] = split.visible
        }

        return dict
    }

    private func mapReasoningEffort(_ effort: ReasoningEffort, modelID: String) -> String {
        switch modelID.lowercased() {
        case "glm-5.4", "glm-5.3", "glm-5.3-flash", "ox-alpha-free", "kimi-k3.1-pro":
            // Official band is low/high/max (default max). Disabled thinking is
            // no longer supported and maps to `low`. Medium is not a valid wire
            // value — fold it to high.
            switch effort {
            case .none, .minimal, .low:
                return "low"
            case .medium, .high:
                return "high"
            case .xhigh, .max:
                return "max"
            }
        case "glm-5.2":
            // GLM-5.2 exposes only `high` and `max` (its native default). Honor `max` rather
            // than clamping it to `high` like the shared none/low/medium/high mapping does,
            // and never emit the invalid `low`/`medium` strings for it. The model's selectable
            // efforts are already restricted to [.high, .max] in ModelCapabilityRegistry.
            return (effort == .max || effort == .xhigh) ? "max" : "high"
        case "deepseek-v4-pro", "deepseek-v4-flash", "deepseek-v4-flash-vision-exp", "deepseek-v4.1-flash":
            // Official DeepSeek V4 OpenAI format is low/high/max. On V4 Pro, xhigh/max
            // map to max and everything else maps to high (api-docs.deepseek.com
            // thinking_mode, 2026-08). The Go UI band is already [.high, .max].
            return (effort == .max || effort == .xhigh) ? "max" : "high"
        case "hy3", "hy3-preview":
            // Hy3 accepts only `low`/`high`; the shared mapper would emit an invalid "medium"
            // for an effort inherited from another model that bypassed the registry's clamp.
            return (effort == .minimal || effort == .low) ? "low" : "high"
        case "hy4-preview":
            // Hy4 preview on Go: only `high` is a verified wire value. `low` is Hy3's
            // extra rung and is unverified here; fold everything enabled to `high`.
            return "high"
        default:
            // Declared bands (catalog record / live fetch) and registry sets are
            // provider-published truth, so normalize against them first and emit
            // the surviving wire string — e.g. beam-free, space-bunny-free,
            // space-bunny, and cat-jam-free accept low…max, which the generic
            // low/medium/high collapse would fold to "high".
            return ModelCapabilityRegistry.normalizedReasoningEffort(
                effort,
                for: .opencodeGo,
                modelID: modelID,
                declaredEfforts: OpenAICompatibleReasoningSupport.declaredReasoningEfforts(
                    providerConfig: providerConfig,
                    modelID: modelID
                )
            ).rawValue
        }
    }

    private func buildWebSearchTool(from controls: WebSearchControls?) -> [String: Any] {
        var tool: [String: Any] = ["type": "web_search"]

        if let limit = controls?.maxUses, limit > 0 {
            tool["limit"] = limit
        }

        if let location = controls?.userLocation,
           let userLocation = buildUserLocation(location) {
            tool["user_location"] = userLocation
        }

        return tool
    }

    private func buildUserLocation(_ location: WebSearchUserLocation) -> [String: Any]? {
        var userLocation: [String: Any] = ["type": "approximate"]

        if let country = normalizedWebSearchLocationField(location.country) {
            userLocation["country"] = country
        }
        if let region = normalizedWebSearchLocationField(location.region) {
            userLocation["region"] = region
        }
        if let city = normalizedWebSearchLocationField(location.city) {
            userLocation["city"] = city
        }

        return userLocation.count > 1 ? userLocation : nil
    }

    private func normalizedWebSearchLocationField(_ value: String?) -> String? {
        value?.trimmedNonEmpty
    }
}
