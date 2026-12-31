import AppKit
import AVFoundation
import AVKit
import SwiftUI

extension ContentPartView {
    @ViewBuilder
    func renderedVideo(_ video: VideoContent) -> some View {
        if let fileURL = video.url, fileURL.isFileURL {
            VideoPlayerView(url: fileURL)
                .frame(maxWidth: 560, minHeight: 220, maxHeight: 360)
                .clipShape(RoundedRectangle(cornerRadius: JinRadius.small, style: .continuous))
        } else if let url = video.url {
            VideoPlayerView(url: url)
                .frame(maxWidth: 560, minHeight: 220, maxHeight: 360)
                .clipShape(RoundedRectangle(cornerRadius: JinRadius.small, style: .continuous))
        } else if let data = video.data {
            Label("Video data (\(data.count) bytes)", systemImage: "video")
                .padding(JinSpacing.small)
                .jinSurface(.neutral, cornerRadius: JinRadius.small)
        } else {
            Label("Video", systemImage: "video")
                .padding(JinSpacing.small)
                .jinSurface(.neutral, cornerRadius: JinRadius.small)
        }
    }
}

/// An `AVPlayerView` with a right-click menu for its file.
private final class JinAVPlayerView: AVPlayerView {
    let fileMenu = MediaFileMenu()

    override func menu(for event: NSEvent) -> NSMenu? {
        fileMenu.makeMenu()
    }
}

private struct VideoPlayerView: NSViewRepresentable {
    let url: URL

    @ObservedObject private var clips = AudioClipPlayer.shared

    func makeNSView(context: Context) -> AVPlayerView {
        let view = JinAVPlayerView()
        view.player = AVPlayer(url: url)
        view.controlsStyle = .inline
        view.showsFullScreenToggleButton = true
        view.fileMenu.file = MediaFile(url: url, title: "Video")
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        if (view.player?.currentItem?.asset as? AVURLAsset)?.url != url {
            view.player = AVPlayer(url: url)
            (view as? JinAVPlayerView)?.fileMenu.file = MediaFile(url: url, title: "Video")
        }
        // macOS sends the play key to everyone who listens for it, which would start a video along with a song.
        view.updatesNowPlayingInfoCenter = !clips.hasMediaKeys
    }
}
