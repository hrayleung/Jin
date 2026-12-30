import SwiftUI

/// The omp pass settings both speech plugins share. A model's voice, language and the like come from its own form, in
/// the sheet that chats use too.
struct OMPPassSpeechSettingsSection: View {
    let optionsTitle: String
    let apiKey: String
    let models: [SpeechProviderModelChoice]
    @Binding var baseURL: String
    @Binding var model: String
    @Binding var optionsJSON: String

    @State private var isEditingOptions = false

    private var options: [String: JSONValue] {
        OMPPassMediaControls(json: optionsJSON)?.values(for: model) ?? [:]
    }

    var body: some View {
        JinSettingsSection("omp pass") {
            JinSettingsTextFieldRow("Base URL", text: $baseURL, usesMonospacedFont: true)

            JinSettingsPickerRow(
                "Model",
                supportingText: "Tap Test Connection to load every model. Each use is billed to your omp pass media budget.",
                selection: $model
            ) {
                ForEach(models) { model in
                    Text(model.name).tag(model.id)
                }
            }

            JinSettingsControlRow(optionsTitle) {
                Button(options.isEmpty ? "Choose…" : "\(options.count) set…") { isEditingOptions = true }
                    .controlSize(.small)
                    .disabled(apiKey.isEmpty)
            }
        }
        .sheet(isPresented: $isEditingOptions) {
            OMPPassMediaOptionsSheet(
                modelName: models.first { $0.id == model }?.name ?? model,
                showsAttachments: false,
                saved: options,
                loadForm: { [baseURL, apiKey, model] in
                    try await OMPPassMediaClient(baseURL: baseURL, apiKey: apiKey).modelDetail(model)
                },
                onSave: { values in
                    optionsJSON = values.isEmpty ? "" : OMPPassMediaControls(modelID: model, values: values).json
                }
            )
        }
    }
}
