import SwiftUI

extension ChatView {

    @MainActor
    func presentError(_ message: String) {
        presentedActionError = .from(message: message)
    }

    @MainActor
    func presentError(_ error: Error) {
        presentedActionError = .from(error: error)
    }

    @MainActor
    func presentError(_ presentation: ChatActionErrorPresentation) {
        presentedActionError = presentation
    }

    func chatPresentations<Content: View>(_ content: Content) -> some View {
        content
            .sheet(item: $presentedActionError) { presentation in
                ChatActionErrorSheet(presentation: presentation) {
                    presentedActionError = nil
                }
            }
            .fileImporter(
                isPresented: $isFileImporterPresented,
                allowedContentTypes: supportedAttachmentImportTypes,
                allowsMultipleSelection: true
            ) { result in
                handleAttachmentImport(result)
            }
            .sheet(isPresented: $isExpandedComposerPresented, onDismiss: {
                guard !isComposerHidden else { return }
                DispatchQueue.main.async {
                    isComposerFocused = true
                }
            }) {
                expandedComposerSheet
            }
            .sheet(isPresented: $showingThinkingBudgetSheet) {
                ThinkingBudgetSheetView(
                    usesAdaptiveThinking: anthropicUsesAdaptiveThinking,
                    usesEffortMode: anthropicUsesEffortMode,
                    modelID: activeModelID,
                    modelMaxOutputTokens: AnthropicModelLimits.maxOutputTokens(for: activeModelID),
                    supportedEffortLevels: availableReasoningEffortLevels,
                    thinkingBudgetDraft: $thinkingBudgetDraft,
                    maxTokensDraft: $maxTokensDraft,
                    supportsThinkingDisplayControl: supportsAnthropicThinkingDisplayControl,
                    thinkingDisplaySelection: $anthropicThinkingDisplayDraft,
                    effortSelection: anthropicEffortBinding,
                    isValid: isThinkingBudgetDraftValid,
                    validationWarning: thinkingBudgetValidationWarning,
                    onCancel: { showingThinkingBudgetSheet = false },
                    onSave: {
                        applyThinkingBudgetDraft()
                        showingThinkingBudgetSheet = false
                    }
                )
            }
            .sheet(isPresented: $showingCodeExecutionSheet) {
                CodeExecutionSheetView(
                    draft: $codeExecutionDraft,
                    openAIUseExistingContainer: $codeExecutionOpenAIUseExistingContainer,
                    openAIFileIDsDraft: $codeExecutionOpenAIFileIDsDraft,
                    draftError: $codeExecutionDraftError,
                    providerType: providerType,
                    isValid: isCodeExecutionDraftValid,
                    onCancel: { showingCodeExecutionSheet = false },
                    onSave: { applyCodeExecutionDraft() }
                )
            }
            .sheet(isPresented: $showingContextCacheSheet) {
                ContextCacheSheetView(
                    draft: $contextCacheDraft,
                    ttlPreset: $contextCacheTTLPreset,
                    customTTLDraft: $contextCacheCustomTTLDraft,
                    minTokensDraft: $contextCacheMinTokensDraft,
                    advancedExpanded: $contextCacheAdvancedExpanded,
                    draftError: $contextCacheDraftError,
                    providerType: providerType,
                    supportsExplicitMode: supportsExplicitContextCacheMode,
                    supportsStrategy: supportsContextCacheStrategy,
                    supportsTTL: supportsContextCacheTTL,
                    usesGPT62CacheTTL: usesGPT62CacheTTL,
                    supportsAdvancedOptions: contextCacheSupportsAdvancedOptions,
                    summaryText: contextCacheSummaryText,
                    guidanceText: contextCacheGuidanceText,
                    isValid: isContextCacheDraftValid,
                    onCancel: { showingContextCacheSheet = false },
                    onSave: { applyContextCacheDraft() }
                )
            }
            .sheet(isPresented: $showingAnthropicWebSearchSheet) {
                AnthropicWebSearchSheetView(
                    domainMode: $anthropicWebSearchDomainMode,
                    allowedDomainsDraft: $anthropicWebSearchAllowedDomainsDraft,
                    blockedDomainsDraft: $anthropicWebSearchBlockedDomainsDraft,
                    locationDraft: $anthropicWebSearchLocationDraft,
                    draftError: $anthropicWebSearchDraftError,
                    onCancel: { showingAnthropicWebSearchSheet = false },
                    onSave: { applyAnthropicWebSearchDraft() }
                )
            }
            .sheet(isPresented: $showingGoogleMapsSheet) {
                GoogleMapsSheetView(
                    draft: $googleMapsDraft,
                    latitudeDraft: $googleMapsLatitudeDraft,
                    longitudeDraft: $googleMapsLongitudeDraft,
                    languageCodeDraft: $googleMapsLanguageCodeDraft,
                    draftError: $googleMapsDraftError,
                    providerType: providerType,
                    isValid: isGoogleMapsDraftValid,
                    onCancel: { showingGoogleMapsSheet = false },
                    onSave: { applyGoogleMapsDraft() }
                )
            }
            .sheet(isPresented: $showingImageGenerationSheet) {
                ImageGenerationSheetView(
                    draft: $imageGenerationDraft,
                    seedDraft: $imageGenerationSeedDraft,
                    compressionQualityDraft: $imageGenerationCompressionQualityDraft,
                    draftError: $imageGenerationDraftError,
                    providerType: providerType,
                    supportsImageSizeControl: supportsCurrentModelImageSizeControl,
                    supportedAspectRatios: supportedCurrentModelImageAspectRatios,
                    supportedImageSizes: supportedCurrentModelImageSizes,
                    isValid: isImageGenerationDraftValid,
                    onCancel: { showingImageGenerationSheet = false },
                    onSave: { applyImageGenerationDraft() }
                )
            }
            .sheet(isPresented: $showingOMPPassMediaOptionsSheet) {
                ompPassMediaOptionsSheet
            }
            .sheet(isPresented: $showingOpenAIImageAnimationSheet) {
                OpenAIImageAnimationSheetView(controls: controls.openaiImageGeneration) { count, duration in
                    guard OpenAIImageModelSupport.profile(for: lowerModelID)?.family == .gptImage26,
                          controls.openaiImageGeneration?.outputFormat == .gif else { return }
                    updateOpenAIImageGeneration {
                        $0.frameCount = count
                        $0.frameDurationMilliseconds = duration
                    }
                }
            }
            .sheet(isPresented: $showingOpenAIImageCustomSizeSheet) {
                OpenAIImageCustomSizeSheetView(
                    modelID: openAIImageCustomSizeTargetModelID.isEmpty ? lowerModelID : openAIImageCustomSizeTargetModelID,
                    currentSize: controls.openaiImageGeneration?.size,
                    outputFormat: openAIImageCustomSizeTargetFormat,
                    onCancel: { dismissOpenAIImageCustomSizeSheet() },
                    onSave: { size in
                        handleOpenAIImageCustomSizeSave(size)
                    }
                )
            }
            .sheet(isPresented: $showingClaudeManagedAgentSessionSettingsSheet) {
                ClaudeManagedAgentSessionSettingsSheetView(
                    agentIDDraft: $claudeManagedAgentIDDraft,
                    environmentIDDraft: $claudeManagedEnvironmentIDDraft,
                    agentDisplayNameDraft: $claudeManagedAgentDisplayNameDraft,
                    environmentDisplayNameDraft: $claudeManagedEnvironmentDisplayNameDraft,
                    draftError: $claudeManagedAgentSettingsDraftError,
                    availableAgents: claudeManagedAvailableAgents,
                    availableEnvironments: claudeManagedAvailableEnvironments,
                    isRefreshingResources: isRefreshingClaudeManagedSessionResources,
                    providerDefaultAgentID: claudeManagedProviderDefaultAgentID,
                    providerDefaultEnvironmentID: claudeManagedProviderDefaultEnvironmentID,
                    providerDefaultAgentDisplayName: claudeManagedProviderDefaultAgentDisplayName,
                    providerDefaultEnvironmentDisplayName: claudeManagedProviderDefaultEnvironmentDisplayName,
                    onRefreshResources: {
                        Task { await refreshClaudeManagedAgentSessionResources(force: true) }
                    },
                    onUseProviderDefaults: useClaudeManagedProviderDefaultsForSettingsDraft,
                    onCancel: { showingClaudeManagedAgentSessionSettingsSheet = false },
                    onSave: { applyClaudeManagedAgentSessionSettingsDraft() }
                )
            }
            .sheet(item: activeManagedAgentInteractionBinding) { item in
                ManagedAgentInteractionSheetView(request: item.request) { response in
                    resolveManagedAgentInteraction(item, response: response)
                }
            }
    }
}
