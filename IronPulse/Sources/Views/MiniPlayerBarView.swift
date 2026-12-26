import SwiftUI

struct MiniPlayerBarView: View {
    let audioManager: WorkoutAudioManager
    let tracks: [TrackItem]
    let onOpenMusic: () -> Void

    private var progress: Double {
        guard audioManager.durationSec > 0 else { return 0 }
        return min(1.0, max(0, audioManager.positionSec / audioManager.durationSec))
    }

    var body: some View {
        if let track = audioManager.currentTrack {
            let accent = IronColors.trackPalette[abs(track.colorIndex) % IronColors.trackPalette.count]
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Button(action: onOpenMusic) {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(accent)
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Image(systemName: audioManager.isPlaying ? "waveform" : "music.note")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(IronColors.limeButtonFg)
                                )

                            VStack(alignment: .leading, spacing: 1) {
                                Text(track.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(IronColors.textPrimary)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.system(size: 11))
                                    .foregroundStyle(IronColors.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(.plain)

                    Button {
                        audioManager.playPrevious(queue: tracks)
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(IronColors.textPrimary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)

                    Button {
                        audioManager.togglePlayPause()
                    } label: {
                        Image(systemName: audioManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(IronColors.limeButtonFg)
                            .frame(width: 32, height: 32)
                            .background(IronColors.limeButtonBg, in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        audioManager.playNext(queue: tracks)
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(IronColors.textPrimary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)

                    Button {
                        audioManager.stopAndDismissMiniPlayer()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(IronColors.textSecondary)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(IronColors.divider)
                        Rectangle()
                            .fill(IronColors.limeButtonBg)
                            .frame(width: geo.size.width * progress)
                    }
                }
                .frame(height: 2.5)
            }
            .background(IronColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(IronColors.divider, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 12, x: 0, y: 4)
        }
    }
}
