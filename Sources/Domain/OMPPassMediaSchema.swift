import Foundation

/// What a Stencil Cloud media model makes (`kind` in `GET /v1/media/models`).
enum OMPPassMediaKind: String, CaseIterable, Sendable {
    case image
    case video
    case audio
    case speech = "tts"
    case model3D = "3d"
    case transcription = "stt"
}

/// A type of file a media model reads.
enum OMPPassMediaFileKind: String, CaseIterable, Sendable {
    case image
    case video
    case audio
    case model3D

    /// "an image", for messages about one missing file.
    var singular: String {
        switch self {
        case .image: return "an image"
        case .video: return "a video"
        case .audio: return "an audio file"
        case .model3D: return "a 3D model"
        }
    }

    var plural: String {
        switch self {
        case .image: return "images"
        case .video: return "videos"
        case .audio: return "audio files"
        case .model3D: return "3D models"
        }
    }
}

/// A media model's input form, read from the JSON Schema Stencil Cloud serves for it.
///
/// Every fal model has its own field names, units and choices, so Jin reads them instead of keeping a table
/// per model: which field takes the message, which take files, and which are options.
struct OMPPassMediaSchema: Equatable, Sendable {
    struct Field: Equatable, Identifiable, Sendable {
        enum Format: Equatable, Sendable {
            case text(maxLength: Int?)
            case choice([JSONValue])
            case toggle
            case number(minimum: Double?, maximum: Double?, isInteger: Bool)
            case file(OMPPassMediaFileKind, isList: Bool, maxItems: Int?)
            /// Lists of objects and deeper nesting, which Jin has no control for.
            case unsupported
        }

        /// Where a field sits when it is part of a group: `voice_id` in `voice_setting`.
        struct Group: Equatable, Sendable {
            let name: String
            let title: String
            let member: String
            /// What the group holds unless told otherwise. Sending one member means sending the group.
            let defaults: [String: JSONValue]
        }

        /// Unique in the form. A group's member is `voice_setting.voice_id`.
        let name: String
        let title: String
        let help: String?
        let format: Format
        let isRequired: Bool
        let defaultValue: JSONValue?
        var group: Group?

        var id: String { name }

        var isFile: Bool {
            if case .file = format { return true }
            return false
        }

        /// Whether `value` is one the model takes here, so a choice saved for an older schema is never sent.
        func accepts(_ value: JSONValue) -> Bool {
            switch (format, value) {
            case (.choice(let choices), _):
                return choices.contains(value)
            case (.toggle, .bool):
                return true
            case (.number(let minimum, let maximum, let isInteger), .number(let number)):
                if isInteger, number.rounded() != number { return false }
                if let minimum, number < minimum { return false }
                if let maximum, number > maximum { return false }
                return number.isFinite
            case (.text(let maxLength), .string(let text)):
                return maxLength.map { text.count <= $0 } ?? true
            default:
                return false
            }
        }
    }

    /// Every input field, in the order the model's own page shows them.
    let fields: [Field]
    /// Sets of fields of which at least one must be complete, such as `image_urls` or `history` on an edit model.
    let requiredAlternatives: [[String]]
    /// The field that takes the message text.
    let promptFieldName: String?

    var promptField: Field? {
        promptFieldName.flatMap(field(named:))
    }

    /// Fields the user sets by hand: everything but the message, the files and what Jin decides itself.
    var options: [Field] {
        fields.filter { field in
            guard field.name != promptFieldName, field.name != Self.inlineResultFieldName || field.format != .toggle else {
                return false
            }
            switch field.format {
            case .text, .choice, .toggle, .number: return true
            case .file, .unsupported: return false
            }
        }
    }

    /// When true, a model answers with the file inline instead of a link, which Cloud's jobs can't return.
    /// The lip-sync models use the same name for an unrelated choice.
    static let inlineResultFieldName = "sync_mode"

    func field(named name: String) -> Field? {
        fields.first { $0.name == name }
    }

    /// What to attach, in the order files of one kind are assigned: "Attach: start image, end image (optional)".
    var attachmentSummary: String? {
        let files = fields.filter(\.isFile)
        guard !files.isEmpty else { return nil }
        let needed = Set(requiredAlternatives.joined())
        let labels = (files.filter(\.isRequired) + files.filter { !$0.isRequired }).map { field in
            let isOptional = !field.isRequired && !needed.contains(field.name)
            return Self.fileLabel(field.name) + (isOptional ? " (optional)" : "")
        }
        return "Attach: \(labels.joined(separator: ", "))"
    }

