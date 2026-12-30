import Foundation

/// Options the user set for one of Stencil Cloud's media models. Every model has its own, so they are only ever used
/// with the model they were set for.
struct OMPPassMediaControls: Codable, Equatable, Sendable {
    var modelID: String
    /// By field name. An option the user left alone isn't here, and the model applies its own default.
    var values: [String: JSONValue]

    func values(for modelID: String) -> [String: JSONValue] {
        self.modelID.caseInsensitiveCompare(modelID) == .orderedSame ? values : [:]
    }
}

/// Preferences hold text.
extension OMPPassMediaControls {
    init?(json: String?) {
        guard let json, let decoded = try? JSONDecoder().decode(Self.self, from: Data(json.utf8)) else { return nil }
        self = decoded
    }

    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}
