import XCTest
@testable import Jin

final class OMPPassMediaSchemaTests: XCTestCase {
    func testEachModelsMessageFieldIsFound() throws {
        let expected: [String: String?] = [
            "fal/flux/schnell": "prompt",
            "fal/veo3.1": "prompt",
            "fal/elevenlabs/music": "prompt",
            // `text` is what the voice says; the optional `prompt` only describes the delivery.
            "fal/qwen-3-tts/text-to-speech/1.7b": "text",
            "fal/f5-tts": "gen_text",
            "fal/demucs": nil,
            "fal/meshy/rigging": nil,
            "fal/sync-lipsync/v2": nil,
        ]
        for (id, name) in expected {
            XCTAssertEqual(try OMPPassMediaFixtures.schema(id).promptFieldName, name, id)
        }
    }

    func testFileFieldsKeepTheFormsOrder() throws {
        func names(_ id: String, _ kind: OMPPassMediaFileKind) throws -> [String] {
            try OMPPassMediaFixtures.schema(id).fileFields(kind).map(\.name)
        }
        XCTAssertEqual(try names("fal/kling-video/v3/pro/image-to-video", .image), ["start_image_url", "end_image_url"])
        XCTAssertEqual(try names("fal/flux-pro/v1/fill", .image), ["image_url", "mask_url"])
        XCTAssertEqual(
            try names("fal/hunyuan3d-v3/image-to-3d", .image),
            ["input_image_url", "back_image_url", "left_image_url", "right_image_url"]
        )
        XCTAssertEqual(try names("fal/kling-video/v3/pro/motion-control", .video), ["video_url"])
        XCTAssertEqual(try names("fal/sync-lipsync/v2", .audio), ["audio_url"])
        XCTAssertEqual(try names("fal/meshy/rigging", .model3D), ["model_url"])
        XCTAssertEqual(try names("fal/flux/schnell", .image), [])
        // A saved voice embedding is a link, but not to audio anyone can attach.
        XCTAssertEqual(try names("fal/qwen-3-tts/text-to-speech/1.7b", .audio), [])

        let edit = try OMPPassMediaFixtures.schema("fal/nano-banana-pro/edit")
        XCTAssertEqual(edit.field(named: "image_urls")?.format, .file(.image, isList: true, maxItems: nil))
        XCTAssertTrue(edit.requiredAlternatives.contains(["image_urls"]))
    }

    func testOptionsCarryChoicesRangesAndDefaults() throws {
        let veo = try OMPPassMediaFixtures.schema("fal/veo3.1")
        XCTAssertEqual(
            veo.options.map(\.name),
            ["aspect_ratio", "duration", "negative_prompt", "resolution", "generate_audio", "seed", "auto_fix", "safety_tolerance"]
        )
        let duration = try XCTUnwrap(veo.field(named: "duration"))
        XCTAssertEqual(duration.format, .choice([.string("4s"), .string("6s"), .string("8s")]))
        XCTAssertEqual(duration.defaultValue, .string("8s"))
        XCTAssertEqual(veo.field(named: "generate_audio")?.format, .toggle)
        XCTAssertEqual(veo.field(named: "seed")?.format, .number(minimum: nil, maximum: nil, isInteger: true))

        let schnell = try OMPPassMediaFixtures.schema("fal/flux/schnell")
        XCTAssertEqual(schnell.field(named: "num_images")?.format, .number(minimum: 1, maximum: 4, isInteger: true))
        // `image_size` is a named size or a width and height; the names are what a menu can offer.
        guard case .choice(let sizes) = schnell.field(named: "image_size")?.format else {
            return XCTFail("image_size should be a choice")
        }
        XCTAssertTrue(sizes.contains(.string("square_hd")))
        XCTAssertFalse(schnell.options.contains { $0.name == "sync_mode" }, "Jin decides how results come back")

        // The lip-sync models use the same name for a real choice.
        XCTAssertTrue(try OMPPassMediaFixtures.schema("fal/sync-lipsync/v2").options.contains { $0.name == "sync_mode" })
    }

