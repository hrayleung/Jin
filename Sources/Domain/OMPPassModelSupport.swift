import Foundation

/// Which Stencil Cloud models aren't chat models.
enum OMPPassModelSupport {
    /// The media models hosted on fal. Each runs as a job, filled in from the model's own input form.
    static func runsAsMediaJob(_ modelID: String) -> Bool {
        modelID.lowercased().hasPrefix("fal/")
    }
}
