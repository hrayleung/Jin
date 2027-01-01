import JinSearchKernel
import XCTest

final class JinSearchKernelTests: XCTestCase {
    // MARK: - Find

    func testFindsASCIILettersInEitherCaseAndNothingElse() {
        XCTAssertEqual(find("swift", in: "I like SwIfT"), 7)
        XCTAssertEqual(find("z", in: "A-Z"), 2)
        // These differ from a letter or from each other by the same bit as capitals do.
        XCTAssertNil(find("{", in: "["))
        XCTAssertNil(find("`", in: "@"))
        XCTAssertNil(find("0", in: "\u{10}"))
        XCTAssertNil(find("é", in: "É"))
    }

    func testEmptyAndOversizedNeedlesAreNotFound() {
        XCTAssertNil(find("", in: "text"))
        XCTAssertNil(find("longer than the text", in: "text"))
        XCTAssertNil(find("a", in: ""))
    }

    func testAgreesWithASimpleSearch() {
        // Few different letters make for many near misses.
        let alphabets = ["aAbB", "aAbBzZ@[`{ 搜索é"].map { Array($0.utf8) }
        var generator = SeededGenerator(seed: 3)
        for _ in 0..<30_000 {
            let alphabet = alphabets.randomElement(using: &generator)!
            let text = (0..<Int.random(in: 0...220, using: &generator)).map { _ in alphabet.randomElement(using: &generator)! }
            let needle = (0..<Int.random(in: 1...6, using: &generator))
                .map { _ in lowercased(alphabet.randomElement(using: &generator)!) }
            let expected = text.indices.first { start in
                start + needle.count <= text.count
                    && zip(text[start...], needle).allSatisfy { lowercased($0) == $1 }
            }
            let offset = jin_search_find(text, text.count, needle, needle.count)
            XCTAssertEqual(offset >= 0 ? offset : nil, expected)
        }
    }

    /// Every size that the vector code treats differently, with the text right up against memory that can't be read.
    func testNeverReadsOutsideTheText() {
        let guarded = GuardedPage()
        for length in 1...200 {
            let text = guarded.place([UInt8](repeating: UInt8(ascii: "a"), count: length))
            XCTAssertEqual(jin_search_classify(text, length), .plain)
            for needleLength in [1, 2, 3, 15, 16, 17, 64, 65] where needleLength <= length {
                var needle = [UInt8](repeating: UInt8(ascii: "a"), count: needleLength)
                XCTAssertEqual(jin_search_find(text, length, needle, needleLength), 0)
                needle[needleLength - 1] = UInt8(ascii: "b")
                XCTAssertEqual(jin_search_find(text, length, needle, needleLength), -1)
            }
        }

        let json = Array(#"[{"type":"text","text":"a\u00e9"},{"type":"image","image":{"data":"QUJD\/"}}]"#.utf8)
        var output = [UInt8](repeating: 0, count: 100)
        for length in 0...json.count {
            let text = guarded.place(Array(json.prefix(length)))
            // Cut short anywhere, it is no longer an array.
            XCTAssertEqual(jin_search_extract(text, length, &output, output.count), length == json.count ? 3 : -1)
        }
    }

    // MARK: - Extract

    func testReportsTheRoomItNeedsWithoutOverrunningTheOutput() {
        let json = Array(#"[{"text":"twelve bytes","type":"text"}]"#.utf8)
        for capacity in 0...14 {
            var output = [UInt8](repeating: 0xAA, count: 16)
            XCTAssertEqual(jin_search_extract(json, json.count, &output, capacity), 12)
            XCTAssertTrue(output[capacity...].allSatisfy { $0 == 0xAA }, "wrote past \(capacity) bytes")
            if capacity >= 12 { XCTAssertEqual(String(decoding: output.prefix(12), as: UTF8.self), "twelve bytes") }
        }
    }

    func testReadsEscapes() {
        XCTAssertEqual(extract(#"[{"type":"text","text":"\"\\\/\b\f\n\r\t\u0041\u00e9\u641c\ud83d\ude80"}]"#), "\"\\/\u{8}\u{C}\n\r\tAé搜🚀")
    }

    func testDeclinesWhatTheEncoderWouldNotWrite() {
        for json in [
            #"[{"type":"text","text":"\ud83d"}]"#, #"[{"type":"text","text":"\ude80"}]"#, #"[{"type":"text","text":"\ud83dx"}]"#,
            #"[{"type":"text","text":"\x"}]"#, #"[{"type":"text","text":"\u12G4"}]"#, #"[{"type":"text","text":null}]"#,
            #"[{"type":"text"}]"#, #"[{"text":"x"}]"#, #"[{"type":"text","text":"x"},]"#, #"[{"type":"text","text":"x"}] x"#,
            #"{"type":"text","text":"x"}"#, #"["text"]"#, #"[{"type" "text"}]"#, #"[{"type":"file","file":{}}]"#, "", " ", "[", "nul"
        ] {
            XCTAssertNil(extract(json), json)
        }
    }

    func testStepsOverPartsItDoesNotKnow() {
        XCTAssertEqual(extract(#"[{"type":"hologram","hologram":{"a":[1,-2.5e3,true,{"b":"]"}]}},{"type":"text","text":"x"}]"#), "x")
        XCTAssertEqual(extract("[]"), "")
    }

    // MARK: - Helpers

    private func find(_ needle: String, in text: String) -> Int? {
        let text = Array(text.utf8), needle = Array(needle.utf8)
        let offset = jin_search_find(text, text.count, needle, needle.count)
        return offset >= 0 ? offset : nil
    }

    private func extract(_ json: String) -> String? {
        let json = Array(json.utf8)
        var output = [UInt8](repeating: 0, count: json.count)
        let length = jin_search_extract(json, json.count, &output, output.count)
        return length >= 0 ? String(decoding: output.prefix(length), as: UTF8.self) : nil
    }

    private func lowercased(_ byte: UInt8) -> UInt8 {
        (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte) ? byte + 32 : byte
    }
}

/// A page of memory followed by one that crashes the test when touched.
private final class GuardedPage {
    private let size = Int(getpagesize())
    private let memory: UnsafeMutableRawPointer

    init() {
        memory = mmap(nil, size * 2, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0)
        mprotect(memory + size, size, PROT_NONE)
    }

    deinit { munmap(memory, size * 2) }

    /// Puts `bytes` at the very end of the readable page.
    func place(_ bytes: [UInt8]) -> UnsafePointer<UInt8> {
        let start = (memory + size - bytes.count).assumingMemoryBound(to: UInt8.self)
        start.update(from: bytes, count: bytes.count)
        return UnsafePointer(start)
    }
}