    func fileFields(_ kind: OMPPassMediaFileKind) -> [Field] {
        fields.filter { field in
            if case .file(kind, _, _) = field.format { return true }
            return false
        }
    }
}

// MARK: - Reading JSON Schema

extension OMPPassMediaSchema {
    /// - Parameter category: The model's fal category (`image-to-video`), which tells what an ambiguously named
    ///   file field such as `reference_url` holds.
    init(jsonSchema: JSONValue, category: String = "") {
        let reader = SchemaReader(root: jsonSchema)
        let form = reader.rootForm()

        let fields = form.orderedNames.flatMap { name -> [Field] in
            guard let node = form.properties[name] else { return [] }
            let field = Self.makeField(
                name: name,
                node: node,
                reader: reader,
                isRequired: form.required.contains(name),
                category: category.lowercased()
            )
            guard field.format == .unsupported, !field.isRequired else { return [field] }
            let members = Self.members(of: field, node: node, reader: reader)
            return members.isEmpty ? [field] : members
        }
        self.fields = fields
        self.requiredAlternatives = form.requiredAlternatives
        self.promptFieldName = Self.promptFieldName(in: fields)
    }

    /// Field names that carry the message, likeliest first.
    private static let promptNames = [
        "prompt", "text", "text_prompt", "input_text", "gen_text", "script", "input", "inputs", "tts_text",
        "object_to_remove", "instruction", "instructions", "edit_instruction", "query", "caption", "description",
        "lyrics", "lyrics_prompt", "tags",
    ]

    /// A required field wins over an optional one: a voice model's `text` is what it says, while its optional
    /// `prompt` only describes the delivery.
    private static func promptFieldName(in fields: [Field]) -> String? {
        let textual = fields.filter { field in
            if case .text = field.format { return true }
            return false
        }
        for isRequired in [true, false] {
            for name in promptNames {
                if let match = textual.first(where: { $0.name.lowercased() == name && $0.isRequired == isRequired }) {
                    return match.name
                }
            }
        }
        return nil
    }

    /// The options inside an optional group such as `voice_setting`, which is where some models keep their voice.
    private static func members(of group: Field, node: JSONValue, reader: SchemaReader) -> [Field] {
        let branches = reader.branches(of: node)
        guard branches.count == 1, SchemaReader.type(of: branches[0]) == "object" else { return [] }
        let form = reader.form(of: .object(branches[0]))
        let defaults = group.defaultValue?.objectValue ?? [:]
        let members = form.orderedNames.compactMap { name in
            form.properties[name].map {
                makeField(name: name, node: $0, reader: reader, isRequired: form.required.contains(name), category: "")
            }
        }
        // A group that is all or nothing, such as the three parts of a color, can't be sent half filled in.
        guard !members.contains(where: { $0.isRequired && defaults[$0.name] == nil }) else { return [] }
        return members.compactMap { member in
            switch member.format {
            case .text, .choice, .toggle, .number: break
            case .file, .unsupported: return nil
            }
            return Field(
                name: "\(group.name).\(member.name)",
                title: member.title,
                help: member.help,
                format: member.format,
                isRequired: false,
                defaultValue: member.defaultValue ?? defaults[member.name],
                group: Field.Group(name: group.name, title: group.title, member: member.name, defaults: defaults)
            )
        }
    }

    private static func makeField(
        name: String,
        node: JSONValue,
        reader: SchemaReader,
        isRequired: Bool,
        category: String
    ) -> Field {
        let branches = reader.branches(of: node)
        let object = node.objectValue ?? [:]
        let defaultValue = object["default"] ?? branches.lazy.compactMap { $0["default"] }.first
        // A title found through a reference is the name of a type, such as `VoiceSetting`.
        let title = object["title"]?.stringValue?.trimmedNonEmpty
        let help = (object["description"] ?? branches.lazy.compactMap { $0["description"] }.first)?.stringValue
        return Field(
            name: name,
            title: title.flatMap { isMadeFromName($0, name) ? nil : $0 } ?? humanized(name),
            help: help?.trimmedNonEmpty,
            format: format(name: name, object: object, branches: branches, reader: reader, category: category),
            // A default makes the field optional whatever the schema says.
            isRequired: isRequired && defaultValue == nil,
            defaultValue: defaultValue == .null ? nil : defaultValue
        )
    }

