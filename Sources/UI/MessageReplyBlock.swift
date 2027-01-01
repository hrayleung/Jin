import Foundation

/// What a reply shows for its content. A song or 3D model takes in the files that are the same thing in another format,
/// which would otherwise be a list of their own below it.
enum MessageReplyBlock {
    case plain(RenderedMessageBlock)
    case audio(AudioContent, otherFormats: [RenderedFileContent])
    case model3D([RenderedFileContent])

    static func grouping(_ blocks: [RenderedMessageBlock]) -> [MessageReplyBlock] {
        var grouped: [MessageReplyBlock] = []
        var modelIndex: Int?
        for block in blocks {
            guard case .content(_, let part) = block else {
                grouped.append(.plain(block))
                continue
            }
            switch part {
            case .audio(let audio) where audio.url != nil:
                grouped.append(.audio(audio, otherFormats: []))

            case .file(let file) where file.mimeType.lowercased().hasPrefix("audio/"):
                // Each follows the recording it repeats.
                if case .audio(let audio, let formats)? = grouped.last {
                    grouped[grouped.count - 1] = .audio(audio, otherFormats: formats + [file])
                } else {
                    grouped.append(.plain(block))
                }

            case .file(let file) where Model3DFileSupport.isModelFile(mimeType: file.mimeType, filename: file.filename):
                if let modelIndex, case .model3D(let files) = grouped[modelIndex] {
                    grouped[modelIndex] = .model3D(files + [file])
                } else {
                    modelIndex = grouped.count
                    grouped.append(.model3D([file]))
                }

            default:
                grouped.append(.plain(block))
            }
        }
        if let modelIndex, case .model3D(let files) = grouped[modelIndex] {
            grouped[modelIndex] = .model3D(shownFirst(files))
        }
        return grouped
    }

    /// The first file that Jin can show leads.
    private static func shownFirst(_ files: [RenderedFileContent]) -> [RenderedFileContent] {
        guard let shown = files.firstIndex(where: { Model3DSceneLoader.canPreview($0.url) }) else { return files }
        var files = files
        files.insert(files.remove(at: shown), at: 0)
        return files
    }
}
