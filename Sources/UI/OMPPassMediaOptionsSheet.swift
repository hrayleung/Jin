import SwiftUI

/// The options of a media model, laid out from the form Stencil Cloud serves for it.
struct OMPPassMediaOptionsSheet: View {
    let modelName: String
    /// Off where the files come from elsewhere, such as a recording to transcribe.
    var showsAttachments = true
    let saved: [String: JSONValue]
    let loadForm: () async throws -> OMPPassMediaModelDetail
    let onSave: ([String: JSONValue]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: OMPPassMediaOptionsDraft?
    @State private var attachments: String?
    @State private var loadError: String?
    @State private var attempt = 0

    var body: some View {
        JinSheet(modelName, subtitle: attachments) {
            if let draft {
                form(draft)
            } else if let loadError {
                failure(loadError)
            } else {
                ProgressView()
                    .controlSize(.small)
            }
        } actions: {
            if draft?.isEmpty == false {
                Button("Reset") { draft?.reset() }
                Spacer()
            }
            Button("Cancel") { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("Save") {
                if let draft { onSave(draft.result) }
                dismiss()
            }
            .disabled(draft?.isValid != true)
            .keyboardShortcut(.defaultAction)
        }
        .frame(width: 560, height: 540)
        .task(id: attempt) { await load() }
    }

    private func load() async {
        loadError = nil
        do {
            let detail = try await loadForm()
            attachments = showsAttachments ? detail.schema.attachmentSummary : nil
            draft = OMPPassMediaOptionsDraft(schema: detail.schema, saved: saved)
        } catch {
            guard !Task.isCancelled else { return }
            loadError = error.localizedDescription
        }
    }

    private func failure(_ message: String) -> some View {
        VStack(spacing: JinSpacing.medium) {
            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
            Button("Try Again") { attempt += 1 }
        }
        .padding(JinSpacing.large)
    }

    // MARK: - Form

    @ViewBuilder
    private func form(_ draft: OMPPassMediaOptionsDraft) -> some View {
        if draft.fields.isEmpty {
            Text("This model has no options.")
                .foregroundStyle(.secondary)
        } else {
            JinSettingsPage(horizontalPadding: 0, verticalPadding: 0) {
                ForEach(draft.sections) { section in
                    if let title = section.title {
                        JinSettingsSection(title) {
                            ForEach(section.fields) { row($0) }
                        }
                    } else {
                        Section {
                            ForEach(section.fields) { row($0) }
                        }
                        .listRowBackground(JinSemanticColor.controlGroup)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ field: OMPPassMediaSchema.Field) -> some View {
        Group {
            switch field.format {
            case .choice(let choices):
                JinSettingsPickerRow(field.title, supportingText: shortHelp(field), selection: choice(field)) {
                    Text(defaultLabel(field)).tag(Int?.none)
                    ForEach(choices.indices, id: \.self) { index in
                        Text(OMPPassMediaOptionsDraft.label(for: choices[index], of: field)).tag(Int?.some(index))
                    }
                }
            case .toggle:
                JinSettingsToggleRow(field.title, supportingText: shortHelp(field), isOn: toggle(field))
            case .number, .text:
                VStack(alignment: .leading, spacing: JinSpacing.xSmall) {
                    JinSettingsTextFieldRow(
                        field.title, prompt: defaultLabel(field), supportingText: shortHelp(field), text: typed(field)
                    )
                    if let problem = draft?.problem(with: field) {
                        JinSettingsErrorText(text: problem)
                    }
                }
            case .file, .unsupported:
                EmptyView()
            }
        }
        .help(field.help ?? "")
    }

    private func defaultLabel(_ field: OMPPassMediaSchema.Field) -> String {
        let value = field.defaultValue.map { OMPPassMediaOptionsDraft.label(for: $0, of: field) } ?? ""
        if !value.isEmpty { return "Default (\(value.prefix(60)))" }
        return field.isRequired ? "Choose…" : "Default"
    }

    /// Some descriptions run to a thousand characters. The tooltip has all of it.
    private func shortHelp(_ field: OMPPassMediaSchema.Field) -> String? {
        guard let help = field.help?.split(whereSeparator: \.isWhitespace).joined(separator: " "), !help.isEmpty else { return nil }
        guard help.count > 180 else { return help }
        return "\(help.prefix(180).trimmingCharacters(in: .whitespaces))…"
    }

    private func choice(_ field: OMPPassMediaSchema.Field) -> Binding<Int?> {
        Binding(get: { draft?.choiceIndex(for: field) }, set: { draft?.choose($0, for: field) })
    }

    private func toggle(_ field: OMPPassMediaSchema.Field) -> Binding<Bool> {
        Binding(get: { draft?.isOn(field) ?? false }, set: { draft?.setOn($0, for: field) })
    }

    private func typed(_ field: OMPPassMediaSchema.Field) -> Binding<String> {
        Binding(get: { draft?.typedText(for: field) ?? "" }, set: { draft?.type($0, for: field) })
    }
}