    private static func format(
        name: String,
        object: [String: JSONValue],
        branches: [[String: JSONValue]],
        reader: SchemaReader,
        category: String
    ) -> Field.Format {
        // HeyGen lists its voices beside `anyOf` instead of in it.
        let ownChoices = SchemaReader.choices(in: object)
        let choices = ownChoices.isEmpty ? branches.flatMap(SchemaReader.choices) : ownChoices
        if !choices.isEmpty {
            return .choice(choices)
        }

        for branch in branches {
            switch SchemaReader.type(of: branch) {
            case "boolean":
                return .toggle
            case "integer", "number":
                return .number(
                    minimum: (branch["minimum"] ?? branch["exclusiveMinimum"])?.doubleValue,
                    maximum: (branch["maximum"] ?? branch["exclusiveMaximum"])?.doubleValue,
                    isInteger: SchemaReader.type(of: branch) == "integer"
                )
            case "string":
                let hint = SchemaReader.fileHint(object) ?? SchemaReader.fileHint(branch)
                if let kind = fileKind(name: name, hint: hint, category: category) {
                    return .file(kind, isList: false, maxItems: nil)
                }
                return .text(maxLength: limit(branch["maxLength"]))
            case "array":
                guard let items = branch["items"] else { continue }
                let itemBranches = reader.branches(of: items)
                guard itemBranches.contains(where: { SchemaReader.type(of: $0) == "string" }),
                      itemBranches.allSatisfy({ SchemaReader.choices(in: $0).isEmpty }) else { continue }
                let hint = SchemaReader.fileHint(object) ?? itemBranches.lazy.compactMap(SchemaReader.fileHint).first
                if let kind = fileKind(name: name, hint: hint, category: category) {
                    return .file(kind, isList: true, maxItems: limit(branch["maxItems"]))
                }
            default:
                continue
            }
        }
        return .unsupported
    }

    /// The most characters or files a field takes. A limit below one makes no sense, so it counts as none.
    private static func limit(_ value: JSONValue?) -> Int? {
        value?.intValue.flatMap { $0 > 0 ? $0 : nil }
    }

    // MARK: File fields

    /// Names that end like a file link but hold something a chat attachment can't be.
    private static let nonMediaTokens: Set<String> = [
        "embedding", "embeddings", "lora", "loras", "weight", "weights", "checkpoint", "safetensors", "webhook",
        "callback", "archive", "zip", "dataset", "config", "subtitle", "subtitles", "srt", "font", "pdf", "web",
        "website", "pointmap",
    ]
    private static let fileKindTokens: [(kind: OMPPassMediaFileKind, tokens: Set<String>)] = [
        // Video comes first so `mask_video_url` is a video; images come before 3D so `model_image` is a photo.
        (.video, ["video", "videos", "clip", "clips", "footage"]),
        (.image, [
            "image", "images", "img", "photo", "photos", "picture", "frame", "frames", "mask", "masks", "face",
            "portrait", "garment", "sketch", "cover", "avatar", "logo", "texture", "background", "person", "human",
        ]),
        (.audio, ["audio", "audios", "voice", "voices", "speech", "song", "music", "sound", "vocal", "vocals", "speaker"]),
        (.model3D, ["mesh", "meshes", "glb", "3d"]),
    ]
    /// Last words that name a file even without `_url`. Others, like `speaker` or `background`, are usually text.
    private static let bareFileNouns: [String: OMPPassMediaFileKind] = [
        "image": .image, "images": .image, "img": .image, "photo": .image, "photos": .image, "mask": .image, "masks": .image,
        "video": .video, "videos": .video, "audio": .audio, "audios": .audio, "mesh": .model3D,
    ]

    /// Which files `name` takes, or `nil` when it's an ordinary text field.
    private static func fileKind(
        name: String,
        hint: String?,
        category: String
    ) -> OMPPassMediaFileKind? {
        let tokens = name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        guard nonMediaTokens.isDisjoint(with: tokens) else { return nil }

        switch hint {
        case "image": return .image
        case "video": return .video
        case "audio": return .audio
        case "3d", "model": return .model3D
        default: break
        }

        guard let last = tokens.last else { return nil }
        guard linkSuffixes.contains(last) else { return bareFileNouns[last] }
        if let kind = fileKindTokens.first(where: { !$0.tokens.isDisjoint(with: tokens) })?.kind { return kind }
        // Only a 3D tool's `model_url` is a 3D model. Elsewhere it's the weights to run.
        if tokens.contains("model") || tokens.contains("object") { return category.contains("3d") ? .model3D : nil }
        return inputKind(ofCategory: category)
    }

