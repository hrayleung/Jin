import Foundation

enum OpenRouterOCRModelCatalog {
    struct Entry: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let detail: String
        /// Compact composer badge — the model, not the gateway.
        let composerBadge: String
    }

    static let entries: [Entry] = [
        Entry(
            id: "nvidia/nemotron-3.5-super-vl:free",
            name: "Nemotron 3.5 Super VL (free)",
            detail: "NVIDIA free multimodal document and vision model.",
            composerBadge: "Nem"
        ),
        Entry(
            id: "z-ai/glm-4.6v",
            name: "GLM 4.6V",
            detail: "Z.ai document and mixed-media vision model.",
            composerBadge: "GLM"
        ),
        Entry(
            id: "qwen/qwen3-vl-8b-instruct",
            name: "Qwen3 VL 8B Instruct",
            detail: "Qwen multimodal vision-language model.",
            composerBadge: "Qwen"
        ),
        Entry(
            id: "qwen/qwen2.5-vl-72b-instruct",
            name: "Qwen2.5 VL 72B Instruct",
            detail: "Qwen document, chart, and layout understanding.",
            composerBadge: "Qwen"
        ),
        Entry(
            id: "mistralai/pixtral-large-2502",
            name: "Pixtral Large 2502",
            detail: "Mistral document and chart vision model.",
            composerBadge: "Pix"
        )
    ]

    /// Retired OpenRouter OCR model IDs mapped to their live replacements.
    /// Free models map to a verified `$0` free replacement to avoid unexpected charges.
    private static let legacyModelIDMap: [String: String] = [
        "baidu/qianfan-ocr-fast:free": "nvidia/nemotron-3.5-super-vl:free",
        "baidu/qianfan-ocr-fast": "nvidia/nemotron-3.5-super-vl:free",
        "mistralai/pixtral-large-2411": "mistralai/pixtral-large-2502"
    ]

    static var defaultEntry: Entry {
        entries[0]
    }

    static var defaultModelID: String {
        defaultEntry.id
    }

    static func entry(for id: String?) -> Entry? {
        guard let normalized = id?.trimmedNonEmpty else { return nil }
        let resolvedID = legacyModelIDMap[normalized.lowercased()] ?? normalized
        return entries.first { $0.id == resolvedID }
    }

    static func resolvedEntry(for id: String?) -> Entry {
        entry(for: id) ?? defaultEntry
    }

    static func normalizedModelID(_ id: String?) -> String {
        resolvedEntry(for: id).id
    }
}
