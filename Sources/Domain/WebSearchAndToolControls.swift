import Collections
import Foundation

/// MCP tool calling controls (app-provided tools via MCP servers).
struct MCPToolsControls: Codable {
    var enabled: Bool
    /// Optional allowlist of MCP server IDs for this conversation. `nil` means "all enabled servers".
    var enabledServerIDs: [String]?

    init(enabled: Bool = true, enabledServerIDs: [String]? = nil) {
        self.enabled = enabled
        self.enabledServerIDs = enabledServerIDs
    }
}

/// User location for localizing Anthropic web search results.
struct WebSearchUserLocation: Codable, Equatable {
    var city: String?
    var region: String?
    var country: String?      // 2-letter ISO code
    var timezone: String?     // IANA timezone

    var isEmpty: Bool {
        [city, region, country, timezone].allSatisfy { $0?.trimmedNonEmpty == nil }
    }
}

/// Built-in web search controls (provider-native).
struct WebSearchControls: Codable {
    var enabled: Bool
    var contextSize: WebSearchContextSize?
    var sources: [WebSearchSource]?
    // Anthropic-specific fields (also reused as xAI web_search domain filters):
    var maxUses: Int?
    var allowedDomains: [String]?
    var blockedDomains: [String]?
    var userLocation: WebSearchUserLocation?
    var dynamicFiltering: Bool?
    // xAI server-side tool options (web_search / x_search):
    var enableImageUnderstanding: Bool?
    var enableImageSearch: Bool?
    var enableVideoUnderstanding: Bool?
    var allowedXHandles: [String]?
    var excludedXHandles: [String]?
    /// ISO8601 date `YYYY-MM-DD` for x_search date range.
    var xSearchFromDate: String?
    var xSearchToDate: String?

    init(
        enabled: Bool = false,
        contextSize: WebSearchContextSize? = nil,
        sources: [WebSearchSource]? = nil,
        maxUses: Int? = nil,
        allowedDomains: [String]? = nil,
        blockedDomains: [String]? = nil,
        userLocation: WebSearchUserLocation? = nil,
        dynamicFiltering: Bool? = nil,
        enableImageUnderstanding: Bool? = nil,
        enableImageSearch: Bool? = nil,
        enableVideoUnderstanding: Bool? = nil,
        allowedXHandles: [String]? = nil,
        excludedXHandles: [String]? = nil,
        xSearchFromDate: String? = nil,
        xSearchToDate: String? = nil
    ) {
        self.enabled = enabled
        self.contextSize = contextSize
        self.sources = sources
        self.maxUses = maxUses
        self.allowedDomains = allowedDomains
        self.blockedDomains = blockedDomains
        self.userLocation = userLocation
        self.dynamicFiltering = dynamicFiltering
        self.enableImageUnderstanding = enableImageUnderstanding
        self.enableImageSearch = enableImageSearch
        self.enableVideoUnderstanding = enableVideoUnderstanding
        self.allowedXHandles = allowedXHandles
        self.excludedXHandles = excludedXHandles
        self.xSearchFromDate = xSearchFromDate
        self.xSearchToDate = xSearchToDate
    }
}

enum WebSearchContextSize: String, Codable, CaseIterable {
    case low, medium, high

    var displayName: String { rawValue.capitalized }
}

enum WebSearchSource: String, Codable, CaseIterable {
    case web, x

    var displayName: String {
        switch self {
        case .web: return "Web"
        case .x: return "X"
        }
    }
}

