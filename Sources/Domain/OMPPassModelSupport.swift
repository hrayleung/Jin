import Foundation

/// Which Stencil Cloud models aren't chat models.
enum OMPPassModelSupport {
    /// The media models hosted on fal. Each runs as a job, filled in from the model's own input form.
    static func runsAsMediaJob(_ modelID: String) -> Bool {
        modelID.lowercased().hasPrefix("fal/")
    }

    /// xAI's own ID for a Grok Imagine image model, such as `grok-imagine-image-2.0`. These have xAI's image settings.
    static func grokImageModelID(_ modelID: String) -> String? {
        let id = modelID.lowercased()
        guard id.hasPrefix("xai/") else { return nil }
        let grokID = String(id.dropFirst("xai/".count))
        return XAIModelSupport.isImageGenerationModelID(grokID) ? grokID : nil
    }
}
