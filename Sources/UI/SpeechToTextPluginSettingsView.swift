import SwiftUI

struct SpeechToTextPluginSettingsView: View {
    @AppStorage(AppPreferenceKeys.sttProvider) var providerRaw = SpeechToTextProvider.groq.rawValue
    @AppStorage(AppPreferenceKeys.sttAddRecordingAsFile) var addRecordingAsFile = false

    @AppStorage(AppPreferenceKeys.sttOpenAIBaseURL) var openAIBaseURL = OpenAIAudioClient.Constants.defaultBaseURL.absoluteString
    @AppStorage(AppPreferenceKeys.sttOpenAIModel) var openAIModel = SpeechProviderModelCatalog.defaultOpenAISpeechToTextModelID
    @AppStorage(AppPreferenceKeys.sttOpenAILanguage) var openAILanguage = ""
    @AppStorage(AppPreferenceKeys.sttOpenAIKeywords) var openAIKeywords = ""
    @AppStorage(AppPreferenceKeys.sttOpenAIPrompt) var openAIPrompt = ""
    @AppStorage(AppPreferenceKeys.sttOpenAITranslateToEnglish) var openAITranslateToEnglish = false
    @AppStorage(AppPreferenceKeys.sttOpenAIResponseFormat) var openAIResponseFormat = "json"
    @AppStorage(AppPreferenceKeys.sttOpenAITemperature) var openAITemperature = 0.0
    @AppStorage(AppPreferenceKeys.sttOpenAITimestampGranularitiesJSON) var openAITimestampGranularitiesJSON = "[]"

    @AppStorage(AppPreferenceKeys.sttGroqBaseURL) var groqBaseURL = GroqAudioClient.Constants.defaultBaseURL.absoluteString
    @AppStorage(AppPreferenceKeys.sttGroqModel) var groqModel = SpeechProviderModelCatalog.defaultGroqSpeechToTextModelID
    @AppStorage(AppPreferenceKeys.sttGroqLanguage) var groqLanguage = ""
    @AppStorage(AppPreferenceKeys.sttGroqPrompt) var groqPrompt = ""
    @AppStorage(AppPreferenceKeys.sttGroqTranslateToEnglish) var groqTranslateToEnglish = false
    @AppStorage(AppPreferenceKeys.sttGroqResponseFormat) var groqResponseFormat = "json"
    @AppStorage(AppPreferenceKeys.sttGroqTemperature) var groqTemperature = 0.0
    @AppStorage(AppPreferenceKeys.sttGroqTimestampGranularitiesJSON) var groqTimestampGranularitiesJSON = "[]"

    @AppStorage(AppPreferenceKeys.sttMistralBaseURL) var mistralBaseURL = ProviderType.mistral.defaultBaseURL ?? "https://api.mistral.ai/v1"
    @AppStorage(AppPreferenceKeys.sttMistralModel) var mistralModel = SpeechProviderModelCatalog.defaultMistralSpeechToTextModelID
    @AppStorage(AppPreferenceKeys.sttMistralLanguage) var mistralLanguage = ""
    @AppStorage(AppPreferenceKeys.sttMistralPrompt) var mistralPrompt = ""
    @AppStorage(AppPreferenceKeys.sttMistralResponseFormat) var mistralResponseFormat = "json"
    @AppStorage(AppPreferenceKeys.sttMistralTemperature) var mistralTemperature = 0.0
    @AppStorage(AppPreferenceKeys.sttMistralTimestampGranularitiesJSON) var mistralTimestampGranularitiesJSON = "[]"
    @AppStorage(AppPreferenceKeys.sttMistralDiarize) var mistralDiarize = false

    @AppStorage(AppPreferenceKeys.sttOpenRouterBaseURL) var openRouterBaseURL = OpenRouterAudioClient.Constants.defaultBaseURL.absoluteString
    @AppStorage(AppPreferenceKeys.sttOpenRouterModel) var openRouterModel = SpeechProviderModelCatalog.defaultOpenRouterSpeechToTextModelID
    @AppStorage(AppPreferenceKeys.sttOpenRouterLanguage) var openRouterLanguage = ""
    @AppStorage(AppPreferenceKeys.sttOpenRouterTemperature) var openRouterTemperature = 0.0
    @AppStorage(AppPreferenceKeys.sttOpenRouterResponseFormat) var openRouterResponseFormat = "json"
    @AppStorage(AppPreferenceKeys.sttOpenRouterTimestampGranularitiesJSON) var openRouterTimestampGranularitiesJSON = "[]"

    @AppStorage(AppPreferenceKeys.sttOMPPassBaseURL) var ompPassBaseURL = OMPPassAdapter.v1BaseURL(from: nil)
    @AppStorage(AppPreferenceKeys.sttOMPPassModel) var ompPassModel = SpeechProviderModelCatalog.defaultOMPPassSpeechToTextModelID
    @AppStorage(AppPreferenceKeys.sttOMPPassOptionsJSON) var ompPassOptionsJSON = ""