/// Built-in web search providers (non-provider-native).
enum SearchPluginProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case exa
    case brave
    case jina
    case firecrawl
    case tavily
    case perplexity
    case tinyfish
    case parallel

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .exa: return "Exa"
        case .brave: return "Brave Search"
        case .jina: return "Jina Search"
        case .firecrawl: return "Firecrawl"
        case .tavily: return "Tavily"
        case .perplexity: return "Perplexity Search"
        case .tinyfish: return "TinyFish"
        case .parallel: return "Parallel"
        }
    }

    var shortBadge: String {
        switch self {
        case .exa: return "EXA"
        case .brave: return "BR"
        case .jina: return "JINA"
        case .firecrawl: return "FC"
        case .tavily: return "TV"
        case .perplexity: return "PPLX"
        case .tinyfish: return "TF"
        case .parallel: return "PAR"
        }
    }

    /// Bundled `mcpIcons/{id}_{light|dark}.png` slug used in Web Search chrome.
    var mcpIconID: String { rawValue }

    var signupURL: URL? {
        switch self {
        case .exa: return URL(string: "https://dashboard.exa.ai/")
        case .brave: return URL(string: "https://api-dashboard.search.brave.com/")
        case .jina: return URL(string: "https://jina.ai/api-dashboard/")
        case .firecrawl: return URL(string: "https://www.firecrawl.dev/")
        case .tavily: return URL(string: "https://app.tavily.com/")
        case .perplexity: return URL(string: "https://docs.perplexity.ai/")
        case .tinyfish: return URL(string: "https://agent.tinyfish.ai/api-keys")
        case .parallel: return URL(string: "https://platform.parallel.ai")
        }
    }
}

enum ExaSearchType: String, Codable, CaseIterable, Sendable {
    case auto
    case lite
    case fast
    /// Legacy value retained for decoding only. Not in Exa's documented type enum;
    /// `resolved` and `wireValue` map it to `auto`.
    case neural
    case deepLite = "deep-lite"
    case deep
    case deepReasoning = "deep-reasoning"
    case instant

    /// Search types Exa currently documents on `/search` (OpenAPI v2.0.0).
    static let publicCases: [ExaSearchType] = [
        .auto, .lite, .deepLite, .deep, .fast, .instant, .deepReasoning
    ]

    /// Value sent on the wire. Never emits retired types such as `neural`.
    var wireValue: String {
        switch self {
        case .neural:
            return ExaSearchType.auto.rawValue
        default:
            return rawValue
        }
    }

    static func resolved(from rawValue: String?) -> ExaSearchType? {
        guard let value = rawValue?.trimmedNonEmpty?.lowercased() else {
            return nil
        }

        // Keep compatibility with legacy UI/config values.
        switch value {
        case "keyword":
            return .fast
        case "neural":
            // Neural is no longer documented; Instant absorbed "neural quality".
            // Map to auto as the balanced default successor.
            return .auto
        default:
            return ExaSearchType(rawValue: value)
        }
    }
}

/// Exa per-request category filter. Validated against Exa's documented allowlist (OpenAPI v2.0.0).
enum ExaCategory: String, Codable, CaseIterable, Sendable {
    case company
    /// Legacy stored value. `resolved` and `wireValue` map it to `publication`.
    case researchPaper = "research paper"
    /// Scholarly publications (research papers, preprints, journal articles). Documented wire value is `publication`.
    case publication
    case news
    case personalSite = "personal site"
    case financialReport = "financial report"
    case people

    /// Categories Exa currently documents on `/search`.
    static let publicCases: [ExaCategory] = [
        .company, .publication, .news, .personalSite, .financialReport, .people
    ]

    /// Value sent on the wire. Maps legacy `research paper` to Exa v2.0.0's `publication`.
    var wireValue: String {
        switch self {
        case .researchPaper:
            return ExaCategory.publication.rawValue
        default:
            return rawValue
        }
    }

    static func resolved(from rawValue: String?) -> ExaCategory? {
        guard let value = rawValue?.trimmedNonEmpty?.lowercased() else {
            return nil
        }

        switch value {
        case "research paper", "research_paper", "researchpaper", "publication":
            return .publication
        default:
            return ExaCategory(rawValue: value)
        }
    }
}

/// TinyFish Search `domain_type`. Documented values: `web`, `news`, `research_paper`.
enum TinyFishDomainType: String, Codable, CaseIterable, Sendable {
    case web
    case news
    case researchPaper = "research_paper"

