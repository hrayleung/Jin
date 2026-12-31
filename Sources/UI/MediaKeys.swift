import Foundation
import MediaPlayer

/// The keyboard's play key and Control Center.
///
/// macOS sends them to whatever played last and still listens. Something that has ended must therefore stop listening,
/// or it keeps them from the user's music app.
@MainActor
final class MediaKeys {
    enum Press {
        case toggle
        case play
        case pause
        case move(to: TimeInterval)
    }

    struct NowPlaying {
        let title: String
        let time: TimeInterval
        let duration: TimeInterval?
        /// 0 while it is paused.
        let speed: Float
    }

    private(set) var isHeld = false
    /// Off in tests, which would take the keys from whoever runs them.
    private let isConnected: Bool
    private var targets: [(command: MPRemoteCommand, target: Any)] = []

    init(isConnected: Bool = true) {
        self.isConnected = isConnected
    }

    func take(onPress: @escaping @MainActor (Press) -> Void) {
        guard !isHeld else { return }
        isHeld = true
        guard isConnected else { return }
        let commands = MPRemoteCommandCenter.shared()
        let presses: [(MPRemoteCommand, @Sendable (MPRemoteCommandEvent) -> Press?)] = [
            (commands.togglePlayPauseCommand, { _ in .toggle }),
            (commands.playCommand, { _ in .play }),
            (commands.pauseCommand, { _ in .pause }),
            (commands.changePlaybackPositionCommand, { ($0 as? MPChangePlaybackPositionCommandEvent).map { .move(to: $0.positionTime) } }),
        ]
        targets = presses.map { command, press in
            (command, command.addTarget { [weak self] event in
                guard let press = press(event) else { return .commandFailed }
                Task { @MainActor [weak self] in
                    if self?.isHeld == true { onPress(press) }
                }
                return .success
            })
        }
    }

    func show(_ nowPlaying: NowPlaying) {
        guard isHeld, isConnected else { return }
        let center = MPNowPlayingInfoCenter.default()
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: nowPlaying.title,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: nowPlaying.time,
            MPNowPlayingInfoPropertyPlaybackRate: nowPlaying.speed,
        ]
        info[MPMediaItemPropertyPlaybackDuration] = nowPlaying.duration
        center.nowPlayingInfo = info
        center.playbackState = nowPlaying.speed > 0 ? .playing : .paused
    }

    func release() {
        guard isHeld else { return }
        isHeld = false
        guard isConnected else { return }
        targets.forEach { $0.command.removeTarget($0.target) }
        targets = []
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = nil
        center.playbackState = .stopped
    }
}
