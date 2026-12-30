import XCTest
@testable import Jin

/// The Chat Completions request omp pass gets for the models Stencil Cloud relays or hosts.
final class OMPPassModelRequestTests: ModelRequestTestCase {
    private let gemini4 = [
        "google/gemini-4-neon", "google/gemini-4-carbon", "google/gemini-4-hydrogen", "google/gemini-4-helium",
    ]

    /// Jin's default assistant sends `temperature: 0.1`, so a model that rejects it fails in every new chat.
    func testDefaultChatSendsOnlyParametersTheModelAccepts() async throws {
        let defaultChat = GenerationControls(temperature: 0.1)
        for id in gemini4 {
            let request = try await request(.ompPass, id, defaultChat)
            let body = try json(request)
            XCTAssertEqual(request.url?.path, "/v1/chat/completions", id)
            XCTAssertEqual(Set(body.keys), ["model", "messages", "stream"], id)
            XCTAssertEqual(body["model"] as? String, id)
        }
        for id in ["zai/glm-5.4", "xai/grok-4.7", "xai/grok-4.3", "deepseek/deepseek-v4.1-flash"] {
            let request = try await request(.ompPass, id, defaultChat)
            let body = try json(request)
            XCTAssertEqual(request.url?.path, "/v1/chat/completions", id)
            XCTAssertEqual(Set(body.keys), ["model", "messages", "stream", "temperature"], id)
        }
    }

    func testSamplingIsLeftOutOnlyForGemini4() async throws {
        for id in gemini4 {
            try await assertSampling(.ompPass, id, temperature: false, topP: false)
        }
        for id in ["zai/glm-5.4", "xai/grok-4.7", "xai/grok-4.3"] {
            try await assertSampling(.ompPass, id, temperature: true, topP: true)
        }
    }

    func testCustomParametersCannotBringSamplingBackForGemini4() async throws {
        let controls = GenerationControls(providerSpecific: [
            "temperature": AnyCodable(0.9), "top_p": AnyCodable(0.5), "top_k": AnyCodable(40), "seed": AnyCodable(7),
        ])
        let body = try json(try await request(.ompPass, "google/gemini-4-helium", controls))
        XCTAssertEqual(Set(body.keys), ["model", "messages", "stream", "seed"])
    }

    func testEffortStaysInsideEachModelsBand() async throws {
        let medium = ReasoningControls(enabled: true, effort: .medium)
        try await assertEffort(.flat, .ompPass, "zai/glm-5.4", [(atMax, "max"), (medium, "high"), (off, "low"), (nil, nil)])
        try await assertEffort(.flat, .ompPass, "xai/grok-4.7", [(atMax, "xhigh"), (medium, "medium"), (off, "low"), (nil, nil)])
        try await assertEffort(.flat, .ompPass, "xai/grok-4.3", [(atMax, "high"), (medium, "medium"), (off, "low"), (nil, nil)])
        try await assertEffort(
            .flat, .ompPass, "google/gemini-4-helium", [(atMax, "xhigh"), (medium, "medium"), (off, "low"), (nil, nil)]
        )
    }

    func testDefaultEffortsMatchTheVendors() {
        let defaults: [String: ReasoningEffort] = [
            "zai/glm-5.4": .max, "xai/grok-4.7": .high, "xai/grok-4.3": .low, "google/gemini-4-helium": .high,
        ]
        for (id, effort) in defaults {
            XCTAssertEqual(ModelCatalog.entry(for: id, provider: .ompPass)?.reasoningConfig?.defaultEffort, effort, id)
        }
    }
}