    var displayName: String {
        switch self {
        case .web: return "Web"
        case .news: return "News"
        case .researchPaper: return "Research papers"
        }
    }

    static func resolved(from rawValue: String?) -> TinyFishDomainType? {
        guard let value = rawValue?.trimmedNonEmpty?.lowercased() else {
            return nil
        }

        switch value {
        case "web":
            return .web
        case "news":
            return .news
        case "research_paper", "research paper", "researchpaper":
            return .researchPaper
        default:
            return TinyFishDomainType(rawValue: value)
        }
    }
}

/// Firecrawl source kinds for the v2 search API. JSON-encoded as `[String]` in user defaults.
enum FirecrawlSourceKind: String, Codable, CaseIterable, Sendable {
    case web
    case news
    case images
}

/// Parallel Search API `mode` presets.
/// https://docs.parallel.ai/search/modes — verified 2026-08-30.
enum ParallelSearchMode: String, Codable, CaseIterable, Sendable {
    case turbo
    case fast
    case basic
    case advanced

    /// Modes Parallel currently documents on `POST /v1/search`.
    static let publicCases: [ParallelSearchMode] = [.turbo, .fast, .basic, .advanced]

    var displayName: String {
        switch self {
        case .turbo: return "Turbo"
        case .fast: return "Fast"
        case .basic: return "Basic"
        case .advanced: return "Advanced"
        }
    }

    var supportingText: String {
        switch self {
        case .turbo: return "~200ms. Lowest latency and cost."
        case .fast: return "~700ms. Recommended for most agents."
        case .basic: return "~1s. Longer excerpts per source."
        case .advanced: return "~3s. Highest quality. API default when omitted."
        }
    }

    static func resolved(from rawValue: String?) -> ParallelSearchMode? {
        guard let value = rawValue?.trimmedNonEmpty?.lowercased() else {
            return nil
        }
        return ParallelSearchMode(rawValue: value)
    }
}

/// Built-in web search controls (app plugin-backed).
struct SearchPluginControls: Codable, Sendable {
    var preferJinSearch: Bool?
    var provider: SearchPluginProvider?
    var maxResults: Int?
    var recencyDays: Int?
    var includeRawContent: Bool?
    var fetchPageContent: Bool?

    // Exa-specific
    var exaSearchType: ExaSearchType?
    var exaCategory: String?

    // Brave-specific
    var braveCountry: String?
    var braveLanguage: String?
    var braveSafesearch: String?

    // Firecrawl-specific
    var firecrawlExtractContent: Bool?
    var firecrawlCountry: String?

    // Tavily-specific
    var tavilySearchDepth: String?  // "basic" | "fast" | "advanced" | "ultra_fast"
    var tavilyTopic: String?        // "general" | "news" | "finance"

    // Parallel-specific
    var parallelSearchMode: ParallelSearchMode?

    init(
        preferJinSearch: Bool? = nil,
        provider: SearchPluginProvider? = nil,
        maxResults: Int? = nil,
        recencyDays: Int? = nil,
        includeRawContent: Bool? = nil,
        fetchPageContent: Bool? = nil,
        exaSearchType: ExaSearchType? = nil,
        exaCategory: String? = nil,
        braveCountry: String? = nil,
        braveLanguage: String? = nil,
        braveSafesearch: String? = nil,
        firecrawlExtractContent: Bool? = nil,
        firecrawlCountry: String? = nil,
        tavilySearchDepth: String? = nil,
        tavilyTopic: String? = nil,
        parallelSearchMode: ParallelSearchMode? = nil
    ) {
        self.preferJinSearch = preferJinSearch
        self.provider = provider
        self.maxResults = maxResults
        self.recencyDays = recencyDays
        self.includeRawContent = includeRawContent
        self.fetchPageContent = fetchPageContent
        self.exaSearchType = exaSearchType
        self.exaCategory = exaCategory
        self.braveCountry = braveCountry
        self.braveLanguage = braveLanguage
        self.braveSafesearch = braveSafesearch
        self.firecrawlExtractContent = firecrawlExtractContent
        self.firecrawlCountry = firecrawlCountry
        self.tavilySearchDepth = tavilySearchDepth
        self.tavilyTopic = tavilyTopic
        self.parallelSearchMode = parallelSearchMode
    }
}

