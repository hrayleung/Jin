import AVFoundation
import SwiftUI

/// A song or recording in the chat.
struct AudioClipView: View {
    let audio: AudioContent
    /// The same recording in other file formats.
    var otherFormats: [RenderedFileContent] = []

    var body: some View {
        if let url = audio.url {
            // The timeline reuses its rows, and one song's state must not show up in the next.
            AudioClipRow(url: url, title: audio.title, otherFormats: otherFormats).id(url)
        } else {
            AudioClipNotice(symbol: "waveform", text: "Audio")
        }
    }
}

private struct AudioClipRow: View {
    let url: URL
    let title: String?
    let otherFormats: [RenderedFileContent]

    private var file: MediaFile { MediaFile(url: url, title: title ?? "Audio") }

    @ObservedObject private var player = AudioClipPlayer.shared
    @Environment(\.chatMessageSource) private var source
    @State private var waveform: AudioWaveform?
    @State private var isUnreadable = false

    private var isCurrent: Bool { player.url == url }
    private var isPlaying: Bool { isCurrent && player.isPlaying }

    var body: some View {
        Group {
            if isUnreadable || player.unplayable.contains(url) {
                notice
            } else {
                controls
            }
        }
        .task(id: url) { await load() }
    }

    private var controls: some View {
        HStack(spacing: JinSpacing.medium) {
            playButton
            VStack(alignment: .leading, spacing: 3) {
                if let title {
                    Text(title)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .audioFileDrag(url, title: title)
                }
                HStack(spacing: JinSpacing.small) {
                    timeline
                    menu
                }
            }
        }
        .frame(idealWidth: GeneratedMediaMetrics.maxWidth, maxWidth: GeneratedMediaMetrics.maxWidth)
        .padding(.vertical, JinSpacing.xSmall)
        .contentShape(Rectangle())
        // Not draggable as a whole: that would take the drags meant for the waveform.
        .contextMenu { fileItems }
    }

    private var playButton: some View {
        Button { player.toggle(url, title: title, source: source) } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 14, weight: .semibold))
        }
        .buttonStyle(AudioPlayButtonStyle())
        .help(isPlaying ? "Pause" : "Play")
        .accessibilityLabel([isPlaying ? "Pause" : "Play", title].compactMap { $0 }.joined(separator: " "))
    }

    private var menu: some View {
        MediaCardMenu {
            Picker("Speed", selection: Binding(get: { player.speed }, set: { player.setSpeed($0) })) {
                ForEach(AudioClipPlayer.speeds, id: \.self) { speed in
                    Text("\(speed.formatted())×").tag(speed)
                }
            }
            .pickerStyle(.menu)
            Divider()
            fileItems
        }
    }

    @ViewBuilder
    private var fileItems: some View {
        if !otherFormats.isEmpty {
            Menu {
                ForEach(Array(formats.enumerated()), id: \.offset) { _, format in
                    Button(format.url.pathExtension.uppercased()) { MediaFileActions.save(format) }
                }
            } label: {
                Label("Save As", systemImage: "square.and.arrow.down")
            }
        }
        MediaFileMenuItems(file: file, showsSave: otherFormats.isEmpty)
    }

    private var formats: [MediaFile] {
        [file] + otherFormats.compactMap { format in format.url.map { MediaFile(url: $0, title: title ?? "Audio") } }
    }

    private var timeline: some View {
        AudioClipTimeline(
            file: file, title: title, waveform: waveform, player: player,
            playhead: isCurrent ? player.playhead : AudioClipPlayer.Playhead(time: player.position(of: url))
        )
        .frame(height: title == nil ? 34 : 26)
    }

    @ViewBuilder
    private var notice: some View {
        if !url.isFileURL {
            AudioClipNotice(symbol: "waveform.slash", text: "This recording can't be loaded", file: file)
        } else if FileManager.default.fileExists(atPath: url.path) {
            AudioClipNotice(symbol: "waveform.slash", text: "macOS can't play this recording", file: file)
        } else {
            AudioClipNotice(symbol: "waveform.slash", text: "This recording's file is missing")
        }
    }

    private func load() async {
        waveform = AudioWaveformCache.waveform(of: url)
        guard waveform == nil else { return }
        let read = await AudioWaveformCache.read(url)
        guard !Task.isCancelled else { return }
        waveform = read
        isUnreadable = read == nil
    }
}

/// The waveform and the time, which change while a clip plays.
private struct AudioClipTimeline: View {
    let file: MediaFile
    let title: String?
    let waveform: AudioWaveform?
    let player: AudioClipPlayer
    @ObservedObject var playhead: AudioClipPlayer.Playhead

    @State private var scrubbed: Double?

    private var url: URL { file.url }
    private var duration: TimeInterval { waveform?.duration ?? 0 }
    private var time: TimeInterval { scrubbed.map { $0 * duration } ?? playhead.time }

    var body: some View {
        HStack(spacing: JinSpacing.medium) {
            WaveformScrubber(
                file: file,
                levels: waveform?.levels ?? [],
                progress: duration > 0 ? time / duration : 0,
                isEnabled: duration > 0,
                onScrub: { scrubbed = $0 },
                onSeek: { player.seek(url, to: $0 * duration) }
            )
            .accessibilityElement()
            .accessibilityLabel("Position")
            .accessibilityValue("\(AudioClipTimeText.spoken(time)) of \(AudioClipTimeText.spoken(duration))")
            .accessibilityAdjustableAction { direction in
                player.seek(url, to: min(max(playhead.time + (direction == .increment ? 5 : -5), 0), duration))
            }

            timeLabel
        }
    }

