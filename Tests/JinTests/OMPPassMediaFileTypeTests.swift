import XCTest
@testable import Jin

final class OMPPassMediaFileTypeTests: XCTestCase {
    private func upload(_ start: String, _ fileExtension: String = "") -> String? {
        OMPPassMediaFileType.uploadMIMEType(header: Data(start.utf8), fileExtension: fileExtension)
    }

    func testUploadsAreRecognizedByTheirBytes() {
        XCTAssertEqual(upload("RIFF....WAVEfmt "), "audio/wav")
        XCTAssertEqual(upload("RIFF....WEBPVP8 "), "image/webp")
        XCTAssertEqual(upload("GIF89a"), "image/gif")
        XCTAssertEqual(upload("ID3.."), "audio/mpeg")
        XCTAssertEqual(upload("glTF"), "model/gltf-binary")
        XCTAssertEqual(upload("....ftypqt  "), "video/quicktime")
        XCTAssertEqual(upload("....ftypisom", "mov"), "video/mp4")
        XCTAssertEqual(upload("....ftypM4A "), "audio/mp4")
        XCTAssertEqual(upload("....ftypisom", "m4a"), "audio/mp4")
    }

    func testUploadsFallBackToTheNameAndRefuseTheRest() {
        XCTAssertEqual(upload("solid cube", "stl"), "model/stl")
        XCTAssertEqual(upload("v 0 0 0", "OBJ"), "model/obj")
        XCTAssertNil(upload("....ftypheic", "heic"))
        XCTAssertNil(upload("Kaydara FBX", "fbx"))
        XCTAssertNil(upload("%PDF-1.7", "pdf"))
        XCTAssertNil(upload(""))
    }

    func testOutputsAreNamedFromTheirNameThenTypeThenLink() {
        func name(_ fileName: String?, _ mimeType: String?, _ link: String) -> String {
            OMPPassMediaFileType.outputExtension(fileName: fileName, mimeType: mimeType, url: URL(string: link)!)
        }
        XCTAssertEqual(name("song.mp3", "audio/wav", "https://f.test/x"), "mp3")
        XCTAssertEqual(name(nil, "model/gltf-binary", "https://f.test/x"), "glb")
        XCTAssertEqual(name(nil, "application/octet-stream", "https://f.test/a/robot.usdz?sig=1"), "usdz")
        XCTAssertEqual(name("../../evil.sh", nil, "https://f.test/x"), "bin")
        XCTAssertEqual(OMPPassMediaFileType.outputMIMEType(reported: "audio/mpeg; charset=utf-8", fileExtension: "mp3"), "audio/mpeg")
        XCTAssertEqual(OMPPassMediaFileType.outputMIMEType(reported: "application/octet-stream", fileExtension: "fbx"), "model/fbx")
        XCTAssertEqual(OMPPassMediaFileType.outputMIMEType(reported: nil, fileExtension: "bin"), "application/octet-stream")
    }
}
