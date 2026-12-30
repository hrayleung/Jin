import Foundation

/// Fills in a media model's input form from the conversation.
///
/// Everything that can be wrong is reported here, before a file is uploaded or a job is billed.
struct OMPPassMediaInputBuilder {
    /// A form ready to submit once its files are uploaded.
    struct Request: Equatable {
        struct FileInput: Equatable {
            let field: String
            let isList: Bool
            let sources: [OMPPassMediaSource]
        }

        var values: [String: JSONValue]
        var files: [FileInput]
    }

    let modelName: String
    let schema: OMPPassMediaSchema
    /// Options the user set, by field name.
    var options: [String: JSONValue] = [:]

    func request(from messages: [Message]) throws -> Request {
        guard let message = messages.last(where: { $0.role == .user }) else {
            throw LLMError.invalidRequest(message: "Send a message first.")
        }
        if let unreadable = Self.unreadableFilename(in: message) {
            throw LLMError.invalidRequest(message: "\(modelName) can't read \(unreadable). Remove it and send again.")
        }
        var values = optionValues()
        if let field = schema.promptField, let prompt = Self.prompt(in: message) {
            if case .text(let maxLength?) = field.format, prompt.count > maxLength {
                throw LLMError.invalidRequest(
                    message: "This prompt is \(prompt.count) characters long. \(modelName) takes up to \(maxLength)."
                )
            }
            values[field.name] = .string(prompt)
        }

        let attachments = Self.attachments(in: message)
        let earlier = messages.prefix { $0.id != message.id }
        let required = requiredFields(filled: Set(values.keys), attached: Set(attachments.keys))
        var files: [Request.FileInput] = []
        for kind in OMPPassMediaFileKind.allCases {
            files += try fileInputs(
                kind,
                attached: attachments[kind] ?? [],
                required: required,
                earlier: Array(earlier)
            )
        }

        let filled = Set(values.keys).union(files.map(\.field))
        try checkNothingIsMissing(required.subtracting(filled))
        return Request(values: values, files: files)
    }

    // MARK: - Options

    private func optionValues() -> [String: JSONValue] {
        var values: [String: JSONValue] = [:]
        for field in schema.options {
            guard let value = options[field.name], field.accepts(value) else { continue }
            if let group = field.group {
                var members = values[group.name]?.objectValue ?? group.defaults
                members[group.member] = value
                values[group.name] = .object(members)
            } else {
                values[field.name] = value
            }
        }
        // Cloud's jobs return links, so a model that answers inline by default has to be told not to.
        if let inline = schema.field(named: OMPPassMediaSchema.inlineResultFieldName),
           inline.format == .toggle, inline.defaultValue == .bool(true) {
            values[inline.name] = .bool(false)
        }
        return values
    }

    // MARK: - Required fields

    /// The model's required fields, plus those of one alternative when it asks for "one of these" and the message
    /// doesn't already cover any.
    private func requiredFields(filled: Set<String>, attached: Set<OMPPassMediaFileKind>) -> Set<String> {
        let required = Set(schema.fields.filter(\.isRequired).map(\.name))
        guard !schema.requiredAlternatives.isEmpty else { return required }

        func isCovered(_ name: String) -> Bool {
            if filled.contains(name) { return true }
            guard case .file(let kind, _, _) = schema.field(named: name)?.format else { return false }
            return attached.contains(kind)
        }
        func isFillable(_ name: String) -> Bool {
            guard let field = schema.field(named: name) else { return false }
            if case .file = field.format { return true }
            return name == schema.promptFieldName || filled.contains(name)
        }
        if schema.requiredAlternatives.contains(where: { $0.allSatisfy(isCovered) }) { return required }
        let choice = schema.requiredAlternatives.first { $0.allSatisfy(isFillable) } ?? schema.requiredAlternatives[0]
        return required.union(choice)
    }

    private func checkNothingIsMissing(_ missing: Set<String>) throws {
        let fields = schema.fields.filter { missing.contains($0.name) }
        guard let first = fields.first else { return }

        let files = fields.compactMap { field -> (kind: OMPPassMediaFileKind, label: String)? in
            guard case .file(let kind, _, _) = field.format else { return nil }
            return (kind, OMPPassMediaSchema.fileLabel(field.name))
        }
        if files.count == 1, let file = files.first {
            throw LLMError.invalidRequest(message: "\(modelName) needs \(file.kind.singular). Attach one and send again.")
        }
        if !files.isEmpty {
            let labels = files.map(\.label).formatted(.list(type: .and))
            throw LLMError.invalidRequest(message: "\(modelName) needs these files: \(labels). Attach them in that order and send again.")
        }
        if first.name == schema.promptFieldName {
            throw LLMError.invalidRequest(message: "\(modelName) needs a text prompt.")
        }
        if schema.options.contains(first) {
            throw LLMError.invalidRequest(message: "Set “\(first.title)” in this model's options, then send again.")
        }
        throw LLMError.invalidRequest(message: "\(modelName) needs “\(first.title)”, which Jin can't fill in yet.")
    }

    // MARK: - Files

