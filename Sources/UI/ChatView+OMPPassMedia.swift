import SwiftUI

// MARK: - omp pass media options

extension ChatView {
    /// Fal models have options of their own instead of Jin's image and video menus.
    var usesOMPPassMediaOptions: Bool {
        providerType == .ompPass && OMPPassModelSupport.runsAsMediaJob(activeModelID)
    }

    var ompPassMediaOptionCount: Int {
        controls.ompPassMedia?.values(for: activeModelID).count ?? 0
    }

    var ompPassMediaOptionsHelpText: String {
        switch ompPassMediaOptionCount {
        case 0: return "Model Options"
        case 1: return "Model Options: 1 set"
        case let count: return "Model Options: \(count) set"
        }
    }

    var ompPassMediaOptionsSheet: some View {
        let modelID = activeModelID
        let provider = currentProvider.flatMap { try? $0.toDomain() }
        return OMPPassMediaOptionsSheet(
            modelName: currentModelName,
            saved: controls.ompPassMedia?.values(for: modelID) ?? [:],
            loadForm: {
                guard let provider, let adapter = try await ProviderManager().createAdapter(for: provider) as? OMPPassAdapter else {
                    throw LLMError.invalidRequest(message: "Provider not found. Configure it in Settings.")
                }
                return try await adapter.mediaClient.modelDetail(modelID)
            },
            onSave: { values in
                controls.ompPassMedia = values.isEmpty ? nil : OMPPassMediaControls(modelID: modelID, values: values)
                persistControlsToConversation()
            }
        )
    }
}
