import AVFoundation
import XCTest
@testable import Jin

/// Everything here is silent, and the keyboard's play key stays with whoever runs the tests.
@MainActor
final class AudioClipPlayerTests: XCTestCase {
    private let chat = UUID()
    private let message = UUID()
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func player() -> AudioClipPlayer { AudioClipPlayer(mediaKeys: MediaKeys(isConnected: false)) }
    private var source: ChatMessageSource { ChatMessageSource(conversationID: chat, messageID: message) }

    private func silence(_ name: String, seconds: Double) throws -> URL {
        let url = folder.appendingPathComponent("\(name).wav")
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8_000, channels: 1))
        let frames = AVAudioFrameCount(seconds * 8_000)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return url
    }

    private func wait(_ what: String, until condition: () -> Bool) async throws {
        for _ in 0..<150 where !condition() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(condition(), what)
    }

    func testOneClipPlaysAtATimeAndEachKeepsItsPlace() throws {
        let player = player()
        let (vocals, drums) = (try silence("vocals", seconds: 30), try silence("drums", seconds: 30))
        player.seek(drums, to: 7)
        player.toggle(vocals, title: "Vocals")
        player.seek(vocals, to: 12)
        XCTAssertTrue(player.isPlaying)

        player.toggle(drums, title: "Drums")
        XCTAssertEqual(player.url, drums)
        XCTAssertEqual(player.position(of: drums), 7, "Where it was put before it played")
        XCTAssertEqual(player.position(of: vocals), 12, accuracy: 0.5)

        player.toggle(drums, title: "Drums")
        XCTAssertFalse(player.isPlaying)
        XCTAssertTrue(player.hasMediaKeys, "The play key resumes what was paused")
        player.stop()
        XCTAssertFalse(player.hasMediaKeys)
    }

    /// The play key would otherwise restart the song instead of the user's music app.
    func testAnEndedClipGivesTheMediaKeysBack() async throws {
        let player = player()
        let clip = try silence("clip", seconds: 0.3)
        player.toggle(clip, title: nil)
        XCTAssertTrue(player.hasMediaKeys)
        try await wait("ends") { !player.isPlaying }
        try await wait("returns to its start") { player.position(of: clip) == 0 }
        XCTAssertFalse(player.hasMediaKeys)
        XCTAssertEqual(player.url, clip, "It can be played again")
    }

    func testAVideoTakesOverFromASong() async throws {
        let player = player()
        player.toggle(try silence("song", seconds: 30), title: nil)
        let video = AVPlayer(url: try silence("video", seconds: 30))
        video.play()
        try await wait("gives way") { !player.isPlaying && !player.hasMediaKeys }
        player.toggle(try XCTUnwrap(player.url), title: nil)
        XCTAssertEqual(video.rate, 0, "Both at once")
        player.stop()
    }

    func testAClipStopsWithItsChatOrMessageAndNoOther() throws {
        let clip = try silence("clip", seconds: 30)
        func isPlaying(after change: (AudioClipPlayer) -> Void) -> Bool {
            let player = player()
            player.toggle(clip, title: nil, source: source)
            change(player)
            defer { player.stop() }
            return player.isPlaying
        }
        // A reply that finishes in another chat, or another window that changes chats.
        XCTAssertTrue(isPlaying { $0.stop(ifFromChat: UUID()) })
        XCTAssertTrue(isPlaying { $0.stop(ifFromAnyOf: [UUID()]) })
        XCTAssertFalse(isPlaying { $0.stop(ifFromChat: self.chat) })
        XCTAssertFalse(isPlaying { $0.stop(ifFromAnyOf: [UUID(), self.message]) })
    }

    func testAFileThatCannotBePlayedIsRemembered() async throws {
        let player = player()
        let file = folder.appendingPathComponent("song.mp3")
        try Data("not a song".utf8).write(to: file)
        player.toggle(file, title: nil)
        try await wait("fails") { player.unplayable.contains(file) }
        XCTAssertNil(player.url)
        XCTAssertFalse(player.isPlaying)
        XCTAssertFalse(player.hasMediaKeys)
    }
}
