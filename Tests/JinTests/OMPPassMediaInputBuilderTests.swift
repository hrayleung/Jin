import XCTest
@testable import Jin

final class OMPPassMediaInputBuilderTests: XCTestCase {
    private let photo = URL(fileURLWithPath: "/tmp/photo.png")
    private let second = URL(fileURLWithPath: "/tmp/second.png")
    private let clip = URL(fileURLWithPath: "/tmp/clip.mp4")
    private let song = URL(fileURLWithPath: "/tmp/song.mp3")
    private let mesh = URL(fileURLWithPath: "/tmp/robot.glb")

    private func builder(_ id: String, _ options: [String: JSONValue] = [:]) throws -> OMPPassMediaInputBuilder {
        OMPPassMediaInputBuilder(modelName: "Model", schema: try OMPPassMediaFixtures.schema(id), options: options)
    }

    private func user(_ parts: ContentPart...) -> Message { Message(role: .user, content: parts) }
    private func assistant(_ parts: ContentPart...) -> Message { Message(role: .assistant, content: parts) }
    private func image(_ url: URL) -> ContentPart { .image(ImageContent(mimeType: "image/png", url: url)) }
    private func model(_ url: URL, _ mimeType: String = "model/gltf-binary") -> ContentPart {
        .file(FileContent(mimeType: mimeType, filename: url.lastPathComponent, url: url))
    }

