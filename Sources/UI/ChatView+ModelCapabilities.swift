import SwiftUI
import SwiftData

// MARK: - Model Info & Media Generation Capabilities

extension ChatView {

    // MARK: - Model Info

    var selectedModelInfo: ModelInfo? {
        if providerType == .claudeManagedAgents {
            let storedControls = storedGenerationControls()
            if let model = ChatModelCapabilitySupport.resolvedClaudeManagedAgentModelInfo(
                threadModelID: activeModelID,
                providerEntity: currentProvider,
                threadControls: storedControls
            ) {
                return ChatModelCapabilitySupport.normalizedSelectedModelInfo(
                    model,
                    providerType: providerType
                )
            }
        }

        guard let model = ChatModelCapabilitySupport.resolvedModelInfo(
            modelID: activeModelID,
            providerEntity: currentProvider,
            providerType: providerType
        ) else {
            return nil
        }

        return ChatModelCapabilitySupport.normalizedSelectedModelInfo(
            model,
            providerType: providerType
        )
    }

    var resolvedModelSettings: ResolvedModelSettings? {
        guard let model = selectedModelInfo else { return nil }
        return ModelSettingsResolver.resolve(model: model, providerType: providerType)
    }

    var lowerModelID: String {
        activeModelID.lowercased()
    }

    func resolvedModelInfo(
        for modelID: String,
        providerEntity: ProviderConfigEntity?,
        providerType: ProviderType?,
        availableModels: [ModelInfo]? = nil
    ) -> ModelInfo? {
        ChatModelCapabilitySupport.resolvedModelInfo(
            modelID: modelID,
            providerEntity: providerEntity,
            providerType: providerType,
            availableModels: availableModels
        )
    }

    func effectiveModelID(
        for modelID: String,
        providerEntity: ProviderConfigEntity?,
        providerType: ProviderType?,
        availableModels: [ModelInfo]? = nil
    ) -> String {
        if providerType == .claudeManagedAgents {
            let storedControls = storedGenerationControls()
            let resolvedControls = resolvedClaudeManagedControls(
                for: providerEntity?.id ?? activeProviderID,
                threadControls: storedControls
            )
            return ClaudeManagedAgentRuntime.resolvedRuntimeModelID(
                threadModelID: modelID,
                controls: resolvedControls
            )
        }
        return ChatModelCapabilitySupport.effectiveModelID(
            modelID: modelID,
            providerEntity: providerEntity,
            providerType: providerType,
            availableModels: availableModels
        )
    }

    func canonicalModelID(for providerID: String, modelID: String) -> String {
        let providerEntity = providers.first(where: { $0.id == providerID })
        let providerType = providerEntity.flatMap { ProviderType(rawValue: $0.typeRaw) }
        if providerType == .claudeManagedAgents {
            let storedControls = providerID == conversationEntity.providerID
                ? storedGenerationControls()
                : nil
            return ClaudeManagedAgentResolutionSupport.canonicalManagedThreadModelID(
                providerID: providerID,
                requestedModelID: modelID,
                fallbackControls: controls,
                storedThreadControls: storedControls,
                applyProviderDefaults: { candidateControls in
                    providers.first(where: { $0.id == providerID })?.applyClaudeManagedDefaults(into: &candidateControls)
                }
            )
        }
        return effectiveModelID(
            for: modelID,
            providerEntity: providerEntity,
            providerType: providerType,
            availableModels: providerEntity?.allModels
        )
    }

    func canonicalizeConversationModelIDIfNeeded() {
        let resolved = canonicalModelID(for: conversationEntity.providerID, modelID: conversationEntity.modelID)
        guard resolved != conversationEntity.modelID else { return }
        conversationEntity.modelID = resolved
        conversationEntity.updatedAt = Date()
        try? modelContext.save()
    }

    func normalizedSelectedModelInfo(_ model: ModelInfo) -> ModelInfo {
        ChatModelCapabilitySupport.normalizedSelectedModelInfo(
            model,
            providerType: providerType
        )
    }

    func normalizedFireworksModelInfo(_ model: ModelInfo) -> ModelInfo {
        ChatModelCapabilitySupport.normalizedFireworksModelInfo(model)
    }

    func normalizedModelInfo(_ model: ModelInfo, for providerType: ProviderType?) -> ModelInfo {
        ChatModelCapabilitySupport.normalizedSelectedModelInfo(model, providerType: providerType)
    }

    // MARK: - Media Generation Capability

    var isImageGenerationModelID: Bool {
        ChatModelCapabilitySupport.isImageGenerationModelID(
            providerType: providerType,
            lowerModelID: lowerModelID,
            openAIImageGenerationModelIDs: Self.openAIImageGenerationModelIDs,
            xAIImageGenerationModelIDs: Self.xAIImageGenerationModelIDs,
            geminiImageGenerationModelIDs: Self.geminiImageGenerationModelIDs
        )
    }

    var isVideoGenerationModelID: Bool {
        ChatModelCapabilitySupport.isVideoGenerationModelID(
            providerType: providerType,
            lowerModelID: lowerModelID,
            xAIVideoGenerationModelIDs: Self.xAIVideoGenerationModelIDs,
            googleVideoGenerationModelIDs: Self.googleVideoGenerationModelIDs
        )
    }

    var supportsNativePDF: Bool {
        ChatModelCapabilitySupport.supportsNativePDF(
            supportsMediaGenerationControl: supportsMediaGenerationControl,
            providerType: providerType,
            resolvedModelSettings: resolvedModelSettings,
            lowerModelID: lowerModelID
        )
    }

