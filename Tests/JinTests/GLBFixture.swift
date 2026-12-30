import AppKit
import Foundation

/// Writes small binary glTF files.
struct GLBFixture {
    private(set) var binary = Data()
    private(set) var views: [[String: Any]] = []
    private(set) var accessors: [[String: Any]] = []

    mutating func addView(_ data: Data, stride: Int? = nil) -> Int {
        // glTF aligns every view to four bytes.
        while binary.count % 4 != 0 { binary.append(0) }
        var view: [String: Any] = ["buffer": 0, "byteOffset": binary.count, "byteLength": data.count]
        view["byteStride"] = stride
        views.append(view)
        binary.append(data)
        return views.count - 1
    }

    mutating func add<Component>(
        _ values: [Component],
        as componentType: Int,
        _ type: String,
        count: Int,
        normalized: Bool = false,
        stride: Int? = nil
    ) -> Int {
        let view = addView(values.withUnsafeBytes { Data($0) }, stride: stride)
        accessors.append(["bufferView": view, "componentType": componentType, "count": count, "type": type, "normalized": normalized])
        return accessors.count - 1
    }

    mutating func add(_ floats: [Float], _ type: String, width: Int) -> Int {
        add(floats, as: 5126, type, count: floats.count / width)
    }

    /// A file with `document` and this fixture's buffers.
    func file(_ document: [String: Any]) -> Data {
        var json = document
        json["asset"] = ["version": "2.0"]
        json["buffers"] = [["byteLength": binary.count]]
        json["bufferViews"] = json["bufferViews"] ?? views
        json["accessors"] = json["accessors"] ?? accessors

        func padded(_ data: Data, with byte: UInt8) -> Data {
            data + Data(repeating: byte, count: (4 - data.count % 4) % 4)
        }
        func words(_ values: Int...) -> Data {
            values.reduce(into: Data()) { data, value in withUnsafeBytes(of: UInt32(value).littleEndian) { data.append(contentsOf: $0) } }
        }
        let text = padded(try! JSONSerialization.data(withJSONObject: json), with: 0x20)
        let bytes = padded(binary, with: 0)
        return Data("glTF".utf8) + words(2, 28 + text.count + bytes.count)
            + words(text.count, 0x4E4F_534A) + text + words(bytes.count, 0x004E_4942) + bytes
    }

    /// One square, two units wide, facing +Z.
    static func square() -> (fixture: GLBFixture, primitive: [String: Any]) {
        var fixture = GLBFixture()
        let position = fixture.add([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0], "VEC3", width: 3)
        let indices = fixture.add([UInt8]([0, 1, 2, 0, 2, 3]), as: 5121, "SCALAR", count: 6)
        return (fixture, ["attributes": ["POSITION": position], "indices": indices])
    }

    static func png(width: Int = 2, height: Int = 2) -> Data {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: width * 4, bitsPerPixel: 32
        )!
        return bitmap.representation(using: .png, properties: [:])!
    }
}
