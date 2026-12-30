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
