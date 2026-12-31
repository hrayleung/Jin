import AppKit
import AVFoundation
import Combine
import SwiftUI

/// The message a view is part of.
struct ChatMessageSource: Equatable {
    let conversationID: UUID
    let messageID: UUID
}

private struct ChatMessageSourceKey: EnvironmentKey {
    static let defaultValue: ChatMessageSource? = nil
}

extension EnvironmentValues {
    var chatMessageSource: ChatMessageSource? {
        get { self[ChatMessageSourceKey.self] }
        set { self[ChatMessageSourceKey.self] = newValue }
    }
}

/// Plays the songs and recordings in a chat, one at a time.
///
/// It lives outside the timeline, which recycles rows as they scroll away. A song goes on while the chat is read.
@MainActor
final class AudioClipPlayer: ObservableObject {
    /// How far the current clip has played. It changes many times a second, so it is kept apart from the player: only
    /// the clip that plays redraws with it.
    @MainActor
    final class Playhead: ObservableObject {
        @Published fileprivate(set) var time: TimeInterval

        init(time: TimeInterval = 0) {
            self.time = time
        }
    }

    static let shared = AudioClipPlayer()
    static let speeds: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 2]
    private static let updatesPerSecond: CMTimeScale = 30

    /// The clip that plays, or was paused last.
    @Published private(set) var url: URL?
    @Published private(set) var isPlaying = false
    @Published private(set) var speed: Float = 1
    /// Clips macOS turned out not to be able to play.
    @Published private(set) var unplayable: Set<URL> = []
    /// Where the other clips continue.
    @Published private var positions: [URL: TimeInterval] = [:]
    /// From a clip's start until it ends or something else plays.
    @Published private(set) var hasMediaKeys = false
    let playhead = Playhead()

    private let player = AVPlayer()
    private let mediaKeys: MediaKeys
    private var title: String?
    private var source: ChatMessageSource?
    private weak var window: NSWindow?
    /// A video in the chat, which plays by itself.
    private weak var otherPlayer: AVPlayer?
    private var pendingSeek = 0
    private var timeObserver: Any?
    private var itemStatus: AnyCancellable?
    private var observations: Set<AnyCancellable> = []

    init(mediaKeys: MediaKeys? = nil) {
        self.mediaKeys = mediaKeys ?? MediaKeys()
        player.actionAtItemEnd = .pause
        let interval = CMTime(value: 1, timescale: Self.updatesPerSecond)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.advance(to: time) }
        }
        NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in self?.finish(notification.object as? AVPlayerItem) }
            .store(in: &observations)
        // Something else may pause it, such as an audio device that goes away.
        player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.followPlayer() }
            .store(in: &observations)
        NotificationCenter.default.publisher(for: AVPlayer.rateDidChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in self?.giveWay(to: notification.object as? AVPlayer) }
            .store(in: &observations)
        NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                guard let self, let window = self.window, window === notification.object as? NSWindow else { return }
                self.stop()
            }
            .store(in: &observations)
    }

    // MARK: - Playback

    func position(of url: URL) -> TimeInterval {
        url == self.url ? playhead.time : positions[url] ?? 0
    }

    func toggle(_ url: URL, title: String?, source: ChatMessageSource? = nil) {
        if url != self.url {
            load(url, title: title)
            self.source = source
            window = NSApp?.currentEvent?.window ?? NSApp?.keyWindow
            play()
        } else if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func seek(_ url: URL, to time: TimeInterval) {
        let time = max(0, time)
        guard url == self.url else {
            positions[url] = time
            return
        }
        playhead.time = time
        // Until the player gets there it still reports the old time, which would make the playhead jump back.
        pendingSeek += 1
        let seek = pendingSeek
        let target = CMTime(seconds: time, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.pendingSeek == seek else { return }
                self.pendingSeek = 0
                self.publishNowPlaying()
            }
        }
    }

    func setSpeed(_ speed: Float) {
        self.speed = speed
        player.defaultRate = speed
        if isPlaying { player.rate = speed }
        publishNowPlaying()
    }

    func stop() {
        guard url != nil else { return }
        player.pause()
        player.replaceCurrentItem(with: nil)
        itemStatus = nil
        pendingSeek = 0
        url = nil
        title = nil
        source = nil
        isPlaying = false
        positions = [:]
        playhead.time = 0
        releaseMediaKeys()
    }

    /// For when the user leaves a chat, or it closes. Nothing on screen could pause its song anymore.
    func stop(ifFromChat conversationID: UUID) {
        if source?.conversationID == conversationID { stop() }
    }

    /// For when messages are deleted.
    func stop(ifFromAnyOf messageIDs: Set<UUID>) {
        if let source, messageIDs.contains(source.messageID) { stop() }
    }

    private func load(_ url: URL, title: String?) {
        if let previous = self.url { positions[previous] = playhead.time }
        let item = AVPlayerItem(url: url)
        // Keeps music in tune at other speeds.
        item.audioTimePitchAlgorithm = .spectral
        itemStatus = item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                switch status {
                case .readyToPlay: self?.publishNowPlaying()
                case .failed: self?.fail(url)
                default: break
                }
            }
        player.replaceCurrentItem(with: item)
        pendingSeek = 0
        self.url = url
        self.title = title
        let start = positions.removeValue(forKey: url) ?? 0
        playhead.time = 0
        if start > 0 { seek(url, to: start) }
    }

    private func play() {
        otherPlayer?.pause()
        player.defaultRate = speed
        player.play()
        isPlaying = true
        takeMediaKeys()
        publishNowPlaying()
    }

    private func pause() {
        player.pause()
        isPlaying = false
        publishNowPlaying()
    }

    private func advance(to time: CMTime) {
        guard url != nil, isPlaying, pendingSeek == 0, time.isNumeric else { return }
        playhead.time = max(0, time.seconds)
    }

    private func followPlayer() {
        guard isPlaying, player.timeControlStatus == .paused else { return }
        isPlaying = false
        publishNowPlaying()
    }

    private func finish(_ item: AVPlayerItem?) {
        guard let url, item === player.currentItem else { return }
        pause()
        releaseMediaKeys()
        seek(url, to: 0)
    }

    private func giveWay(to other: AVPlayer?) {
        guard let other, other !== player, other.rate > 0 else { return }
        otherPlayer = other
        guard url != nil else { return }
        pause()
        releaseMediaKeys()
    }

    private func fail(_ url: URL) {
        unplayable.insert(url)
        if url == self.url { stop() }
    }

    // MARK: - Media keys

    private func takeMediaKeys() {
        mediaKeys.take { [weak self] press in
            guard let self, let url = self.url else { return }
            switch press {
            case .toggle: self.isPlaying ? self.pause() : self.play()
            case .play: self.play()
            case .pause: self.pause()
            case .move(let time): self.seek(url, to: time)
            }
        }
        if !hasMediaKeys { hasMediaKeys = true }
    }

    private func releaseMediaKeys() {
        mediaKeys.release()
        if hasMediaKeys { hasMediaKeys = false }
    }

    private func publishNowPlaying() {
        let duration = player.currentItem?.duration
        mediaKeys.show(MediaKeys.NowPlaying(
            title: title ?? "Audio", time: playhead.time, duration: duration.flatMap { $0.isNumeric ? $0.seconds : nil },
            speed: isPlaying ? speed : 0
        ))
    }
}
