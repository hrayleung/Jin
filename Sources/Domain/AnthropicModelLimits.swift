import Foundation

enum AnthropicModelLimits {
    static func supportsAdaptiveThinking(for modelID: String) -> Bool {
        let lower = modelID.lowercased()
        return isFableMythos5(lower) || isOpus5(lower) || isOpus48(lower) || isOpus47(lower)
            || isOpus46(lower) || isSonnet5(lower) || isSonnet46(lower) || isHaiku55(lower)
    }

    static func supportsEffort(for modelID: String) -> Bool {
        // Effort works on Opus 5, Opus 4.8, Opus 4.7, Opus 4.6, Sonnet 5, Sonnet 4.6 (with adaptive
        // thinking) and Opus 4.5, Opus 4.1 (with budget_tokens thinking).
        // DeepSeek V4 exposes effort through Anthropic-compatible output_config.
        let lower = modelID.lowercased()
        return supportsAdaptiveThinking(for: lower)
            || isModelFamily(lower, prefix: "claude-opus-4-5")
            || isModelFamily(lower, prefix: "claude-opus-4-1")
            || isDeepSeekV4(lower)
    }

    /// Models where OMITTING `thinking` does not disable it, but an explicit
    /// `{type: "disabled"}` is accepted. Claude Opus 5 is in this set. Claude Sonnet 5
    /// is not: the model card documents adaptive thinking as always on (same as Fable 5),
    /// so `thinking: {type: "disabled"}` must not be sent — omit the field instead.
    /// Claude Opus 5.5 is excluded too: its `isOpus5` family prefix matches
    /// (`claude-opus-5-5`), but the Opus 5.5 docs state thinking is adaptive-ONLY —
    /// `{type: "disabled"}` and `budget_tokens` both return 400, so nothing may be
    /// emitted for it at all. Opus 5.6 is excluded for the same reason.
    /// Opus 5 and Haiku 5.5 additionally cap the effort they accept alongside a
    /// disabled thinking block — see `disabledThinkingRequiresEffortAtMostHigh`.
    static func requiresExplicitThinkingDisabled(for modelID: String) -> Bool {
        let lower = modelID.lowercased()
        return (isOpus5(lower) && !isOpus55(lower) && !isOpus56(lower)) || isHaiku55(lower)
    }

    /// Opus 5 and Haiku 5.5 accept `thinking: {type: "disabled"}` only at effort
    /// `high` or below; pairing it with `xhigh`/`max` returns a 400. The API
    /// validates this per request, so every call site that can emit both fields
    /// has to clamp, not just the first. Opus 5.5 and 5.6 are excluded: they never
    /// accept a disabled thinking block, so there is no effort pairing to clamp.
    /// Haiku 5.5's effort page (2026-10-07) is the same pairing rule.
    static func disabledThinkingRequiresEffortAtMostHigh(for modelID: String) -> Bool {
        requiresExplicitThinkingDisabled(for: modelID)
    }

    /// Opus 5.5 and the 5.6 generation document `medium` as the API's default effort.
    /// The other adaptive-thinking models default to `high`.
    static func defaultsToMediumEffort(for modelID: String) -> Bool {
        let lower = modelID.lowercased()
        return isOpus55(lower) || isOpus56(lower) || isSonnet56(lower)
    }

    static func supportsDeepSeekV4OutputConfigEffort(for modelID: String) -> Bool {
        isDeepSeekV4(modelID.lowercased())
    }

    static func supportsXHighEffort(for modelID: String) -> Bool {
        let lower = modelID.lowercased()
        return isFableMythos5(lower) || isOpus5(lower) || isOpus48(lower) || isOpus47(lower)
            || isSonnet5(lower) || isHaiku55(lower)
    }

    /// Exact Messages API fast-mode IDs. Fable/Mythos 5.2 are GA (Nov 9, 2026).
    /// Older Opus routes retain their existing beta-header behavior; retired 4.7
    /// and unverified date-suffixed variants remain excluded. Opus 5.6 has fast mode
    /// only on Google Cloud, not on the Claude API, so it is excluded too.
    static func supportsFastMode(for modelID: String) -> Bool {
        let lower = bareAnthropicModelID(modelID.lowercased())
        return lower == "claude-opus-5" || lower == "claude-opus-5-5" || lower == "claude-opus-4-8"
            || lower == "claude-fable-5-2" || lower == "claude-mythos-5-2"
    }

    /// These exact models enforce thinking-prefix binding on every account.
    static func requiresThinkingBindingControls(for modelID: String) -> Bool {
        let bare = bareAnthropicModelID(modelID.lowercased())
        return ["claude-fable-5-2", "claude-mythos-5-2", "claude-opus-5-6", "claude-sonnet-5-6"].contains(bare)
    }