    private static let linkSuffixes: Set<String> = ["url", "urls", "uri", "uris"]

    /// `start_image_url` as "start image", for messages about the files a model needs.
    static func fileLabel(_ name: String) -> String {
        let words = name.lowercased().split(separator: "_").map(String.init)
        let withoutLink = words.filter { !linkSuffixes.contains($0) }
        let isList = words.last == "urls" || words.last == "uris"
        let label = (withoutLink.isEmpty ? words : withoutLink).joined(separator: " ")
        return isList && !label.hasSuffix("s") ? label + "s" : label
    }

    private static func inputKind(ofCategory category: String) -> OMPPassMediaFileKind? {
        switch category.components(separatedBy: "-to-").first {
        case "image": return .image
        case "video": return .video
        case "audio", "speech": return .audio
        case "3d": return .model3D
        default: return nil
        }
    }

    // MARK: Names

    private static let initialisms: Set<String> = [
        "url", "id", "fps", "cfg", "pbr", "hdr", "hd", "sd", "bpm", "srt", "3d", "2d", "ue5", "4k",
        "mp3", "mp4", "wav", "flac", "ogg", "aac", "pcm", "jpeg", "png", "webp", "gif", "glb", "fbx", "obj", "stl", "usdz",
    ]
    private static let spelledOut = ["num": "Number of", "vol": "Volume", "len": "Length", "lora": "LoRA"]
    private static let smallWords: Set<String> = ["a", "an", "and", "for", "in", "of", "or", "the", "to"]
    private static let units: Set<String> = ["ms", "seconds", "meters"]

    /// `num_inference_steps` as "Number of Inference Steps", and `music_length_ms` as "Music Length (ms)".
    static func humanized(_ name: String) -> String {
        let words = name.split(whereSeparator: { $0 == "_" || $0 == "-" || $0 == " " }).map(String.init)
        return words.enumerated().map { index, word in
            let plain = word.lowercased()
            if initialisms.contains(plain) { return plain.uppercased() }
            if let full = spelledOut[plain] { return full }
            if index > 0, smallWords.contains(plain) { return plain }
            if index > 0, index == words.count - 1, units.contains(plain) { return "(\(plain))" }
            return word.prefix(1).uppercased() + word.dropFirst()
        }
        .joined(separator: " ")
    }

    /// Most titles are the field's name with capitals: "Enable Pbr" for `enable_pbr`. Those say nothing of their own.
    private static func isMadeFromName(_ title: String, _ name: String) -> Bool {
        let letters = { (text: String) in text.lowercased().filter { $0.isLetter || $0.isNumber } }
        return letters(title) == letters(name)
    }

    /// A choice as its menu shows it. `landscape_16_9` is "Landscape 16:9".
    static func choiceLabel(_ value: String) -> String {
        guard !value.isEmpty else { return "None" }
        let words = value.split(separator: "_").map(String.init)
        // Names, codes and versions that are already written the way they are meant to be.
        guard value.allSatisfy({ $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == "_") }),
              let first = words.first, words.count > 1 || first.count > 2 else {
            return words.joined(separator: " ")
        }
        let isRatio = words.count > 2 && words.suffix(2).allSatisfy { $0.count <= 2 && $0.allSatisfy(\.isNumber) }
        guard isRatio else { return humanized(value) }
        return "\(humanized(words.dropLast(2).joined(separator: "_"))) \(words.suffix(2).joined(separator: ":"))"
    }
}

/// Walks a JSON Schema: local `$ref`s, unions, and requirements split over `allOf` / `anyOf` branches.
private struct SchemaReader {
    struct Form {
        var properties: [String: JSONValue] = [:]
        var required: Set<String> = []
        var requiredAlternatives: [[String]] = []
        var orderedNames: [String] = []
    }

    let root: JSONValue
    private static let maximumDepth = 8

    func rootForm() -> Form { form(of: root) }