    /// How HeyGen's forms list their voices.
    func testChoicesMayStandBesideTheAlternatives() throws {
        let form = #"{"properties": {"voice": {"enum": ["Ivy", "Chill Brian"], "anyOf": [{"type": "string"}, {"type": "null"}]}}}"#
        let schema = OMPPassMediaSchema(jsonSchema: try JSONDecoder().decode(JSONValue.self, from: Data(form.utf8)), category: "image-to-video")
        XCTAssertEqual(schema.field(named: "voice")?.format, .choice([.string("Ivy"), .string("Chill Brian")]))
    }

    func testRequiredFieldsWithADefaultAreOptional() throws {
        let motion = try OMPPassMediaFixtures.schema("fal/kling-video/v3/pro/motion-control")
        XCTAssertEqual(motion.fields.filter(\.isRequired).map(\.name).sorted(), ["character_orientation", "image_url", "video_url"])
        let withDefault = OMPPassMediaSchema(jsonSchema: .object([
            "type": .string("object"),
            "required": .array([.string("steps")]),
            "properties": .object(["steps": .object(["type": .string("integer"), "default": .number(4)])]),
        ]))
        XCTAssertEqual(withDefault.field(named: "steps")?.isRequired, false)
    }

    func testAcceptsOnlyValuesTheModelTakes() throws {
        let schnell = try OMPPassMediaFixtures.schema("fal/flux/schnell")
        let count = try XCTUnwrap(schnell.field(named: "num_images"))
        XCTAssertTrue(count.accepts(.number(4)))
        XCTAssertFalse(count.accepts(.number(5)))
        XCTAssertFalse(count.accepts(.number(1.5)))
        XCTAssertFalse(count.accepts(.string("2")))
        let format = try XCTUnwrap(schnell.field(named: "output_format"))
        XCTAssertTrue(format.accepts(.string("png")))
        XCTAssertFalse(format.accepts(.string("tiff")))
    }

    func testAmbiguousLinksFollowTheModelsCategory() {
        let form = JSONValue.object([
            "type": .string("object"),
            "properties": .object([
                "reference_url": .object(["type": .string("string")]),
                "speaker": .object(["type": .string("string")]),
                "background": .object(["type": .string("string")]),
                "lora_url": .object(["type": .string("string")]),
                "font_url": .object(["type": .string("string")]),
                "model_url": .object(["type": .string("string")]),
            ]),
        ])
        let audio = OMPPassMediaSchema(jsonSchema: form, category: "audio-to-audio")
        XCTAssertEqual(audio.fileFields(.audio).map(\.name), ["reference_url"])
        XCTAssertEqual(Set(audio.options.map(\.name)), ["speaker", "background", "lora_url", "font_url", "model_url"])
        XCTAssertEqual(OMPPassMediaSchema(jsonSchema: form, category: "text-to-image").fileFields(.audio), [])
        // `model_url` is a 3D model for a 3D tool, and the weights to run for anything else.
        XCTAssertEqual(OMPPassMediaSchema(jsonSchema: form, category: "3d-to-3d").fileFields(.model3D).map(\.name).sorted(), ["model_url", "reference_url"])
    }

    func testLocalReferencesResolveAndLoopsEnd() {
        let form = JSONValue.object([
            "type": .string("object"),
            "properties": .object([
                "style": .object(["$ref": .string("#/$defs/Style"), "default": .string("photo")]),
                "loop": .object(["$ref": .string("#/$defs/Loop")]),
            ]),
            "$defs": .object([
                "Style": .object(["type": .string("string"), "enum": .array([.string("photo"), .string("ink")])]),
                "Loop": .object(["$ref": .string("#/$defs/Loop")]),
            ]),
        ])
        let schema = OMPPassMediaSchema(jsonSchema: form)
        XCTAssertEqual(schema.field(named: "style")?.format, .choice([.string("photo"), .string("ink")]))
        XCTAssertEqual(schema.field(named: "style")?.defaultValue, .string("photo"))
        XCTAssertEqual(schema.field(named: "loop")?.format, .unsupported)
    }

