import XCTest
@testable import Jin

final class OMPPassMediaOptionsDraftTests: XCTestCase {
    private typealias Field = OMPPassMediaSchema.Field

    private func draft(_ modelID: String, saved: [String: JSONValue] = [:]) throws -> (OMPPassMediaOptionsDraft, (String) throws -> Field) {
        let draft = OMPPassMediaOptionsDraft(schema: try OMPPassMediaFixtures.schema(modelID), saved: saved)
        return (draft, { name in try XCTUnwrap(draft.fields.first { $0.name == name }, name) })
    }

    func testOnlyWhatChangedIsSaved() throws {
        var (draft, field) = try draft("fal/veo3.1")
        XCTAssertTrue(draft.isEmpty)
        XCTAssertEqual(draft.result, [:])

        // Sound is on by default, so switching it off is a choice and back on is not.
        let sound = try field("generate_audio")
        XCTAssertTrue(draft.isOn(sound))
        draft.setOn(false, for: sound)
        XCTAssertEqual(draft.result, ["generate_audio": .bool(false)])
        draft.setOn(true, for: sound)
        XCTAssertEqual(draft.result, [:])

        let resolution = try field("resolution")
        guard case .choice(let choices) = resolution.format else { return XCTFail("\(resolution.format)") }
        draft.choose(choices.firstIndex(of: .string("4k")), for: resolution)
        XCTAssertEqual(draft.result, ["resolution": .string("4k")])
        XCTAssertEqual(draft.choiceIndex(for: resolution), choices.firstIndex(of: .string("4k")))
        draft.choose(nil, for: resolution)
        XCTAssertTrue(draft.isEmpty)
    }

    func testNumbersAreCheckedAgainstTheModelsRange() throws {
        var (draft, field) = try draft("fal/flux/schnell")
        let steps = try field("num_inference_steps")
        guard case .number(let low?, let high?, true) = steps.format else { return XCTFail("\(steps.format)") }

        draft.type("4", for: steps)
        XCTAssertNil(draft.problem(with: steps))
        XCTAssertEqual(draft.result, ["num_inference_steps": .number(4)])
        for wrong in ["many", "2.5", String(Int(high) + 1), String(Int(low) - 1)] {
            draft.type(wrong, for: steps)
            XCTAssertEqual(draft.problem(with: steps), "Enter a whole number from \(Int(low)) to \(Int(high)).", wrong)
            XCTAssertFalse(draft.isValid)
            XCTAssertEqual(draft.result, [:], "A wrong number is never saved")
        }
        draft.type("", for: steps)
        XCTAssertTrue(draft.isValid)
        XCTAssertTrue(draft.isEmpty)
    }

    func testSavedOptionsComeBackUnlessTheModelDroppedThem() throws {
        let saved: [String: JSONValue] = [
            "num_inference_steps": .number(8), "output_format": .string("png"), "image_size": .string("no_such_size"), "gone": .bool(true),
        ]
        var (draft, field) = try draft("fal/flux/schnell", saved: saved)
        XCTAssertEqual(draft.typedText(for: try field("num_inference_steps")), "8", "Not 8.0")
        XCTAssertEqual(draft.result, ["num_inference_steps": .number(8), "output_format": .string("png")])
        draft.reset()
        XCTAssertEqual(draft.result, [:])
    }