    static func supportsMaxEffort(for modelID: String) -> Bool {
        // Fable/Mythos 5, Opus 5, Opus 4.8/4.7, and Sonnet 5 support both xhigh and max.
        // Opus 4.6 supports max only.
        let lower = modelID.lowercased()
        return isFableMythos5(lower) || isOpus5(lower) || isOpus48(lower) || isOpus47(lower)
            || isOpus46(lower) || isSonnet5(lower) || isHaiku55(lower)
    }

    static func supportsSamplingParameters(for modelID: String) -> Bool {
        // Sampling params (temperature/top_p/top_k) are removed on Fable/Mythos 5, Opus 5 and
        // Opus 4.8/4.7. On Sonnet 5, only non-default values 400 (omitting/defaulting is
        // accepted) — but Jin only ever sends a value when the user explicitly set one in the
        // UI, which is never the API default, so treat Sonnet 5 the same as the other
        // adaptive-thinking models: strip it.
        let lower = modelID.lowercased()
        return !(isFableMythos5(lower) || isOpus5(lower) || isOpus48(lower) || isOpus47(lower)
            || isSonnet5(lower) || isHaiku55(lower))
    }

    static func requiresExplicitThinkingDisplay(for modelID: String) -> Bool {
        // Raw thinking is never returned on Fable/Mythos 5, Opus 5, Opus 4.8/4.7, and Sonnet 5;
        // `thinking.display` defaults to "omitted" on all of them (a silent change from Sonnet
        // 4.6, which defaulted to "summarized"), so we opt in to "summarized" to surface readable
        // reasoning.
        let lower = modelID.lowercased()
        return isFableMythos5(lower) || isOpus5(lower) || isOpus48(lower) || isOpus47(lower)
            || isSonnet5(lower) || isHaiku55(lower)
    }

    static func maxOutputTokens(for modelID: String) -> Int? {
        let lower = modelID.lowercased()

        if isFableMythos5(lower) || isOpus5(lower) || isOpus48(lower) || isOpus47(lower)
            || isOpus46(lower) || isSonnet5(lower) || isHaiku55(lower) {
            return 128_000
        }

        if lower == "mimo-v2.5-pro"
            || lower == "mimo-v2.5"
            || lower == "mimo-v2-pro"
            || lower == "mimo-v2-omni" {
            return 131_072
        }

        if lower == "mimo-v2-flash" {
            return 65_536
        }

        // Kimi for Coding publishes no per-model output limit. Its own CLI asks for the whole
        // context window, so 262,144 (the smallest window) is safe for every model. Thinking
        // counts toward it, so the 4,096 fallback would cut answers short.
        if lower == "k3.1-pro"
            || lower == "k3.1-pro-highspeed"
            || lower == "k3.2-flash"
            || lower == "k3"
            || lower == "k3-256k"
            || lower == "kimi-for-coding"
            || lower == "kimi-for-coding-highspeed" {
            return 262_144
        }

        if isSonnet46(lower)
            || isModelFamily(lower, prefix: "claude-opus-4-5")
            || isModelFamily(lower, prefix: "claude-sonnet-4-5")
            || isModelFamily(lower, prefix: "claude-haiku-4-5") {
            return 64_000
        }

        return nil
    }

    static func resolvedMaxTokens(requested: Int?, for modelID: String, fallback: Int = 4096) -> Int {
        let modelMax = maxOutputTokens(for: modelID)
        let normalizedRequested = requested.flatMap { $0 > 0 ? $0 : nil }

        var resolved = normalizedRequested ?? modelMax ?? fallback
        if let modelMax {
            resolved = min(resolved, modelMax)
        }

        return max(1, resolved)
    }

    /// The Fable/Mythos 5 generation (`claude-fable-5`, `claude-fable-5-1`,
    /// `claude-mythos-5`, `claude-mythos-5-1`, and their exact 5.2 IDs). Mythos shares Fable's exact API
    /// surface (adaptive-thinking-only, no sampling params, 128k output) without the
    /// safety classifiers. Note: the older invitation-only `claude-mythos-preview` is a
    /// different model and is intentionally NOT matched here.
    static func isFableMythos5(_ lowercasedModelID: String) -> Bool {
        let bare = bareAnthropicModelID(lowercasedModelID)
        return ["claude-fable-5", "claude-fable-5-1", "claude-fable-5-2",
                "claude-mythos-5", "claude-mythos-5-1", "claude-mythos-5-2"].contains(bare)
    }