    func form(of node: JSONValue) -> Form {
        var form = Form()
        let object = resolved(node).objectValue ?? [:]

        func merge(_ node: [String: JSONValue]) {
            for (name, property) in node["properties"]?.objectValue ?? [:] where form.properties[name] == nil {
                form.properties[name] = property
            }
        }
        func required(in node: [String: JSONValue]) -> [String] {
            (node["required"]?.arrayValue ?? []).compactMap(\.stringValue)
        }

        merge(object)
        form.required.formUnion(required(in: object))
        for branch in (object["allOf"]?.arrayValue ?? []).compactMap({ resolved($0).objectValue }) {
            merge(branch)
            form.required.formUnion(required(in: branch))
        }
        for key in ["anyOf", "oneOf"] {
            for branch in (object[key]?.arrayValue ?? []).compactMap({ resolved($0).objectValue }) {
                merge(branch)
                let names = required(in: branch)
                if !names.isEmpty, !form.requiredAlternatives.contains(names) {
                    form.requiredAlternatives.append(names)
                }
            }
        }

        form.orderedNames = orderedNames(form, declared: object["x-fal-order-properties"])
        return form
    }

    /// The order fal lists the fields in. Without one: required fields, then the everyday options, then the rest.
    private func orderedNames(_ form: Form, declared: JSONValue?) -> [String] {
        let declared = (declared?.arrayValue ?? []).compactMap(\.stringValue).filter { form.properties[$0] != nil }
        let rank = Dictionary(uniqueKeysWithValues: Self.commonOptionNames.enumerated().map { ($1, $0) })
        let rest = form.properties.keys.filter { !declared.contains($0) }.sorted { lhs, rhs in
            let left = (form.required.contains(lhs) ? 0 : 1, rank[lhs] ?? .max, lhs)
            let right = (form.required.contains(rhs) ? 0 : 1, rank[rhs] ?? .max, rhs)
            return left < right
        }
        var seen = Set<String>()
        return (declared + rest).filter { seen.insert($0).inserted }
    }

    private static let commonOptionNames = [
        "prompt", "text", "image_url", "image_urls", "start_image_url", "first_frame_url", "end_image_url",
        "last_frame_url", "video_url", "audio_url", "mask_url", "voice", "aspect_ratio", "image_size", "resolution",
        "duration", "generate_audio", "num_images", "negative_prompt", "output_format", "seed",
    ]

    /// The non-null alternatives of a field, each as a plain object.
    func branches(of node: JSONValue, depth: Int = 0) -> [[String: JSONValue]] {
        guard depth < Self.maximumDepth, let object = resolved(node).objectValue else { return [] }
        let children = ["anyOf", "oneOf", "allOf"].flatMap { object[$0]?.arrayValue ?? [] }
        guard !children.isEmpty else {
            return Self.type(of: object) == "null" ? [] : [object]
        }
        let nested = children.flatMap { branches(of: $0, depth: depth + 1) }
        // `{"type": "string", "anyOf": [...]}`: the outer keywords are an alternative of their own.
        let isOwnBranch = object["type"] != nil || object["enum"] != nil || object["properties"] != nil
        return isOwnBranch && nested.isEmpty ? [object] : nested
    }

    /// `node` with its local `$ref` replaced by what it points to; keywords beside the `$ref` win.
    private func resolved(_ node: JSONValue, depth: Int = 0) -> JSONValue {
        guard depth < Self.maximumDepth,
              let object = node.objectValue,
              let reference = object["$ref"]?.stringValue,
              reference.hasPrefix("#/") else { return node }
        var target: JSONValue? = root
        for step in reference.dropFirst(2).split(separator: "/") {
            let key = step.replacingOccurrences(of: "~1", with: "/").replacingOccurrences(of: "~0", with: "~")
            target = target?.objectValue?[key]
        }
        guard let target, var merged = resolved(target, depth: depth + 1).objectValue else { return node }
        for (key, value) in object where key != "$ref" {
            merged[key] = value
        }
        return .object(merged)
    }

    static func type(of node: [String: JSONValue]) -> String? {
        if let name = node["type"]?.stringValue { return name }
        // `"type": ["string", "null"]`
        if let names = node["type"]?.arrayValue?.compactMap(\.stringValue) { return names.first { $0 != "null" } }
        if node["properties"] != nil { return "object" }
        if node["items"] != nil { return "array" }
        return nil
    }

    static func choices(in node: [String: JSONValue]) -> [JSONValue] {
        guard type(of: node) != "object", type(of: node) != "array" else { return [] }
        if let choices = node["enum"]?.arrayValue { return choices.filter { $0 != .null } }
        if let constant = node["const"], constant != .null { return [constant] }
        return []
    }

    /// fal's own note of which picker a field gets on its site.
    static func fileHint(_ node: [String: JSONValue]) -> String? {
        node["_fal_ui_field"]?.stringValue ?? node["ui"]?.objectValue?["field"]?.stringValue
    }
}