    func testNamesReadNaturally() {
        XCTAssertEqual(OMPPassMediaSchema.humanized("num_inference_steps"), "Number of Inference Steps")
        XCTAssertEqual(OMPPassMediaSchema.humanized("cfg_scale"), "CFG Scale")
        XCTAssertEqual(OMPPassMediaSchema.humanized("music_length_ms"), "Music Length (ms)")
        XCTAssertEqual(OMPPassMediaSchema.humanized("is_a_t_pose"), "Is a T Pose")
        XCTAssertEqual(OMPPassMediaSchema.humanized("lead_vocal"), "Lead Vocal")
        XCTAssertEqual(OMPPassMediaSchema.fileLabel("start_image_url"), "start image")
        XCTAssertEqual(OMPPassMediaSchema.fileLabel("image_urls"), "images")
        XCTAssertEqual(OMPPassMediaSchema.fileLabel("mask_url"), "mask")
    }

    /// A title that is only the field's name with capitals gives way. One that somebody wrote stays.
    func testTitlesAreTheModelsOwnWhereItHasAny() throws {
        let meshy = try OMPPassMediaFixtures.schema("fal/meshy/v6/text-to-3d")
        XCTAssertEqual(meshy.field(named: "enable_pbr")?.title, "Enable PBR")
        XCTAssertEqual(meshy.field(named: "rigging_height_meters")?.title, "Rigging Height (meters)")
        XCTAssertEqual(try OMPPassMediaFixtures.schema("fal/flux/schnell").field(named: "guidance_scale")?.title, "Guidance scale (CFG)")
        XCTAssertEqual(try OMPPassMediaFixtures.schema("fal/nano-banana-pro/edit").field(named: "num_images")?.title, "Number of Images")
    }

    func testChoicesReadNaturally() {
        let labels = [
            "landscape_16_9": "Landscape 16:9", "square_hd": "Square HD", "none": "None", "": "None", "jpeg": "JPEG", "4k": "4k",
            "mp3_44100_128": "MP3 44100 128", "ue5_mannequin": "UE5 Mannequin", "cut_off": "Cut Off",
            // Written the way they are meant to be.
            "16:9": "16:9", "1080p": "1080p", "Uncle_Fu": "Uncle Fu", "a-pose": "a-pose", "F5-TTS": "F5-TTS", "en": "en", "8s": "8s",
        ]
        for (value, label) in labels { XCTAssertEqual(OMPPassMediaSchema.choiceLabel(value), label, value) }
    }

    /// MiniMax's voices keep the voice itself inside `voice_setting`.
    func testGroupsOfOptionsAreShownOneByOne() throws {
        let schema = try OMPPassMediaFixtures.schema("fal/minimax/speech-2.8-hd")
        let voice = try XCTUnwrap(schema.field(named: "voice_setting.voice_id"))
        XCTAssertEqual(voice.title, "Voice ID")
        XCTAssertEqual(voice.group?.title, "Voice Setting")
        XCTAssertEqual(voice.defaultValue, .string("Wise_Woman"))
        XCTAssertFalse(voice.isRequired)
        XCTAssertTrue(schema.options.contains(voice))
        XCTAssertNil(schema.field(named: "voice_setting"))
        XCTAssertEqual(schema.promptFieldName, "prompt")
        // Its only member is a list.
        XCTAssertEqual(schema.field(named: "pronunciation_dict")?.format, .unsupported)

        // A color needs all three of its parts, so no single one can be set.
        let color = try JSONDecoder().decode(JSONValue.self, from: Data(#"""
            {"type": "object", "properties": {"tint": {"type": "object", "required": ["r", "g"], "properties": {"r": {"type": "integer"}, "g": {"type": "integer"}}}}}
            """#.utf8))
        XCTAssertEqual(OMPPassMediaSchema(jsonSchema: color).options, [])
    }
}
