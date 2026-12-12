import SwiftUI
import UniformTypeIdentifiers

// MARK: - Composer Helpers

extension ChatView {

    /// Accessor for the composer text. **Only safe to use from action handlers
    /// (button taps, drop callbacks, streaming events, etc.)**. Reading this
    /// from a SwiftUI view body would observe `composerTextStore.text` and
    /// invalidate the body on every keystroke — the whole point of the store
    /// is to keep that observation scoped to the small wrapper hosts.
    var messageText: String {
        get { composerTextStore.text }
        nonmutating set { composerTextStore.text = newValue }
    }

    /// Accessor for the in-bubble user-message editor. **Only safe to use
    /// from action handlers**. Reading this from `ChatView.body` observes
    /// the store and rebuilds the timeline on every keystroke.
    var editingUserMessageText: String {
        get { editingUserMessageTextStore.text }
        nonmutating set { editingUserMessageTextStore.text = newValue }
    }

    /// Accessor for generation controls. **Only safe to use from action
    /// handlers**. Reading this from `ChatView.body` observes the store and
    /// rebuilds the timeline for a thinking / search / MCP click.
    var controls: GenerationControls {
        get { composerControlsStore.controls }
        nonmutating set { composerControlsStore.controls = newValue }
    }

    var trimmedMessageText: String {
        messageText.trimmed
    }

    var trimmedRemoteVideoInputURLText: String {
        remoteVideoInputURLText.trimmed
    }

    var supportsExplicitRemoteVideoURLInput: Bool {
        // Astra's video_read tool requires a Files API upload from a local attachment.
        if (providerType == .openai || providerType == .openaiWebSocket),
           OpenAIModelSupport.isGPT63Astra(activeModelID) {
            return false
        }
        return (supportsVideoGenerationControl && providerType == .xai) || supportsVideoInput
    }

    var canSendDraft: Bool {
        (!trimmedMessageText.isEmpty || !draftAttachments.isEmpty || !draftQuotes.isEmpty) && !isImportingDropAttachments
    }

    var assistantDisplayName: String {
        conversationEntity.assistant?.displayName ?? "Assistant"
    }

    var speechToTextManagerActive: Bool {
        speechToTextManager.isRecording || speechToTextManager.isTranscribing
    }

    var speechToTextSystemImageName: String {
        ChatComposerSupport.speechToTextSystemImageName(
            isRecording: speechToTextManager.isRecording,
            isTranscribing: speechToTextManager.isTranscribing
        )
    }

    var speechToTextActiveColor: Color {
        speechToTextManager.isRecording ? .red : .accentColor
    }

    var speechToTextBadgeText: String? {
        ChatComposerSupport.speechToTextBadgeText(isTranscribing: speechToTextManager.isTranscribing)
    }

    var speechToTextUsesAudioAttachment: Bool {
        ChatComposerSupport.speechToTextUsesAudioAttachment(
            addRecordingAsFile: sttAddRecordingAsFile,
            supportsAudioInput: supportsAudioInput
        )
    }

    var speechToTextReadyForCurrentMode: Bool {
        ChatComposerSupport.speechToTextReadyForCurrentMode(
            usesAudioAttachment: speechToTextUsesAudioAttachment,
            isConfigured: speechToTextConfigured
        )
    }

    var speechToTextHelpText: String {
        ChatComposerSupport.speechToTextHelpText(
            isRecording: speechToTextManager.isRecording,
            isTranscribing: speechToTextManager.isTranscribing,
            usesAudioAttachment: speechToTextUsesAudioAttachment,
            isPluginEnabled: speechToTextPluginEnabled,
            addRecordingAsFile: sttAddRecordingAsFile,
            supportsAudioInput: supportsAudioInput,
            isConfigured: speechToTextConfigured
        )
    }

    var fileAttachmentHelpText: String {
        ChatComposerSupport.fileAttachmentHelpText(
            supportsAudioInput: supportsAudioInput,
            supportsVideoInput: supportsVideoInput,
            supportsNativePDF: supportsNativePDF
        )
    }

    var artifactsHelpText: String {
        ChatComposerSupport.artifactsHelpText(isEnabled: conversationEntity.artifactsEnabled == true)
    }

    var formattedRecordingDuration: String {
        ChatComposerSupport.formattedRecordingDuration(elapsedSeconds: speechToTextManager.elapsedSeconds)
    }

    var supportedAttachmentImportTypes: [UTType] {
        ChatComposerSupport.supportedAttachmentImportTypes
    }

    func toggleSpeechToText() {
        Task { @MainActor in
            do {
                if speechToTextManager.isRecording {
                    if speechToTextUsesAudioAttachment {
                        let clip = try await speechToTextManager.stopAndCollectRecording()
                        let attachment = try await AttachmentImportPipeline.importRecordedAudioClip(clip)
                        draftAttachments.append(attachment)
                        isComposerFocused = true
                        return
                    }

                    let config = try await currentSpeechToTextTranscriptionConfig()
                    let text = try await speechToTextManager.stopAndTranscribe(config: config)
                    if let trimmed = text.trimmedNonEmpty {
                        if messageText.isEmpty {
                            messageText = trimmed
                        } else {
                            let separator = messageText.hasSuffix("\n") ? "\n" : "\n\n"
                            messageText += separator + trimmed
                        }
                        isComposerFocused = true
                    }
                    return
                }

                guard speechToTextPluginEnabled else { return }
                if speechToTextUsesAudioAttachment {
                    try await speechToTextManager.startRecording()
                    return
                }

                _ = try await currentSpeechToTextTranscriptionConfig() // Validate configured
                try await speechToTextManager.startRecording()
            } catch {
                speechToTextManager.cancelAndCleanup()
                presentError(error.localizedDescription)
            }
        }
    }
}