    /// Claude Opus 5. Same adaptive-thinking-only surface as Opus 4.8 (no `budget_tokens`,
    /// no sampling params, 1M context / 128k output, full `low`…`max` effort ladder), with
    /// two behavioural flips: thinking is ON when `thinking` is omitted, and an explicit
    /// `{type: "disabled"}` is only accepted at effort `high` or below.
    /// NOTE: the `claude-opus-5-` prefix also matches Claude Opus 5.5 (`claude-opus-5-5`)
    /// and Opus 5.6 (`claude-opus-5-6`). That is intentional for the shared surface
    /// (adaptive thinking, effort ladder, no sampling, 128k output, thinking.display), but
    /// both differ where it matters: thinking can NEVER be disabled and default effort is
    /// `medium`. Any helper that encodes Opus-5-only behaviour must exclude them via
    /// `isOpus55` and `isOpus56`.
    static func isOpus5(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-opus-5")
    }

    /// Claude Opus 5.5 (`claude-opus-5-5`, released 2026-09-22). The hyphenated suffix
    /// also matches future dated snapshots (`claude-opus-5-5-YYYYMMDD`). OpenRouter's
    /// dotted `anthropic/claude-opus-5.5` deliberately does NOT match — it is a
    /// different provider surface resolved through the OpenRouter effort sets.
    static func isOpus55(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-opus-5-5")
    }

    /// Claude Opus 5.6 (`claude-opus-5-6`, released 2026-12-21). Shares Opus 5.5's
    /// surface and adds the thinking-prefix check on every account.
    private static func isOpus56(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-opus-5-6")
    }

    private static func isOpus48(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-opus-4-8")
    }

    private static func isOpus47(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-opus-4-7")
    }

    private static func isOpus46(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-opus-4-6")
    }

    /// Claude Sonnet 5, 5.5 and 5.6. The `claude-sonnet-5-` prefix also matches
    /// `claude-sonnet-5-5` (released 2026-09-28) and `claude-sonnet-5-6` (2026-12-21),
    /// which share the surface this family flag encodes: adaptive thinking (never
    /// `disabled`, never `budget_tokens`), the full low…max ladder, no sampling params,
    /// `display: "omitted"` by default, 128k output. Forced `tool_choice` 400s need no
    /// gating because Jin never emits that field. Sonnet 5.6's own differences are in
    /// `defaultsToMediumEffort` and `requiresThinkingBindingControls`.
    static func isSonnet5(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-sonnet-5")
    }

    private static func isSonnet56(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-sonnet-5-6")
    }

    /// Claude Haiku 5.5 (`claude-haiku-5-5`, released 2026-10-07). The hyphenated
    /// suffix also matches future dated snapshots (`claude-haiku-5-5-YYYYMMDD`).
    /// The prefix is `claude-haiku-5-5`, not `claude-haiku-5`: the shorter prefix
    /// would also match the unrelated fixture ID `claude-haiku-5`. OpenRouter and
    /// Vercel publish the dotted slug `anthropic/claude-haiku-5.5`, which does
    /// not match — those gateways keep their own effort bands.
    ///
    /// Surface this flag encodes: adaptive thinking (on by default, disable with
    /// `{type:"disabled"}` only at high or below), the low…max ladder, no sampling
    /// params, `display: "omitted"` unless opted into `"summarized"`, 128k output.
    /// It is not fast mode and thinking is not always-on.
    static func isHaiku55(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-haiku-5-5")
    }

    private static func isSonnet46(_ lowercasedModelID: String) -> Bool {
        isModelFamily(lowercasedModelID, prefix: "claude-sonnet-4-6")
    }

    private static func isDeepSeekV4(_ lowercasedModelID: String) -> Bool {
        lowercasedModelID == "deepseek-v4-flash" || lowercasedModelID == "deepseek-v4-pro"
    }

    private static func isModelFamily(_ lowercasedModelID: String, prefix: String) -> Bool {
        let bare = bareAnthropicModelID(lowercasedModelID)
        return bare == prefix || bare.hasPrefix("\(prefix)-")
    }

    /// OpenRouter / Vercel / Cloudflare compound IDs (`anthropic/claude-sonnet-5`).
    /// Do not strip arbitrary leading junk — `beta-claude-opus-4-6-variant` must not
    /// match the Opus 4.6 family.
    private static func bareAnthropicModelID(_ lowercasedModelID: String) -> String {
        if lowercasedModelID.hasPrefix("anthropic/") {
            return String(lowercasedModelID.dropFirst("anthropic/".count))
        }
        return lowercasedModelID
    }
}