    private func assertRefused(
        _ messages: [Message], by builder: OMPPassMediaInputBuilder, saying text: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try builder.request(from: messages), file: file, line: line) { error in
            XCTAssertTrue(error.localizedDescription.contains(text), error.localizedDescription, file: file, line: line)
        }
    }

    func testAPlainMessageSendsOnlyThePrompt() throws {
        let request = try builder("fal/veo3.1").request(from: [user(.text("  waves at dusk  "))])
        XCTAssertEqual(request, .init(values: ["prompt": .string("waves at dusk")], files: []))
    }

    func testOnlyChosenAndValidOptionsAreSent() throws {
        let request = try builder("fal/veo3.1", [
            "duration": .string("4s"),
            "generate_audio": .bool(false),
            "resolution": .string("8k"),
            "retired_option": .number(1),
            "prompt": .string("not an option"),
        ]).request(from: [user(.text("waves"))])
        XCTAssertEqual(request.values, ["prompt": .string("waves"), "duration": .string("4s"), "generate_audio": .bool(false)])
    }

    func testImagesFillStartThenEndFrame() throws {
        let kling = try builder("fal/kling-video/v3/pro/image-to-video")
        XCTAssertEqual(
            try kling.request(from: [user(image(photo), .text("pan"))]).files,
            [.init(field: "start_image_url", isList: false, sources: [.file(photo)])]
        )
        XCTAssertEqual(
            try kling.request(from: [user(image(photo), image(second), .text("morph"))]).files,
            [
                .init(field: "start_image_url", isList: false, sources: [.file(photo)]),
                .init(field: "end_image_url", isList: false, sources: [.file(second)]),
            ]
        )
        assertRefused([user(image(photo), image(second), image(photo))], by: kling, saying: "takes at most 2 images")
    }

    func testAListFieldTakesEveryImage() throws {
        let request = try builder("fal/nano-banana-pro/edit").request(from: [user(image(photo), image(second), .text("merge"))])
        XCTAssertEqual(request.files, [.init(field: "image_urls", isList: true, sources: [.file(photo), .file(second)])])
        XCTAssertEqual(request.values, ["prompt": .string("merge")])
    }

    func testAFollowUpEditsTheNewestImage() throws {
        let edit = try builder("fal/nano-banana-pro/edit")
        let drawn = [user(.text("a kettle")), assistant(image(photo)), user(.text("make it blue"))]
        XCTAssertEqual(
            try edit.request(from: drawn).files, [.init(field: "image_urls", isList: true, sources: [.file(photo)])]
        )
        let replaced = [assistant(image(photo)), user(image(second)), assistant(.text("Nice")), user(.text("make it blue"))]
        XCTAssertEqual(
            try edit.request(from: replaced).files, [.init(field: "image_urls", isList: true, sources: [.file(second)])]
        )
        // A model that only may take an image isn't handed one nobody asked for.
        let meshy = try builder("fal/meshy/v6/text-to-3d")
        XCTAssertEqual(try meshy.request(from: [assistant(image(photo)), user(.text("a chair"))]).files, [])
    }

    func testRiggingReusesTheGLBFromTheChat() throws {
        let fbx = URL(fileURLWithPath: "/tmp/robot.fbx")
        let request = try builder("fal/meshy/rigging").request(from: [
            assistant(model(fbx, "model/fbx"), model(mesh)), user(.text("rig it")),
        ])
        XCTAssertEqual(request.files, [.init(field: "model_url", isList: false, sources: [.file(mesh)])])
        XCTAssertEqual(request.values, [:], "Rigging takes no text")
    }

    func testMissingFilesAreNamedBeforeAnythingIsSent() throws {
        assertRefused([user(.text("make 3D"))], by: try builder("fal/hunyuan3d-v3/image-to-3d"), saying: "needs an image")
        assertRefused([user(.text("fill"), image(photo))], by: try builder("fal/flux-pro/v1/fill"), saying: "needs an image")
        assertRefused([user(.text("fill"))], by: try builder("fal/flux-pro/v1/fill"), saying: "image and mask")
        assertRefused([user(.text("sync"))], by: try builder("fal/sync-lipsync/v2"), saying: "video and audio")
        assertRefused([user(.text("edit"))], by: try builder("fal/nano-banana-pro/edit"), saying: "needs an image")
        assertRefused([user(.text(" "))], by: try builder("fal/veo3.1"), saying: "needs a text prompt")
        assertRefused(
            [user(.text("go"), image(photo), .video(VideoContent(mimeType: "video/mp4", url: clip)))],
            by: try builder("fal/kling-video/v3/pro/motion-control"), saying: "Set “Character Orientation”"
        )
    }

    func testAttachmentsAModelCannotUseAreRefused() throws {
        assertRefused([user(image(photo), .text("a kettle"))], by: try builder("fal/flux/schnell"), saying: "doesn't take images")
        assertRefused(
            [user(.audio(AudioContent(mimeType: "audio/mpeg", url: song)), .text("waves"))],
            by: try builder("fal/veo3.1"), saying: "doesn't take audio files"
        )
        let scan = FileContent(mimeType: "application/pdf", filename: "scan.pdf")
        assertRefused([user(.file(scan), .text("read"))], by: try builder("fal/elevenlabs/music"), saying: "can't read scan.pdf")
    }

    func testAPromptIsOptionalForFileTools() throws {
        let upscale = try builder("fal/clarity-upscaler").request(from: [user(image(photo))])
        XCTAssertEqual(upscale.values, [:])
        XCTAssertEqual(upscale.files.map(\.field), ["image_url"])

        let lipsync = try builder("fal/sync-lipsync/v2").request(from: [
            user(.audio(AudioContent(mimeType: "audio/mpeg", url: song)), .video(VideoContent(mimeType: "video/mp4", url: clip))),
        ])
        XCTAssertEqual(lipsync.files.map(\.field), ["video_url", "audio_url"])
    }

    func testQuotesAndDocumentsArePartOfTheMessage() throws {
        let page = FileContent(mimeType: "text/plain", filename: "page.txt", extractedText: "Chapter one.")
        let request = try builder("fal/qwen-3-tts/text-to-speech/1.7b").request(from: [
            user(.quote(QuoteContent(quotedText: "Quoted.")), .file(page), .text("The end.")),
        ])
        XCTAssertEqual(request.values, ["text": .string("Quoted.\n\nChapter one.\n\nThe end.")])
    }

    func testTooLongAPromptIsRefused() throws {
        assertRefused(
            [user(.text(String(repeating: "a", count: 4_101)))], by: try builder("fal/elevenlabs/music"), saying: "takes up to 4100"
        )
    }

    func testInlineResultsAreTurnedOff() throws {
        let inlineByDefault = OMPPassMediaSchema(jsonSchema: .object([
            "type": .string("object"),
            "properties": .object([
                "prompt": .object(["type": .string("string")]),
                "sync_mode": .object(["type": .string("boolean"), "default": .bool(true)]),
            ]),
        ]))
        let request = try OMPPassMediaInputBuilder(modelName: "Model", schema: inlineByDefault, options: ["sync_mode": .bool(true)])
            .request(from: [user(.text("hi"))])
        XCTAssertEqual(request.values["sync_mode"], .bool(false))
    }

    func testNoNumberInAFormCanStopTheApp() throws {
        let photo = ContentPart.image(ImageContent(mimeType: "image/png", url: URL(fileURLWithPath: "/tmp/photo.png")))
        let message = Message(role: .user, content: [.text("A test"), photo, photo])
        for id in ["fal/flux/schnell", "fal/nano-banana-pro/edit", "fal/elevenlabs/music"] {
            let form = try JSONSerialization.jsonObject(with: JSONEncoder().encode(OMPPassMediaFixtures.jsonSchema(id)))
            let variants = ExtremeNumbers.variants(of: try XCTUnwrap(form as? [String: Any]))
            XCTAssertGreaterThan(variants.count, 10, id)
            for variant in variants {
                let json = try JSONDecoder().decode(JSONValue.self, from: JSONSerialization.data(withJSONObject: variant))
                let schema = OMPPassMediaSchema(jsonSchema: json, category: "image-to-image")
                var draft = OMPPassMediaOptionsDraft(schema: schema, saved: [:])
                for field in draft.fields {
                    draft.type("7", for: field)
                    _ = draft.problem(with: field)
                }
                _ = try? OMPPassMediaInputBuilder(modelName: "The Model", schema: schema, options: draft.result).request(from: [message])
            }
        }
    }

    func testGroupedOptionsAreSentInsideTheirGroup() throws {
        let schema = try OMPPassMediaFixtures.schema("fal/minimax/speech-2.8-hd")
        let request = try OMPPassMediaInputBuilder(modelName: "Speech", schema: schema, options: [
            "voice_setting.voice_id": .string("Calm_Woman"), "voice_setting.speed": .number(1.5), "language_boost": .string("French"),
        ]).request(from: [Message(role: .user, content: [.text("Bonjour")])])
        XCTAssertEqual(request.values["language_boost"], .string("French"))
        // The rest of the group keeps the model's defaults, since sending one member replaces them all.
        XCTAssertEqual(request.values["voice_setting"], .object([
            "voice_id": .string("Calm_Woman"), "speed": .number(1.5), "vol": .number(1), "pitch": .number(0),
            "english_normalization": .bool(false),
        ]))
        XCTAssertNil(request.values["voice_setting.voice_id"])
        XCTAssertNil(request.values["audio_setting"])
    }
}
