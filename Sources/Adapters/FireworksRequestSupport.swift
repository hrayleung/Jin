import Foundation

extension FireworksAdapter {
    func buildRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) throws -> URLRequest {
        var body: [String: Any] = [
            "model": modelID,
            "messages": try translateMessages(messages),
            "stream": streaming
        ]

        if streaming {
            // Request a trailing usage chunk so input/output token counts populate.
            body["stream_options"] = ["include_usage": true]
        }

        if let temperature = controls.temperature {
            body["temperature"] = temperature
        }
        if let maxTokens = controls.maxTokens {
            body["max_tokens"] = maxTokens
        }
        if let topP = controls.topP {
            body["top_p"] = topP
        }

        let isMiniMaxM2FamilyModel = isFireworksMiniMaxM2FamilyModel(modelID)
        let isDeepSeekV4ProModel = isFireworksDeepSeekV4ProModel(modelID)
        let isDeepSeekV4GAModel = isFireworksDeepSeekV4GAModel(modelID)
        let isGLM53Model = isFireworksGLM53Model(modelID)
        let isMuseSparkOpenModel = isFireworksMuseSparkOpenModel(modelID)
        var deepSeekV4ProThinkingDisabled = false
        if let reasoning = controls.reasoning {
            if isDeepSeekV4ProModel {
                if reasoning.enabled == false || reasoning.effort == .some(.none) {
                    body["thinking"] = ["type": "disabled"]
                    deepSeekV4ProThinkingDisabled = true
                } else {
                    body["thinking"] = ["type": "enabled"]
                    body["reasoning_effort"] = mapDeepSeekV4ProReasoningEffort(reasoning.effort ?? .high)
                }
            } else if isDeepSeekV4GAModel {
                // GA snapshots accept reasoning_effort low/high/max when thinking
                // is on. Off is the official DeepSeek thinking envelope, not `none`.
                if reasoning.enabled == false || reasoning.effort == .some(.none) {
                    body["thinking"] = ["type": "disabled"]
                } else {
                    body["reasoning_effort"] = mapReasoningEffort(
                        reasoning.effort ?? .high,
                        modelID: modelID
                    )
                }
            } else if isGLM53Model {
                // GLM-5.3 rejects disabled thinking; Off becomes `low`.
                if reasoning.enabled == false || reasoning.effort == .some(.none) {
                    body["reasoning_effort"] = "low"
                } else {
                    body["reasoning_effort"] = mapReasoningEffort(
                        reasoning.effort ?? .max,
                        modelID: modelID
                    )
                }
            } else if isMuseSparkOpenModel {
                // Muse Spark Open always reasons (`low|medium|high|xhigh`, default `xhigh`); Off becomes `low`.
                if reasoning.enabled == false || reasoning.effort == .some(.none) {
                    body["reasoning_effort"] = "low"
                } else {
                    body["reasoning_effort"] = mapReasoningEffort(
                        reasoning.effort ?? .xhigh,
                        modelID: modelID
                    )
                }
            } else if reasoning.enabled == false || reasoning.effort == .some(.none) {
                if !isMiniMaxM2FamilyModel {
                    body["reasoning_effort"] = reasoningEffortWhenOff(modelID: modelID)
                }
            } else if let effort = reasoning.effort {
                // On/off-only models leave effort nil, and reasoning is on by default.
                body["reasoning_effort"] = mapReasoningEffort(effort, modelID: modelID)
            }
        }

        if !tools.isEmpty, let functionTools = translateTools(tools) as? [[String: Any]] {
            body["tools"] = functionTools
        }

        for (key, value) in controls.providerSpecific {
            if modelID.lowercased() == "accounts/fireworks/routers/deepseek-v4p1-flash-1017-ultrafast",
               key == "service_tier", value.value as? String == "priority" {
                continue
            }
            if key == "reasoning_effort", isDeepSeekV4ProModel {
                if !deepSeekV4ProThinkingDisabled,
                   let normalized = normalizeDeepSeekV4ProReasoningEffort(value.value) {
                    body[key] = normalized
                }
                continue
            }

            if key == "reasoning_effort", isMiniMaxM2FamilyModel {
                if let normalized = normalizeMiniMaxReasoningEffort(value.value) {
                    body[key] = normalized
                }
                continue
            }

            if key == "reasoning_history" {
                if let normalized = normalizeReasoningHistory(value.value, modelID: modelID) {
                    body[key] = normalized
                }
                continue
            }

            body[key] = value.value
        }

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(baseURL)/chat/completions"),
            apiKey: apiKey,
            body: body,
            accept: nil,
            includeUserAgent: false
        )
    }

    private func translateMessages(_ messages: [Message]) throws -> [[String: Any]] {
        try translateMessagesToOpenAIFormat(messages, translateNonToolMessage: translateNonToolMessage)
    }

    private func translateNonToolMessage(_ message: Message) throws -> [String: Any] {
        let split = splitContentParts(message.content, includeImages: true, includeAudio: true)

        var dict: [String: Any] = [
            "role": message.role.rawValue
        ]

        switch message.role {
        case .system:
            dict["content"] = split.visible

        case .user:
            if split.hasRichUserContent {
                dict["content"] = try translateUserContentPartsToOpenAIFormat(
                    message.content,
                    audioPartBuilder: fireworksInputAudioPart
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
            dict["content"] = ""
        }

        return dict
    }

    private func fireworksInputAudioPart(_ audio: AudioContent) throws -> [String: Any]? {
        guard let payloadData = try resolveAudioData(audio) else {
            return nil
        }

        let mimeType = normalizedAudioMIMEType(audio.mimeType)
        let dataURL = "data:\(mimeType);base64,\(payloadData.base64EncodedString())"

        return [
            "type": "audio_url",
            "audio_url": [
                "url": dataURL
            ]
        ]
    }

    private func normalizedAudioMIMEType(_ mimeType: String) -> String {
        let lower = mimeType.lowercased()
        if lower == "audio/x-wav" {
            return "audio/wav"
        }
        if lower == "audio/x-m4a" {
            return "audio/m4a"
        }
        if lower.hasPrefix("audio/") {
            return lower
        }
        return "audio/wav"
    }

    /// `none`, or the lowest level for a model that always reasons.
    private func reasoningEffortWhenOff(modelID: String) -> String {
        let declaredEfforts = OpenAICompatibleReasoningSupport.declaredReasoningEfforts(
            providerConfig: providerConfig,
            modelID: modelID
        )
        if ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: modelID,
            declaredEfforts: declaredEfforts
        ) {
            return "none"
        }
        return ModelCapabilityRegistry.supportedReasoningEfforts(
            for: .fireworks,
            modelID: modelID,
            declaredEfforts: declaredEfforts
        ).first?.rawValue ?? "low"
    }

    private func mapReasoningEffort(_ effort: ReasoningEffort, modelID: String) -> String {
        // Declared bands (catalog records / live fetch) and registry sets already
        // encode per-model wire values (Kimi K3 max, DeepSeek V4 Pro 0813
        // low/high/max, Qwen3.8 xhigh). Normalize first so unsupported labels
        // fold, then send the surviving raw value.
        ModelCapabilityRegistry.normalizedReasoningEffort(
            effort,
            for: .fireworks,
            modelID: modelID,
            declaredEfforts: OpenAICompatibleReasoningSupport.declaredReasoningEfforts(
                providerConfig: providerConfig,
                modelID: modelID
            )
        ).rawValue
    }

    private func mapDeepSeekV4ProReasoningEffort(_ effort: ReasoningEffort) -> String {
        switch effort {
        case .xhigh, .max:
            return "max"
        case .none, .minimal, .low, .medium, .high:
            return "high"
        }
    }

    private func normalizeDeepSeekV4ProReasoningEffort(_ raw: Any) -> String? {
        guard let effort = raw as? String else { return nil }
        switch effort.lowercased() {
        case "max", "xhigh":
            return "max"
        case "minimal", "low", "medium", "high":
            return "high"
        default:
            return nil
        }
    }

    private func normalizeMiniMaxReasoningEffort(_ raw: Any) -> String? {
        guard let effort = raw as? String else { return nil }
        switch effort.lowercased() {
        case "low":
            return "low"
        case "medium":
            return "medium"
        case "high":
            return "high"
        default:
            return nil
        }
    }

    private func normalizeReasoningHistory(_ raw: Any, modelID: String) -> String? {
        guard let history = raw as? String else { return nil }
        let normalized = history.lowercased()
        return supportedReasoningHistoryValues(for: modelID).contains(normalized) ? normalized : nil
    }

    private func supportedReasoningHistoryValues(for modelID: String) -> Set<String> {
        if isFireworksMiniMaxM2FamilyModel(modelID) {
            return ["interleaved", "disabled"]
        }

        if isFireworksModelID(modelID, canonicalID: "kimi-k2p5")
            || isFireworksModelID(modelID, canonicalID: "glm-4p7")
            || isFireworksModelID(modelID, canonicalID: "glm-5") {
            return ["preserved", "interleaved", "disabled"]
        }

        return []
    }

    func isFireworksModelID(_ modelID: String, canonicalID: String) -> Bool {
        fireworksCanonicalModelID(modelID) == canonicalID
    }
}
