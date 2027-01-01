import AppKit
import SwiftUI

/// A recording's waveform, which is also what moves its playhead: click or drag.
///
/// It is an AppKit view because Jin's windows move by their background, and SwiftUI's own drags count as that.
struct WaveformScrubber: NSViewRepresentable {
    /// The file its right-click menu is for.
    let file: MediaFile
    /// Loudness from 0 to 1 over the length of the recording. While it is empty, the waveform is a flat line.
    let levels: [CGFloat]
    let progress: Double
    /// Off until the length of the recording is known.
    let isEnabled: Bool
    /// The place under the pointer during a drag, and `nil` after it.
    let onScrub: (Double?) -> Void
    let onSeek: (Double) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> WaveformScrubberView {
        WaveformScrubberView()
    }

    func updateNSView(_ view: WaveformScrubberView, context: Context) {
        view.fileMenu.file = file
        view.onScrub = onScrub
        view.onSeek = onSeek
        view.isEnabled = isEnabled
        view.show(levels: levels, animated: !reduceMotion)
        view.progress = progress
    }
}

final class WaveformScrubberView: NSView {
    private static let barWidth: CGFloat = 2.5
    private static let barSpacing: CGFloat = 2

    let fileMenu = MediaFileMenu()
    var onScrub: (Double?) -> Void = { _ in }
    var onSeek: (Double) -> Void = { _ in }
    var isEnabled = true {
        didSet { if isEnabled != oldValue { window?.invalidateCursorRects(for: self) } }
    }
    var progress = 0.0 {
        didSet { if progress != oldValue { placePlayhead() } }
    }

    private var levels: [CGFloat] = []
    private let remaining = CAShapeLayer()
    private let played = CAShapeLayer()
    /// Ends at the playhead and cuts off the rest of the played bars.
    private let playedPart = CALayer()
    private var drawnSize = CGSize.zero

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        playedPart.masksToBounds = true
        playedPart.anchorPoint = .zero
        playedPart.addSublayer(played)
        layer?.addSublayer(remaining)
        layer?.addSublayer(playedPart)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isFlipped: Bool { true }

    // MARK: - Drawing

    func show(levels: [CGFloat], animated: Bool) {
        guard levels != self.levels else { return }
        self.levels = levels
        redraw(animated: animated && window != nil)
    }

    override func layout() {
        super.layout()
        if bounds.size != drawnSize { redraw(animated: false) }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateColors()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        [remaining, played].forEach { $0.contentsScale = scale }
    }

    private func redraw(animated: Bool) {
        drawnSize = bounds.size
        let bars = Self.bars(for: levels, in: bounds.size)
        for layer in [remaining, played] {
            if animated {
                // The bars rise out of the flat line that stood in for them.
                let rise = CABasicAnimation(keyPath: "path")
                rise.fromValue = layer.path
                rise.duration = 0.3
                rise.timingFunction = CAMediaTimingFunction(name: .easeOut)
                layer.add(rise, forKey: "rise")
            }
            withoutAnimation { layer.path = bars }
        }
        placePlayhead()
    }

    private func placePlayhead() {
        let scale = window?.backingScaleFactor ?? 2
        // Whole pixels, or the edge shows as a thin line in another color.
        let end = (bounds.width * min(max(progress, 0), 1) * scale).rounded() / scale
        withoutAnimation {
            playedPart.bounds = CGRect(x: 0, y: 0, width: end, height: bounds.height)
        }
    }

    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            withoutAnimation {
                remaining.fillColor = NSColor.labelColor.withAlphaComponent(0.2).cgColor
                played.fillColor = NSColor.controlAccentColor.cgColor
            }
        }
    }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    static func bars(for levels: [CGFloat], in size: CGSize) -> CGPath {
        let path = CGMutablePath()
        let count = Int((size.width + barSpacing) / (barWidth + barSpacing))
        guard count > 0, size.height >= barWidth else { return path }
        // Spread out so that the last bar ends where the view does.
        let step = count > 1 ? (size.width - barWidth) / CGFloat(count - 1) : 0
        for (index, level) in AudioWaveformExtractor.resample(peaks: levels, targetCount: count).enumerated() {
            let height = barWidth + (size.height - barWidth) * min(max(level, 0), 1)
            let bar = CGRect(x: CGFloat(index) * step, y: (size.height - height) / 2, width: barWidth, height: height)
            path.addRoundedRect(in: bar, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2)
        }
        return path
    }

    // MARK: - Scrubbing

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        if isEnabled { addCursorRect(bounds, cursor: .pointingHand) }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        fileMenu.makeMenu()
    }

    override func mouseDown(with event: NSEvent) {
        scrub(to: event)
    }

    override func mouseDragged(with event: NSEvent) {
        scrub(to: event)
    }

    override func mouseUp(with event: NSEvent) {
        guard isEnabled else { return }
        progress = place(of: event)
        onSeek(progress)
        onScrub(nil)
    }

    private func scrub(to event: NSEvent) {
        guard isEnabled else { return }
        progress = place(of: event)
        onScrub(progress)
    }

    private func place(of event: NSEvent) -> Double {
        guard bounds.width > 0 else { return 0 }
        return min(max(convert(event.locationInWindow, from: nil).x / bounds.width, 0), 1)
    }
}