/// UI-only enum for Anthropic domain filtering mode selection.
enum AnthropicDomainFilterMode: Hashable {
    case none
    case allowed
    case blocked
}

/// Shared parsing/validation helpers for Anthropic web search domain filters.
enum AnthropicWebSearchDomainUtils {
    private static let separators = CharacterSet.newlines.union(CharacterSet(charactersIn: ","))

    static func splitInput(_ raw: String) -> [String] {
        raw.components(separatedBy: separators)
            .compactMap(\.trimmedNonEmpty)
    }

    static func normalizedDomains(_ domains: [String]?) -> [String] {
        guard let domains else { return [] }

        var normalizedByKey: OrderedDictionary<String, String> = [:]
        normalizedByKey.reserveCapacity(domains.count)

        for domain in domains {
            guard let trimmed = domain.trimmedNonEmpty else { continue }

            let key = trimmed.lowercased()
            if normalizedByKey[key] == nil {
                normalizedByKey[key] = trimmed
            }
        }

        return Array(normalizedByKey.values)
    }

    static func firstValidationError(in domains: [String]) -> String? {
        for domain in domains {
            if let error = validationError(for: domain) {
                return error
            }
        }
        return nil
    }

    static func validationError(for domain: String) -> String? {
        guard let trimmed = domain.trimmedNonEmpty else {
            return "Domain entries cannot be empty."
        }

        if trimmed.contains("://") {
            return "Domain '\(trimmed)' must not include http:// or https://."
        }

        if trimmed.unicodeScalars.contains(where: CharacterSet.whitespacesAndNewlines.contains) {
            return "Domain '\(trimmed)' must not include whitespace."
        }

        let firstSlash = trimmed.firstIndex(of: "/")
        let host = firstSlash.map { String(trimmed[..<$0]) } ?? trimmed
        if host.isEmpty {
            return "Domain '\(trimmed)' is missing a hostname."
        }
        if host.contains("*") {
            return "Domain '\(trimmed)' uses '*' in the hostname. Wildcards are only allowed in paths."
        }

        let wildcardCount = trimmed.filter { $0 == "*" }.count
        if wildcardCount > 1 {
            return "Domain '\(trimmed)' can contain only one wildcard '*'."
        }

        if wildcardCount == 1 {
            guard let slashIndex = firstSlash,
                  let wildcardIndex = trimmed.firstIndex(of: "*"),
                  wildcardIndex > slashIndex else {
                return "Domain '\(trimmed)' must place '*' in the path after the hostname."
            }
        }

        return nil
    }
}

/// How to process PDF attachments before sending to the model.
enum FirecrawlPDFParserMode: String, Codable, CaseIterable, Sendable {
    case fast
    case auto
    case ocr

    var displayName: String {
        switch self {
        case .fast: return "Fast"
        case .auto: return "Auto"
        case .ocr: return "OCR"
        }
    }
}

/// How to process PDF attachments before sending to the model.
enum PDFProcessingMode: String, Codable, CaseIterable {
    case native
    case pagesAsImages
    case mistralOCR
    case mineruOCR
    case deepSeekOCR
    case openRouterOCR
    case firecrawlOCR
    case macOSExtract

    var displayName: String {
        switch self {
        case .native: return "Native"
        case .pagesAsImages: return "Pages as images"
        case .mistralOCR: return "Mistral OCR"
        case .mineruOCR: return "MinerU OCR"
        case .deepSeekOCR: return "DeepSeek OCR (DeepInfra)"
        case .openRouterOCR: return "OpenRouter OCR"
        case .firecrawlOCR: return "Firecrawl OCR"
        case .macOSExtract: return "macOS Extract"
        }
    }
}
