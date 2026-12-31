import Foundation

/// A media model's options while they are edited. Numbers and text stay as typed until they are saved.
struct OMPPassMediaOptionsDraft {
    /// Options shown together.
    struct Section: Identifiable {
        /// `nil` when the sheet has just one section, which needs no heading.
        let title: String?
        let fields: [OMPPassMediaSchema.Field]

        var id: String { title ?? "" }
    }

    let fields: [OMPPassMediaSchema.Field]
    private var values: [String: JSONValue] = [:]
    private var typed: [String: String] = [:]

    /// Saved values the model no longer takes are left out.
    init(schema: OMPPassMediaSchema, saved: [String: JSONValue]) {
        fields = schema.options
        for field in fields {
            guard let value = saved[field.name], field.accepts(value) else { continue }
            if field.isTyped {
                typed[field.name] = Self.text(for: value)
            } else {
                values[field.name] = value
            }
        }
    }

    /// What the model insists on first, then its own options, then each group of them, such as the settings of a voice.
    var sections: [Section] {
        let single = fields.filter { $0.group == nil }
        var sections: [(title: String, fields: [OMPPassMediaSchema.Field])] = [
            ("Required", single.filter(\.isRequired)), ("Options", single.filter { !$0.isRequired }),
        ]
        for field in fields {
            guard let title = field.group?.title else { continue }
            if let index = sections.firstIndex(where: { $0.title == title }) {
                sections[index].fields.append(field)
            } else {
                sections.append((title, [field]))
            }
        }
        sections.removeAll { $0.fields.isEmpty }
        let isOnlyOptions = sections.count == 1 && sections[0].title == "Options"
        return sections.map { Section(title: isOnlyOptions ? nil : $0.title, fields: $0.fields) }
    }

    // MARK: - Editing

    func choiceIndex(for field: OMPPassMediaSchema.Field) -> Int? {
        guard case .choice(let choices) = field.format, let value = values[field.name] else { return nil }
        return choices.firstIndex(of: value)
    }

    mutating func choose(_ index: Int?, for field: OMPPassMediaSchema.Field) {
        guard case .choice(let choices) = field.format else { return }
        values[field.name] = index.flatMap { choices.indices.contains($0) ? choices[$0] : nil }
    }

    func isOn(_ field: OMPPassMediaSchema.Field) -> Bool {
        (values[field.name] ?? field.defaultValue) == .bool(true)
    }

    mutating func setOn(_ isOn: Bool, for field: OMPPassMediaSchema.Field) {
        // Back at its default, the option is unset again.
        values[field.name] = .bool(isOn) == (field.defaultValue ?? .bool(false)) ? nil : .bool(isOn)
    }

    func typedText(for field: OMPPassMediaSchema.Field) -> String {
        typed[field.name] ?? ""
    }

    mutating func type(_ text: String, for field: OMPPassMediaSchema.Field) {
        typed[field.name] = text.isEmpty ? nil : text
    }

    mutating func reset() {
        values = [:]
        typed = [:]
    }

    // MARK: - Saving

    var isEmpty: Bool { values.isEmpty && typed.isEmpty }
    var isValid: Bool { fields.allSatisfy { problem(with: $0) == nil } }

    var result: [String: JSONValue] {
        var result = values
        for field in fields {
            if let value = typedValue(of: field), field.accepts(value) { result[field.name] = value }
            // A switch the model insists on has no "unset", so off is an answer.
            if field.isRequired, field.format == .toggle, result[field.name] == nil { result[field.name] = .bool(false) }
        }
        return result
    }

    /// What is wrong with what was typed, if anything.
    func problem(with field: OMPPassMediaSchema.Field) -> String? {
        guard let text = typed[field.name]?.trimmedNonEmpty else { return nil }
        if let value = typedValue(of: field), field.accepts(value) { return nil }
        switch field.format {
        case .number(let minimum, let maximum, let isInteger):
            let kind = isInteger ? "a whole number" : "a number"
            switch (minimum.map(Self.numberText), maximum.map(Self.numberText)) {
            case (let low?, let high?): return "Enter \(kind) from \(low) to \(high)."
            case (let low?, nil): return "Enter \(kind) of at least \(low)."
            case (nil, let high?): return "Enter \(kind) up to \(high)."
            case (nil, nil): return "Enter \(kind)."
            }
        case .text(let maxLength?):
            return "Too long by \(text.count - maxLength) characters."
        default:
            return nil
        }
    }

    private func typedValue(of field: OMPPassMediaSchema.Field) -> JSONValue? {
        guard let text = typed[field.name]?.trimmedNonEmpty else { return nil }
        if case .number = field.format { return Double(text).map(JSONValue.number) }
        return .string(text)
    }

    // MARK: - Showing values

    /// A choice, or a default, in words. The model a tool runs on goes by its own name.
    static func label(for value: JSONValue, of field: OMPPassMediaSchema.Field) -> String {
        guard case .string(let text) = value, case .choice = field.format, !field.name.hasSuffix("model") else { return Self.text(for: value) }
        return OMPPassMediaSchema.choiceLabel(text)
    }

    static func text(for value: JSONValue) -> String {
        switch value {
        case .string(let text): return text
        case .number(let number): return numberText(number)
        case .bool(let isOn): return isOn ? "On" : "Off"
        case .null, .array, .object: return ""
        }
    }

    /// `28`, not `28.0`.
    private static func numberText(_ number: Double) -> String {
        number.rounded() == number && abs(number) < 1e15 ? String(Int(number)) : String(number)
    }
}

private extension OMPPassMediaSchema.Field {
    var isTyped: Bool {
        switch format {
        case .text, .number: return true
        case .choice, .toggle, .file, .unsupported: return false
        }
    }
}