    var supportsVision: Bool {
        ChatModelCapabilitySupport.supportsVision(
            resolvedModelSettings: resolvedModelSettings,
            supportsImageGenerationControl: supportsImageGenerationControl,
            supportsVideoGenerationControl: supportsVideoGenerationControl,
            providerType: providerType,
            lowerModelID: lowerModelID
        )
    }

    var supportsAudioInput: Bool {
        ChatModelCapabilitySupport.supportsAudioInput(
            isMistralTranscriptionOnlyModelID: isMistralTranscriptionOnlyModelID,
            resolvedModelSettings: resolvedModelSettings,
            supportsMediaGenerationControl: supportsMediaGenerationControl,
            providerType: providerType,
            lowerModelID: lowerModelID,
            openAIAudioInputModelIDs: Self.openAIAudioInputModelIDs,
            mistralAudioInputModelIDs: Self.mistralAudioInputModelIDs,
            geminiAudioInputModelIDs: Self.geminiAudioInputModelIDs,
            compatibleAudioInputModelIDs: Self.compatibleAudioInputModelIDs,
            fireworksAudioInputModelIDs: Self.fireworksAudioInputModelIDs
        )
    }

    var supportsVideoInput: Bool {
        ChatModelCapabilitySupport.supportsVideoInput(
            resolvedModelSettings: resolvedModelSettings,
            supportsMediaGenerationControl: supportsMediaGenerationControl,
            providerType: providerType,
            lowerModelID: lowerModelID
        )
    }

    var isMistralTranscriptionOnlyModelID: Bool {
        ChatModelCapabilitySupport.isMistralTranscriptionOnlyModelID(
            providerType: providerType,
            lowerModelID: lowerModelID,
            mistralTranscriptionOnlyModelIDs: Self.mistralTranscriptionOnlyModelIDs
        )
    }

    var supportsImageGenerationControl: Bool {
        resolvedModelSettings?.capabilities.contains(.imageGeneration) == true || isImageGenerationModelID
    }

    var supportsVideoGenerationControl: Bool {
        resolvedModelSettings?.capabilities.contains(.videoGeneration) == true || isVideoGenerationModelID
    }

    var supportsMediaGenerationControl: Bool {
        resolvedModelSettings?.capabilities.generatesMedia == true || isImageGenerationModelID || isVideoGenerationModelID
    }

    var supportsImageGenerationWebSearch: Bool {
        ChatModelCapabilitySupport.supportsImageGenerationWebSearch(
            supportsImageGenerationControl: supportsImageGenerationControl,
            resolvedModelSettings: resolvedModelSettings,
            providerType: providerType,
            conversationModelID: activeModelID
        )
    }

    var supportsPDFProcessingControl: Bool {
        return true
    }

    var supportsCurrentModelImageSizeControl: Bool {
        ChatModelCapabilitySupport.supportsCurrentModelImageSizeControl(lowerModelID: lowerModelID)
    }

    var supportedCurrentModelImageAspectRatios: [ImageAspectRatio] {
        ChatModelCapabilitySupport.supportedCurrentModelImageAspectRatios(lowerModelID: lowerModelID)
    }

    var supportedCurrentModelImageSizes: [ImageOutputSize] {
        ChatModelCapabilitySupport.supportedCurrentModelImageSizes(lowerModelID: lowerModelID)
    }

    /// Grok Imagine on omp pass has the image settings of xAI's own API.
    var imageControlsProviderType: ProviderType? {
        ompPassGrokImageModelID == nil ? providerType : .xai
    }

    var imageControlsModelID: String {
        ompPassGrokImageModelID ?? lowerModelID
    }

    private var ompPassGrokImageModelID: String? {
        providerType == .ompPass ? OMPPassModelSupport.grokImageModelID(lowerModelID) : nil
    }

    var isImageGenerationConfigured: Bool {
        ChatModelCapabilitySupport.isImageGenerationConfigured(
            providerType: imageControlsProviderType,
            controls: controls
        )
    }

    var imageGenerationBadgeText: String? {
        ChatModelCapabilitySupport.imageGenerationBadgeText(
            supportsImageGenerationControl: supportsImageGenerationControl,
            providerType: imageControlsProviderType,
            controls: controls,
            isImageGenerationConfigured: isImageGenerationConfigured
        )
    }

    var imageGenerationHelpText: String {
        ChatModelCapabilitySupport.imageGenerationHelpText(
            supportsImageGenerationControl: supportsImageGenerationControl,
            providerType: imageControlsProviderType,
            controls: controls,
            isImageGenerationConfigured: isImageGenerationConfigured
        )
    }

    var isVideoGenerationConfigured: Bool {
        ChatModelCapabilitySupport.isVideoGenerationConfigured(
            providerType: providerType,
            controls: controls
        )
    }

    var videoGenerationBadgeText: String? {
        ChatModelCapabilitySupport.videoGenerationBadgeText(
            supportsVideoGenerationControl: supportsVideoGenerationControl,
            providerType: providerType,
            controls: controls,
            isVideoGenerationConfigured: isVideoGenerationConfigured
        )
    }

    var videoGenerationHelpText: String {
        ChatModelCapabilitySupport.videoGenerationHelpText(
            supportsVideoGenerationControl: supportsVideoGenerationControl,
            providerType: providerType,
            controls: controls,
            isVideoGenerationConfigured: isVideoGenerationConfigured
        )
    }
}
