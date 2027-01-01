import AppKit
import XCTest
@testable import Jin

/// Calls the view's own mouse methods. Events sent through a window can start a real drag, which takes over the Mac.
@MainActor
final class WaveformScrubberTests: XCTestCase {
    private func event(_ type: NSEvent.EventType, x: CGFloat) throws -> NSEvent {
        try XCTUnwrap(NSEvent.mouseEvent(
            with: type, location: NSPoint(x: x, y: 10), modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0,
            clickCount: 1, pressure: 1
        ))
    }

    private func scrubber() -> WaveformScrubberView { WaveformScrubberView(frame: NSRect(x: 0, y: 0, width: 200, height: 30)) }

    func testDraggingShowsThePlaceAndLettingGoGoesThere() throws {
        let view = scrubber()
        var shown: [Double?] = [], sought: [Double] = []
        view.onScrub = { shown.append($0) }
        view.onSeek = { sought.append($0) }
        view.mouseDown(with: try event(.leftMouseDown, x: 20))
        view.mouseDragged(with: try event(.leftMouseDragged, x: 100))
        XCTAssertEqual(view.progress, 0.5)
        XCTAssertEqual(sought, [], "Not before the button is up")
        view.mouseDragged(with: try event(.leftMouseDragged, x: 900))
        view.mouseUp(with: try event(.leftMouseUp, x: 150))
        XCTAssertEqual(shown, [0.1, 0.5, 1, nil])
        XCTAssertEqual(sought, [0.75])
        XCTAssertFalse(view.mouseDownCanMoveWindow, "Jin's windows move by their background")
    }

    func testNothingMovesBeforeTheLengthIsKnown() throws {
        let view = scrubber()
        view.isEnabled = false
        view.onScrub = { _ in XCTFail("Scrubbed") }
        view.onSeek = { _ in XCTFail("Sought") }
        view.mouseDown(with: try event(.leftMouseDown, x: 100))
        view.mouseUp(with: try event(.leftMouseUp, x: 100))
        XCTAssertEqual(view.progress, 0)
    }

    func testBarsFillTheWidthAndFollowTheLoudness() {
        let quietThenLoud = [CGFloat](repeating: 0, count: 50) + [CGFloat](repeating: 1, count: 50)
        let bars = WaveformScrubberView.bars(for: quietThenLoud, in: CGSize(width: 200, height: 30))
        XCTAssertEqual(bars.boundingBox.minX, 0, accuracy: 0.01)
        XCTAssertEqual(bars.boundingBox.maxX, 200, accuracy: 0.01)
        XCTAssertEqual(bars.boundingBox.height, 30, accuracy: 0.01)
        // A flat line of dots stands in until the recording is read.
        XCTAssertLessThan(WaveformScrubberView.bars(for: [], in: CGSize(width: 200, height: 30)).boundingBox.height, 3)
        XCTAssertTrue(WaveformScrubberView.bars(for: quietThenLoud, in: .zero).isEmpty)
    }

    func testOnlyWhatHasPlayedIsInColor() throws {
        let view = scrubber()
        view.show(levels: [CGFloat](repeating: 1, count: 100), animated: false)
        view.progress = 0.5
        view.layoutSubtreeIfNeeded()
        view.viewDidMoveToWindow()
        let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: image)
        let scale = CGFloat(image.pixelsWide) / view.bounds.width
        /// The most colorful pixel of a stretch, since bars have gaps between them.
        func saturation(from start: CGFloat, to end: CGFloat) -> CGFloat {
            (Int(start * scale)..<Int(end * scale)).compactMap { x in
                image.colorAt(x: x, y: image.pixelsHigh / 2)?.usingColorSpace(.deviceRGB).map { $0.alphaComponent > 0.05 ? $0.saturationComponent : 0 }
            }.max() ?? 0
        }
        XCTAssertGreaterThan(saturation(from: 5, to: 95), 0.4)
        XCTAssertLessThan(saturation(from: 105, to: 195), 0.1)
    }

    /// Mastered music never gets quiet. Its parts should still show.
    func testLoudMusicIsNotASolidBlock() {
        let loud = (0..<100).map { CGFloat($0.isMultiple(of: 10) ? 1 : 0.75) }
        let shown = AudioWaveformCache.showingChanges(in: loud)
        XCTAssertEqual(shown.max() ?? 0, 1, accuracy: 1e-6)
        XCTAssertLessThan(shown.min() ?? 1, 0.55)
        // Speech has pauses already.
        let speech = (0..<100).map { CGFloat($0 % 4) / 3 }
        XCTAssertEqual(AudioWaveformCache.showingChanges(in: speech), speech)
        XCTAssertEqual(AudioWaveformCache.showingChanges(in: []), [])
    }
}
