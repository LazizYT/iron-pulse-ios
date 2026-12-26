import SwiftUI
import UniformTypeIdentifiers

struct MusicView: View {
    let store: IronStore
    let audioManager: WorkoutAudioManager
    let onOpenSettings: () -> Void

    @State private var showFilePicker = false
    @State private var searchQuery = ""
    @State private var selectedFilter: MusicFilter = .all

    private var lang: AppLanguage { store.lang }

    private var filteredTracks: [TrackItem] {
        var list = store.snapshot.tracks
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter {
                $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q)
            }
        }
        switch selectedFilter {
        case .all:
            return list
        case .favorites:
            return list.filter(\.favorite)
        case .recent:
            return list.sorted { ($0.lastPlayedAtMs ?? $0.addedAtMs) > ($1.lastPlayedAtMs ?? $1.addedAtMs) }
        case .alpha:
            return list.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    IronBrandHeader(
                        subtitle: IronL10n.t("music_subtitle", lang),
                        title: IronL10n.t("music_title", lang),
                        actionLabel: IronL10n.t("files_btn", lang),
                        actionSymbol: "plus",
                        onAction: { showFilePicker = true },
                        onSettings: onOpenSettings
                    )

                    // Full active player card (only when a track is selected)
                    if let current = audioManager.currentTrack {
                        playerCard(current)
                    }

                    // Search + 4 filters + Scroll to Current
                    if !store.snapshot.tracks.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(IronColors.textMuted)
                            TextField(IronL10n.t("search_music", lang), text: $searchQuery)
                                .font(.system(size: 14))
                                .foregroundStyle(IronColors.textPrimary)
                            if !searchQuery.isEmpty {
                                Button {
                                    searchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(IronColors.textMuted)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .background(IronColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(IronColors.divider.opacity(0.7), lineWidth: 1)
                        )

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(MusicFilter.allCases) { f in
                                    IronFilterChip(
                                        title: IronL10n.musicFilterLabel(f, lang),
                                        isSelected: selectedFilter == f
                                    ) {
                                        selectedFilter = f
                                    }
                                }

                                if let activeId = audioManager.currentTrackId,
                                   filteredTracks.contains(where: { $0.id == activeId }) {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.35)) {
                                            proxy.scrollTo(activeId, anchor: .center)
                                        }
                                    } label: {
                                        Label(IronL10n.t("scroll_to_current", lang), systemImage: "scope")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(IronColors.lime)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(IronColors.surface, in: Capsule())
                                            .overlay(Capsule().strokeBorder(IronColors.lime.opacity(0.45), lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    // Track list or clean empty state
                    if store.snapshot.tracks.isEmpty {
                        IronCard {
                            VStack(spacing: 14) {
                                Image(systemName: "music.note.list")
                                    .font(.system(size: 36))
                                    .foregroundStyle(IronColors.lime)
                                Text(IronL10n.t("empty_music_title", lang))
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(IronColors.textPrimary)
                                Button {
                                    showFilePicker = true
                                } label: {
                                    Label(IronL10n.t("pick_audio_files", lang), systemImage: "plus")
                                        .font(.system(size: 14, weight: .heavy))
                                        .foregroundStyle(IronColors.limeButtonFg)
                                        .padding(.horizontal, 20)
                                        .frame(height: 46)
                                        .background(IronColors.limeButtonBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                        }
                    } else if filteredTracks.isEmpty {
                        IronCard {
                            Text("Ничего не найдено по выбранному фильтру.")
                                .font(.system(size: 14))
                                .foregroundStyle(IronColors.textSecondary)
                        }
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(filteredTracks) { track in
                                trackRow(track)
                                    .id(track.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
            .background(IronColors.bg)
        }
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                _ = store.importAudioFiles(urls: urls)
            }
        }
    }

    private func playerCard(_ track: TrackItem) -> some View {
        let accent = IronColors.trackPalette[abs(track.colorIndex) % IronColors.trackPalette.count]
        let isFav = store.snapshot.tracks.first(where: { $0.id == track.id })?.favorite ?? track.favorite
        return IronCard {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent)
                    .frame(width: 52, height: 52)
                    .overlay(
                        Image(systemName: audioManager.isPlaying ? "waveform" : "music.note")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(IronColors.limeButtonFg)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(IronColors.textPrimary)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.system(size: 13))
                        .foregroundStyle(IronColors.textSecondary)
                        .lineLimit(1)
                }
                Spacer()

                Button {
                    store.toggleTrackFavorite(id: track.id)
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.system(size: 18))
                        .foregroundStyle(isFav ? IronColors.lime : IronColors.textSecondary)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
            }

            if let err = audioManager.errorMessage {
                Text(err)
                    .font(.system(size: 12))
                    .foregroundStyle(IronColors.danger)
                    .padding(.top, 8)
            }

            Slider(
                value: Binding(
                    get: { audioManager.positionSec },
                    set: { audioManager.seek(to: $0) }
                ),
                in: 0...max(1, audioManager.durationSec)
            )
            .tint(IronColors.lime)
            .padding(.top, 10)

            HStack {
                Text(IronFormatters.durationMmSs(Int(audioManager.positionSec)))
                Spacer()
                Text(IronFormatters.durationMmSs(Int(audioManager.durationSec)))
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(IronColors.textSecondary)

            HStack {
                Button {
                    audioManager.shuffleEnabled.toggle()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(audioManager.shuffleEnabled ? IronColors.lime : IronColors.textSecondary)
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    audioManager.playPrevious(queue: filteredTracks)
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(IronColors.textPrimary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)

                Button {
                    audioManager.togglePlayPause()
                } label: {
                    Image(systemName: audioManager.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(IronColors.limeButtonFg)
                        .frame(width: 56, height: 56)
                        .background(IronColors.limeButtonBg, in: Circle())
                }
                .buttonStyle(.plain)

                Button {
                    audioManager.playNext(queue: filteredTracks)
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(IronColors.textPrimary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    audioManager.cycleRepeatMode()
                } label: {
                    Image(systemName: audioManager.repeatMode == .one ? "repeat.1" : "repeat")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(audioManager.repeatMode == .off ? IronColors.textSecondary : IronColors.lime)
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 6)
        }
    }

    private func trackRow(_ track: TrackItem) -> some View {
        let isActive = audioManager.currentTrackId == track.id
        let accent = IronColors.trackPalette[abs(track.colorIndex) % IronColors.trackPalette.count]
        return HStack(spacing: 12) {
            Button {
                audioManager.playTrack(track, queue: filteredTracks)
            } label: {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(accent)
                        .frame(width: 42, height: 42)
                        .overlay(
                            Image(systemName: isActive && audioManager.isPlaying ? "waveform" : "music.note")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(IronColors.limeButtonFg)
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(isActive ? IronColors.lime : IronColors.textPrimary)
                            .lineLimit(1)
                        Text("\(track.artist) · \(track.durationSec > 0 ? IronFormatters.durationMmSs(track.durationSec) : "--:--")")
                            .font(.system(size: 12))
                            .foregroundStyle(IronColors.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                }
            }
            .buttonStyle(.plain)

            Button {
                store.toggleTrackFavorite(id: track.id)
            } label: {
                Image(systemName: track.favorite ? "heart.fill" : "heart")
                    .font(.system(size: 15))
                    .foregroundStyle(track.favorite ? IronColors.lime : IronColors.textMuted)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)

            Button {
                audioManager.stopIfPlaying(trackId: track.id)
                store.deleteTrack(track)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 14))
                    .foregroundStyle(IronColors.textMuted)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isActive ? IronColors.limeBg.opacity(0.65) : IronColors.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isActive ? IronColors.lime.opacity(0.45) : IronColors.divider.opacity(0.65), lineWidth: 1)
        )
    }
}