    /// Spreads files of one kind over the fields that take them: required fields first, then in the form's order, so
    /// a start frame comes before an end frame and an image before its mask.
    private func fileInputs(
        _ kind: OMPPassMediaFileKind,
        attached: [OMPPassMediaSource],
        required: Set<String>,
        earlier: [Message]
    ) throws -> [Request.FileInput] {
        let fields = schema.fileFields(kind)
        guard !fields.isEmpty else {
            guard attached.isEmpty else {
                throw LLMError.invalidRequest(
                    message: "\(modelName) doesn't take \(kind.plural). Remove the attachment or choose another model."
                )
            }
            return []
        }

        var remaining = attached
        // "Now make it blue": a model that needs a file gets the latest one in the chat. An optional file is never
        // added unasked.
        if remaining.isEmpty, fields.contains(where: { required.contains($0.name) }),
           let latest = Self.latestFile(kind, in: earlier) {
            remaining = [latest]
        }

        let ordered = fields.filter { required.contains($0.name) } + fields.filter { !required.contains($0.name) }
        var inputs: [Request.FileInput] = []
        for field in ordered where !remaining.isEmpty {
            guard case .file(_, let isList, let maxItems) = field.format else { continue }
            let count = isList ? min(maxItems ?? remaining.count, remaining.count) : 1
            inputs.append(Request.FileInput(field: field.name, isList: isList, sources: Array(remaining.prefix(count))))
            remaining.removeFirst(count)
        }
        guard remaining.isEmpty else {
            let accepted = attached.count - remaining.count
            throw LLMError.invalidRequest(
                message: "\(modelName) takes at most \(accepted) \(accepted == 1 ? kind.rawFileNoun : kind.plural). Remove the extra attachments."
            )
        }
        return inputs
    }

    // MARK: - Reading messages

    private static func prompt(in message: Message) -> String? {
        message.content.compactMap { part -> String? in
            switch part {
            case .text(let text): return text.trimmedNonEmpty
            case .quote(let quote): return quote.quotedText.trimmedNonEmpty
            // A document's text is part of the message: a voice model can read an attached page aloud.
            case .file(let file) where !isModelFile(file): return file.extractedText?.trimmedNonEmpty
            case .file, .image, .video, .audio, .thinking, .redactedThinking: return nil
            }
        }
        .joined(separator: "\n\n")
        .trimmedNonEmpty
    }

    /// A document with no text Jin could extract, which no media model takes as a file.
    private static func unreadableFilename(in message: Message) -> String? {
        for case .file(let file) in message.content where !isModelFile(file) && file.extractedText?.trimmedNonEmpty == nil {
            return file.filename
        }
        return nil
    }

    private static func isModelFile(_ file: FileContent) -> Bool {
        Model3DFileSupport.isModelFile(mimeType: file.mimeType, filename: file.filename)
    }

    private static func attachments(in message: Message) -> [OMPPassMediaFileKind: [OMPPassMediaSource]] {
        var found: [OMPPassMediaFileKind: [OMPPassMediaSource]] = [:]
        for part in message.content {
            guard let (kind, source) = file(in: part) else { continue }
            found[kind, default: []].append(source)
        }
        return found
    }

    /// The newest file of a kind in the chat, whether a model made it or the user sent it.
    private static func latestFile(_ kind: OMPPassMediaFileKind, in messages: [Message]) -> OMPPassMediaSource? {
        for message in messages.reversed() where message.role == .assistant || message.role == .user {
            // A 3D result often comes in several formats, of which models read only some.
            if let usable = attachments(in: message)[kind]?.first(where: isUploadable) { return usable }
        }
        return nil
    }

    private static func isUploadable(_ source: OMPPassMediaSource) -> Bool {
        guard case .file(let url) = source,
              Model3DFileSupport.mimeType(forExtension: url.pathExtension) != nil else { return true }
        return Model3DFileSupport.attachableExtensions.contains(url.pathExtension.lowercased())
    }

    private static func file(in part: ContentPart) -> (OMPPassMediaFileKind, OMPPassMediaSource)? {
        switch part {
        case .image(let image):
            return source(url: image.url, data: image.data, mimeType: image.mimeType).map { (.image, $0) }
        case .video(let video):
            return source(url: video.url, data: video.data, mimeType: video.mimeType).map { (.video, $0) }
        case .audio(let audio):
            return source(url: audio.url, data: audio.data, mimeType: audio.mimeType).map { (.audio, $0) }
        case .file(let file) where isModelFile(file):
            return source(url: file.url, data: file.data, mimeType: file.mimeType).map { (.model3D, $0) }
        case .file, .text, .quote, .thinking, .redactedThinking:
            return nil
        }
    }

    private static func source(url: URL?, data: Data?, mimeType: String) -> OMPPassMediaSource? {
        if let url { return url.isFileURL ? .file(url) : .remote(url) }
        guard let data else { return nil }
        let fileExtension = AttachmentStorageManager.fileExtension(for: mimeType)
            ?? Model3DFileSupport.fileExtension(forMIMEType: mimeType)
        return .data(data, fileExtension: fileExtension ?? "")
    }
}

private extension OMPPassMediaFileKind {
    var rawFileNoun: String {
        switch self {
        case .image: return "image"
        case .video: return "video"
        case .audio: return "audio file"
        case .model3D: return "3D model"
        }
    }
}
