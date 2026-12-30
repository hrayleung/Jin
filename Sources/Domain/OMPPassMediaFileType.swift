import Foundation

/// File types that go into and come out of Stencil Cloud's media jobs.
enum OMPPassMediaFileType {
    /// Enough of a file's start to recognize every type below.
    static let sniffLength = 64

    /// The MIME type Cloud expects for an input file, or `nil` for a type it doesn't take. The leading bytes decide
    /// where they can, since a file's name or a stored type is often wrong (`audio/m4a` is `audio/mp4` to Cloud).
    static func uploadMIMEType(header: Data, fileExtension: String) -> String? {
        let bytes = [UInt8](header.prefix(sniffLength))
        func ascii(_ range: Range<Int>) -> String {
            guard bytes.count >= range.upperBound else { return "" }
            return String(decoding: bytes[range], as: UTF8.self)
        }

        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "image/png" }
        if bytes.starts(with: [0xFF, 0xD8, 0xFF]) { return "image/jpeg" }
        let named = uploadMIMETypeByExtension[fileExtension.lowercased()]
        switch ascii(0..<4) {
        case "GIF8": return "image/gif"
        case "glTF": return "model/gltf-binary"
        case "fLaC": return "audio/flac"
        case "OggS": return "audio/ogg"
        case "RIFF":
            switch ascii(8..<12) {
            case "WEBP": return "image/webp"
            case "WAVE": return "audio/wav"
            default: return nil
            }
        default: break
        }
        if ascii(0..<3) == "ID3" { return "audio/mpeg" }
        if ascii(4..<8) == "ftyp" {
            let brand = ascii(8..<12)
            if brand == "qt  " { return "video/quicktime" }
            // HEIC and AVIF share the container but aren't accepted.
            if ["heic", "heix", "mif1", "avif"].contains(brand) { return nil }
            return brand.hasPrefix("M4A") || named == "audio/mp4" ? "audio/mp4" : "video/mp4"
        }
        // WebM and Matroska share a signature and differ in the DocType that follows.
        if bytes.starts(with: [0x1A, 0x45, 0xDF, 0xA3]) {
            return String(decoding: bytes, as: UTF8.self).contains("webm") ? "video/webm" : nil
        }
        return named
    }

    private static let uploadMIMETypeByExtension = [
        "mp4": "video/mp4", "m4v": "video/mp4", "mov": "video/quicktime", "webm": "video/webm",
        "mp3": "audio/mpeg", "wav": "audio/wav", "ogg": "audio/ogg", "oga": "audio/ogg", "flac": "audio/flac",
        "m4a": "audio/mp4", "aac": "audio/aac",
        "glb": "model/gltf-binary", "obj": "model/obj", "stl": "model/stl", "ply": "model/ply",
    ]

    /// The extension to save a job's output under: from its name, else its type, else its link.
    static func outputExtension(fileName: String?, mimeType: String?, url: URL) -> String {
        let named = ((fileName ?? "") as NSString).pathExtension.lowercased()
        if outputMIMETypeByExtension[named] != nil { return named }
        if let mimeType = mimeType?.lowercased(),
           let matched = AttachmentStorageManager.fileExtension(for: mimeType)
               ?? Model3DFileSupport.fileExtension(forMIMEType: mimeType)
               ?? outputMIMETypeByExtension.first(where: { $0.value == mimeType })?.key {
            return matched
        }
        let linked = url.pathExtension.lowercased()
        return outputMIMETypeByExtension[linked] != nil ? linked : "bin"
    }

    /// The MIME type to show an output as. A generic `application/octet-stream`, which file hosts often send for
    /// GLB, says nothing, so the extension decides.
    static func outputMIMEType(reported: String?, fileExtension: String) -> String {
        let reported = reported?.components(separatedBy: ";").first?.trimmedLowercased.trimmedNonEmpty
        if let reported, reported != "application/octet-stream", reported != "binary/octet-stream" {
            return reported == "audio/mp3" ? "audio/mpeg" : reported
        }
        return outputMIMETypeByExtension[fileExtension] ?? "application/octet-stream"
    }

    private static let outputMIMETypeByExtension: [String: String] = {
        var types = [
            "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "gif": "image/gif",
            "svg": "image/svg+xml",
            "mp4": "video/mp4", "mov": "video/quicktime", "webm": "video/webm", "mkv": "video/x-matroska",
            "mp3": "audio/mpeg", "wav": "audio/wav", "ogg": "audio/ogg", "opus": "audio/ogg", "flac": "audio/flac",
            "m4a": "audio/mp4", "aac": "audio/aac",
            "zip": "application/zip", "json": "application/json", "srt": "application/x-subrip", "vtt": "text/vtt",
            "txt": "text/plain", "mtl": "model/mtl",
        ]
        for fileExtension in ["glb", "gltf", "obj", "stl", "ply", "usdz", "fbx"] {
            types[fileExtension] = Model3DFileSupport.mimeType(forExtension: fileExtension)
        }
        return types
    }()
}
