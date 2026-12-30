import Foundation

/// The 3D file formats models generate and read.
enum Model3DFileSupport {
    private static let mimeTypeByExtension: [String: String] = [
        "glb": "model/gltf-binary",
        "gltf": "model/gltf+json",
        "obj": "model/obj",
        "stl": "model/stl",
        "ply": "model/ply",
        "usdz": "model/vnd.usdz+zip",
        "fbx": "model/fbx",
    ]

    /// The formats models read. Jin attaches only these.
    static let attachableExtensions = ["glb", "obj", "stl", "ply"]

    static func mimeType(forExtension fileExtension: String) -> String? {
        mimeTypeByExtension[fileExtension.lowercased()]
    }

    static func fileExtension(forMIMEType mimeType: String) -> String? {
        let normalized = mimeType.lowercased()
        return mimeTypeByExtension.first { $0.value == normalized }?.key
    }

    static func isModelFile(mimeType: String, filename: String) -> Bool {
        mimeType.lowercased().hasPrefix("model/")
            || mimeTypeByExtension[(filename as NSString).pathExtension.lowercased()] != nil
    }
}