    @AppStorage(AppPreferenceKeys.sttElevenLabsBaseURL) var elevenLabsBaseURL = ElevenLabsSTTClient.Constants.defaultBaseURL.absoluteString
    @AppStorage(AppPreferenceKeys.sttElevenLabsModel) var elevenLabsModel = SpeechProviderModelCatalog.defaultElevenLabsSpeechToTextModelID
    @AppStorage(AppPreferenceKeys.sttElevenLabsLanguageCode) var elevenLabsLanguageCode = ""
    @AppStorage(AppPreferenceKeys.sttElevenLabsTagAudioEvents) var elevenLabsTagAudioEvents = true
    @AppStorage(AppPreferenceKeys.sttElevenLabsNoVerbatim) var elevenLabsNoVerbatim = false
    @AppStorage(AppPreferenceKeys.sttElevenLabsDiarize) var elevenLabsDiarize = false
    @AppStorage(AppPreferenceKeys.sttElevenLabsNumSpeakers) var elevenLabsNumSpeakers = 2
    @AppStorage(AppPreferenceKeys.sttElevenLabsTimestampsGranularity) var elevenLabsTimestampsGranularity = "word"
    @AppStorage(AppPreferenceKeys.sttElevenLabsFileFormat) var elevenLabsFileFormat = "other"
    @AppStorage(AppPreferenceKeys.sttElevenLabsTemperature) var elevenLabsTemperature = 0.0

    @State var apiKey = ""
    @State var isKeyVisible = false
    @State var isTesting = false
    @State var statusMessage: String?
    @State var statusIsError = false
    @State var hasLoadedKey = false
    @State var lastPersistedAPIKey = ""
    @State var autoSaveTask: Task<Void, Never>?
    @State var openAIModels: [SpeechProviderModelChoice] = []
    @State var openRouterModels: [SpeechProviderModelChoice] = []
    @State var ompPassModels: [SpeechProviderModelChoice] = []
    @State var groqModels: [SpeechProviderModelChoice] = []
    @State var mistralModels: [SpeechProviderModelChoice] = []
    @State var elevenLabsModels: [SpeechProviderModelChoice] = []
    @State var isLoadingModels = false

    var provider: SpeechToTextProvider? {
        SpeechToTextProvider(rawValue: providerRaw)
    }

    var currentAPIKeyPreferenceKey: String? {
        guard let provider else { return nil }
        let preferenceKey = SpeechPluginPreferenceSupport.speechToTextAPIKeyPreferenceKey(for: provider)
        return preferenceKey.isEmpty ? nil : preferenceKey
    }

    var trimmedAPIKey: String {
        apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        JinSettingsPage(title: "Speech to Text") {
            JinSettingsSection("Provider") {
                JinSettingsPickerRow("Provider", selection: $providerRaw) {
                    ForEach(SpeechToTextProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider.rawValue)
                    }
                }
                .onChange(of: providerRaw) { oldProviderRaw, _ in
                    autoSaveTask?.cancel()
                    if hasLoadedKey {
                        persistAPIKeyIfNeeded(forProviderRaw: oldProviderRaw, showSavedStatus: false)
                    }
                    // The draft still belongs to the previous provider until loading finishes.
                    hasLoadedKey = false
                    Task { await loadExistingKeyAndMaybeModels() }
                    NotificationCenter.default.post(name: .pluginCredentialsDidChange, object: nil)
                }

                JinSettingsSecureFieldRow(
                    "API Key",
                    prompt: "Paste API key",
                    text: $apiKey,
                    isRevealed: $isKeyVisible,
                    revealHelp: "Show API key",
                    concealHelp: "Hide API key"
                )

                PluginCredentialActionsView(
                    canTestConnection: !trimmedAPIKey.isEmpty,
                    canClear: !trimmedAPIKey.isEmpty,
                    isTesting: isTesting,
                    showsProgress: isTesting || isLoadingModels,
                    statusMessage: statusMessage,
                    statusIsError: statusIsError,
                    onTestConnection: testConnection,
                    onClear: clearKey
                )
            }

            JinSettingsSection("Recording") {
                JinSettingsToggleRow(
                    "Attach recordings as audio files",
                    supportingText: "Skips transcription and sends the audio itself, for models that accept audio input.",
                    isOn: $addRecordingAsFile
                )
            }

            providerSpecificSettings
        }
        .task {
            await loadExistingKeyAndMaybeModels()
        }
        .onChange(of: apiKey) { _, _ in
            guard hasLoadedKey else { return }
            scheduleAutoSave()
        }
        .onDisappear {
            autoSaveTask?.cancel()
            if hasLoadedKey { persistAPIKeyIfNeeded(forProviderRaw: providerRaw, showSavedStatus: false) }
        }
    }
}