    /// The length of a clip, or how far it got.
    private var timeLabel: some View {
        ZStack(alignment: .trailing) {
            // Holds the place of the longest text, so that the waveform keeps its width.
            Text(AudioClipTimeText.short(duration)).hidden()
            Text(AudioClipTimeText.short(time > 0 ? time : duration))
        }
        .font(.caption.weight(.medium))
        .monospacedDigit()
        .foregroundStyle(JinSemanticColor.textSecondary)
        .opacity(duration > 0 ? 1 : 0)
        .fixedSize()
        .frame(maxHeight: .infinity)
        .audioFileDrag(url, title: title)
        .accessibilityHidden(true)
    }
}

enum AudioClipTimeText {
    /// `3:07`, or `1:02:07` past an hour.
    static func short(_ seconds: TimeInterval) -> String {
        Duration.seconds(whole(seconds)).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    static func spoken(_ seconds: TimeInterval) -> String {
        Duration.seconds(whole(seconds)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }

    private static func whole(_ seconds: TimeInterval) -> Int {
        seconds.isFinite ? max(0, Int(seconds)) : 0
    }
}

/// Stands in for a clip that can't be played.
private struct AudioClipNotice: View {
    let symbol: String
    let text: String
    var file: MediaFile?

    var body: some View {
        HStack(spacing: JinSpacing.medium) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(JinSemanticColor.textTertiary)
                .frame(width: AudioPlayButtonStyle.diameter, height: AudioPlayButtonStyle.diameter)
                .background(Circle().fill(JinSemanticColor.controlFill))
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
            if let file {
                MediaCardMenu { MediaFileMenuItems(file: file) }
            }
        }
        .padding(.vertical, JinSpacing.xSmall)
    }
}

private struct AudioPlayButtonStyle: ButtonStyle {
    static let diameter: CGFloat = 36

    func makeBody(configuration: Configuration) -> some View {
        PlayButton(configuration: configuration)
    }

    private struct PlayButton: View {
        let configuration: ButtonStyleConfiguration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .foregroundStyle(Color.accentColor)
                .frame(width: AudioPlayButtonStyle.diameter, height: AudioPlayButtonStyle.diameter)
                .background(Circle().fill(JinSemanticColor.accentSurface))
                .overlay(Circle().fill(Color.accentColor.opacity(configuration.isPressed ? 0.16 : isHovered ? 0.08 : 0)))
                .contentShape(Circle())
                .onHover { isHovered = $0 }
                .animation(JinMotion.hover, value: isHovered)
        }
    }
}

private extension View {
    /// Lets the file be dragged out of the chat, to Finder or another app.
    func audioFileDrag(_ url: URL, title: String?) -> some View {
        contentShape(Rectangle()).onDrag { MediaFileActions.dragProvider(for: url) } preview: {
            Label(title ?? "Audio", systemImage: "waveform")
                .font(.callout.weight(.medium))
                .lineLimit(1)
                .padding(.horizontal, JinSpacing.medium)
                .padding(.vertical, JinSpacing.small)
                .background(RoundedRectangle(cornerRadius: JinRadius.medium, style: .continuous).fill(JinSemanticColor.raisedSurface))
        }
    }
}

// MARK: - Waveforms

struct AudioWaveform: Sendable {
    /// Loudness from 0 to 1, over the length of the recording. Empty when only its length could be read.
    let levels: [CGFloat]
    let duration: TimeInterval
}

/// The waveforms read so far, so that scrolling back to a song doesn't decode it again.
@MainActor
enum AudioWaveformCache {
    private final class Entry {
        let waveform: AudioWaveform
        init(_ waveform: AudioWaveform) { self.waveform = waveform }
    }

    /// Enough for a waveform twice as wide as the chat shows it.
    private nonisolated static let peakCount = 400
    private static let cache = NSCache<NSURL, Entry>()

    static func waveform(of url: URL) -> AudioWaveform? {
        cache.object(forKey: url as NSURL)?.waveform
    }

    static func read(_ url: URL) async -> AudioWaveform? {
        let waveform = await Task.detached(priority: .userInitiated) {
            await Self.waveform(from: url)
        }.value
        if let waveform { cache.setObject(Entry(waveform), forKey: url as NSURL) }
        return waveform
    }

    private nonisolated static func waveform(from url: URL) async -> AudioWaveform? {
        if url.isFileURL, let analysis = try? AudioWaveformExtractor.analyze(contentsOf: url, peakCount: peakCount) {
            let levels = AudioWaveformExtractor.normalize(peaks: analysis.rawPeaks)
            return AudioWaveform(levels: showingChanges(in: levels), duration: analysis.duration)
        }
        // A link, or a format that only the player reads.
        guard url.isFileURL || RemoteMediaURLPolicy.isAllowedForAutomaticFetch(url),
              let (duration, isPlayable) = try? await AVURLAsset(url: url).load(.duration, .isPlayable),
              isPlayable, duration.isNumeric else { return nil }
        return AudioWaveform(levels: [], duration: duration.seconds)
    }

    /// Finished music is about equally loud throughout, which would draw as a solid block. Most of what is always there
    /// is taken off, so that its parts can be told apart.
    nonisolated static func showingChanges(in levels: [CGFloat]) -> [CGFloat] {
        guard let quiet = levels.sorted().dropFirst(levels.count / 10).first else { return levels }
        let constant = min(max(quiet, 0), 1) * 0.65
        return levels.map { max(0, ($0 - constant) / (1 - constant)) }
    }
}