    func testARequiredSwitchLeftOffIsStillAnAnswer() throws {
        let form = try JSONDecoder().decode(JSONValue.self, from: Data(#"""
            {"type": "object", "required": ["keep_sound"], "properties": {"keep_sound": {"type": "boolean"}, "note": {"type": "string", "maxLength": 5}}}
            """#.utf8))
        var draft = OMPPassMediaOptionsDraft(schema: OMPPassMediaSchema(jsonSchema: form), saved: [:])
        XCTAssertEqual(draft.result, ["keep_sound": .bool(false)])
        let note = try XCTUnwrap(draft.fields.first { $0.name == "note" })
        draft.type("too long", for: note)
        XCTAssertEqual(draft.problem(with: note), "Too long by 3 characters.")
    }

    func testOptionsThatBelongTogetherShareASection() throws {
        let voice = try draft("fal/minimax/speech-2.8-hd").0.sections
        XCTAssertEqual(voice.first?.title, "Options")
        let setting = try XCTUnwrap(voice.first { $0.title == "Voice Setting" })
        XCTAssertTrue(setting.fields.map(\.title).starts(with: ["Voice ID", "Speed", "Volume", "Pitch"]), "\(setting.fields.map(\.title))")
        XCTAssertEqual(voice.flatMap(\.fields).count, try draft("fal/minimax/speech-2.8-hd").0.fields.count)
        // A single section needs no heading.
        XCTAssertEqual(try draft("fal/elevenlabs/music").0.sections.map(\.title), [nil])

        let form = try JSONDecoder().decode(JSONValue.self, from: Data(#"""
            {"type": "object", "required": ["style"], "properties": {"style": {"type": "string"}, "seed": {"type": "integer"}}}
            """#.utf8))
        XCTAssertEqual(OMPPassMediaOptionsDraft(schema: OMPPassMediaSchema(jsonSchema: form), saved: [:]).sections.map(\.title), ["Required", "Options"])
    }

    func testOnlyAChoiceIsPutIntoWords() throws {
        let (_, field) = try draft("fal/demucs")
        XCTAssertEqual(OMPPassMediaOptionsDraft.label(for: .string("wav"), of: try field("output_format")), "WAV")
        XCTAssertEqual(OMPPassMediaOptionsDraft.label(for: .string("htdemucs_ft"), of: try field("model")), "htdemucs_ft", "A model goes by its ID")
        let (_, voice) = try draft("fal/minimax/speech-2.8-hd")
        XCTAssertEqual(OMPPassMediaOptionsDraft.label(for: .string("Wise_Woman"), of: try voice("voice_setting.voice_id")), "Wise_Woman", "What to type")
    }

    // MARK: - From the sheet to the request

    func testOptionsReachTheModelTheyWereSetForAndNoOther() throws {
        let controls = OMPPassMediaControls(modelID: "fal/veo3.1", values: ["resolution": .string("4k")])
        XCTAssertEqual(controls.values(for: "FAL/Veo3.1"), ["resolution": .string("4k")])
        XCTAssertEqual(controls.values(for: "fal/flux/schnell"), [:])

        // They are saved with the chat.
        let stored = try JSONDecoder().decode(GenerationControls.self, from: JSONEncoder().encode(GenerationControls(ompPassMedia: controls)))
        XCTAssertEqual(stored.ompPassMedia, controls)
        // Chats from before have none.
        XCTAssertNil(try JSONDecoder().decode(GenerationControls.self, from: Data(#"{"providerSpecific": {}}"#.utf8)).ompPassMedia)

        func kept(_ provider: ProviderType?, _ modelID: String) -> Bool {
            var controls = stored
            ChatControlNormalizationSupport.normalizeOMPPassMediaControls(controls: &controls, providerType: provider, modelID: modelID)
            return controls.ompPassMedia != nil
        }
        XCTAssertTrue(kept(.ompPass, "fal/veo3.1"))
        XCTAssertFalse(kept(.ompPass, "fal/flux/schnell"))
        XCTAssertFalse(kept(.openai, "fal/veo3.1"))
    }

    func testTheSheetSaysWhatToAttach() throws {
        XCTAssertEqual(try OMPPassMediaFixtures.schema("fal/kling-video/v3/pro/image-to-video").attachmentSummary, "Attach: start image, end image (optional)")
        XCTAssertEqual(try OMPPassMediaFixtures.schema("fal/flux-pro/v1/fill").attachmentSummary, "Attach: image, mask")
        // One of `image_urls` and `history` is needed.
        XCTAssertEqual(try OMPPassMediaFixtures.schema("fal/nano-banana-pro/edit").attachmentSummary, "Attach: images")
        XCTAssertNil(try OMPPassMediaFixtures.schema("fal/flux/schnell").attachmentSummary)
    }
}
