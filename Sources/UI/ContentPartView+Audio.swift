import SwiftUI

extension ContentPartView {
    @ViewBuilder
    func renderedAudio(_ audio: AudioContent) -> some View {
        if let url = audio.url {
            MediaPlayerView(url: url, showsFullScreenButton: false)
                .frame(maxWidth: 420)
                // Just the player's controls. A recording has no picture to show above them.
                .frame(height: 48)
                .clipShape(RoundedRectangle(cornerRadius: JinRadius.medium, style: .continuous))
        } else {
            Label("Audio", systemImage: "waveform")
                .padding(JinSpacing.small)
                .jinSurface(.neutral, cornerRadius: JinRadius.small)
        }
    }
}
