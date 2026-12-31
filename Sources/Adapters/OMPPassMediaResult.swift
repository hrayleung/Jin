import Foundation

/// Turns a finished media job into what the chat shows.
enum OMPPassMediaResult {
    /// One file of the result.
    struct Item: Equatable {
        enum Presentation: Equatable { case media, file }

        let output: OMPPassMediaJob.Output
        /// `.file` for another format of something already shown, which would otherwise play twice.
        let presentation: Presentation
        /// What this part is, when the result has several of a kind, such as the stems of a song.
        let caption: String?
    }

    /// The files worth showing, best first.
    static func items(of job: OMPPassMediaJob) -> [Item] {
        var seen = Set<String>()
        // Models often repeat their first result: `audio` is also `audios[0]`, and a GLB is also among `model_urls`.
        let entries = job.outputs.map(Entry.init).filter { seen.insert($0.location).inserted }
        let makesModel = entries.contains { $0.kind == .model3D }
        let main = entries.filter { !$0.isCompanion(ofModel: makesModel) }
        // GLB carries its textures inside, so it is the one to preview.
        let shown = (main.isEmpty ? entries : main).stablySorted { $0.fileExtension == "glb" ? 0 : ($0.kind == .model3D ? 1 : 2) }

        var formatsShown = Set<String>()
        let presentations = shown.map { entry -> Item.Presentation in
            entry.kind == .audio && !formatsShown.insert(entry.recording).inserted ? .file : .media
        }
        let counts = Dictionary(grouping: zip(shown, presentations).filter { $1 == .media }, by: \.0.kind).mapValues(\.count)
        return zip(shown, presentations).map { entry, presentation in
            let isOneOfSeveral = presentation == .media && entry.kind != .model3D && counts[entry.kind, default: 0] > 1
            return Item(output: entry.output, presentation: presentation, caption: isOneOfSeveral ? entry.name(in: job.result) : nil)
        }
    }

    /// What to show when no file came back: a transcript, or whatever else the model answered.
    static func text(of job: OMPPassMediaJob) -> String? {
        guard let result = job.result, result != .null, result != .object([:]) else { return nil }
        for name in ["text", "transcript", "output", "generated_text"] {
            if let text = result.objectValue?[name]?.stringValue?.trimmedNonEmpty { return text }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let json = try? encoder.encode(result) else { return nil }
        return "```json\n\(String(decoding: json, as: UTF8.self).prefix(20_000))\n```"
    }

    static func part(for item: Item, at url: URL, mimeType: String) -> ContentPart {
        if item.presentation == .media {
            if shownImageTypes.contains(mimeType) { return .image(ImageContent(mimeType: mimeType, url: url)) }
            if mimeType.hasPrefix("video/") { return .video(VideoContent(mimeType: mimeType, url: url)) }
            if mimeType.hasPrefix("audio/") { return .audio(AudioContent(mimeType: mimeType, url: url, title: item.caption)) }
        }
        return .file(FileContent(mimeType: mimeType, filename: Entry(item.output).filename(at: url), url: url))
    }

    /// Depth maps can come as EXR, which the chat can't draw.
    private static let shownImageTypes: Set<String> = [
        "image/png", "image/jpeg", "image/webp", "image/gif", "image/svg+xml", "image/heic", "image/avif", "image/tiff", "image/bmp",
    ]
}

/// An output with its place in the result taken apart. `songs[1].flac_audio` is `flac_audio` inside `songs[1]`.
private struct Entry {
    enum Kind { case image, video, audio, model3D, other }

    let output: OMPPassMediaJob.Output
    let fileExtension: String
    let kind: Kind
    private let path: [String]

    init(_ output: OMPPassMediaJob.Output) {
        self.output = output
        path = (output.field ?? "").split(separator: ".").map(String.init)
        fileExtension = OMPPassMediaFileType.outputExtension(fileName: output.fileName, mimeType: output.mimeType, url: output.url)
        let mimeType = OMPPassMediaFileType.outputMIMEType(reported: output.mimeType, fileExtension: fileExtension)
        if Model3DFileSupport.mimeType(forExtension: fileExtension) != nil {
            kind = .model3D
        } else {
            kind = [("image/", Kind.image), ("video/", .video), ("audio/", .audio)].first { mimeType.hasPrefix($0.0) }?.1 ?? .other
        }
    }

    /// The link without its signature, which may differ between two links to one file.
    var location: String {
        output.url.absoluteString.components(separatedBy: "?")[0]
    }

    private static let audioFormats: Set<String> = ["mp3", "wav", "flac", "ogg", "opus", "aac", "m4a", "pcm"]

    /// The same for one recording in several formats: `audio`, `wav_audio` and `flac_audio` side by side.
    var recording: String {
        let leaf = Self.words(path.last ?? "").filter { !Self.audioFormats.contains($0) }.joined(separator: "_")
        return (path.dropLast() + [leaf]).joined(separator: ".")
    }

    /// Previews of the result, and the loose textures a 3D model already carries.
    func isCompanion(ofModel makesModel: Bool) -> Bool {
        let words = Set(path.flatMap(Self.words))
        if words.contains("thumbnail") { return true }
        return makesModel && !words.isDisjoint(with: ["texture", "textures", "rendered", "preprocessed"])
    }

    private static let genericNames: Set<String> = [
        "audio", "audio_file", "audio_url", "song", "image", "image_url", "video", "video_url", "file", "output", "result", "stem", "layer",
    ]

    /// `Vocals` for `vocals`, or the name the model gave the object the file sits in.
    func name(in result: JSONValue?) -> String? {
        if path.count > 1, let owner = value(at: path.dropLast(), in: result)?.objectValue {
            for key in ["name", "title", "label", "type"] {
                if let name = owner[key]?.stringValue?.trimmedNonEmpty, name.count <= 60 { return OMPPassMediaSchema.humanized(name) }
            }
        }
        // `images` and `image` are one kind of thing, and naming it says nothing.
        let name = path.first.map(Self.withoutIndex) ?? ""
        let singular = name.hasSuffix("s") ? String(name.dropLast()) : name
        return name.isEmpty || Self.genericNames.contains(singular) ? nil : OMPPassMediaSchema.humanized(name)
    }

    func filename(at url: URL) -> String {
        if let name = output.fileName.map({ ($0 as NSString).lastPathComponent }), !(name as NSString).pathExtension.isEmpty { return name }
        let name = path.last.map(Self.withoutIndex) ?? "file"
        // `model_urls.glb` would be `glb.glb`.
        return "\(name == url.pathExtension ? "model" : name).\(url.pathExtension)"
    }

    private func value(at path: ArraySlice<String>, in root: JSONValue?) -> JSONValue? {
        path.reduce(root) { node, step in
            let value = node?.objectValue?[Self.withoutIndex(step)]
            guard let index = step.split(separator: "[").dropFirst().first.flatMap({ Int($0.dropLast()) }) else { return value }
            return value?.arrayValue.flatMap { $0.indices.contains(index) ? $0[index] : nil }
        }
    }

    private static func withoutIndex(_ step: String) -> String { String(step.prefix { $0 != "[" }) }

    private static func words(_ step: String) -> [String] {
        withoutIndex(step).lowercased().split(separator: "_").map(String.init)
    }
}

private extension Array {
    func stablySorted(by rank: (Element) -> Int) -> [Element] {
        enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
}
