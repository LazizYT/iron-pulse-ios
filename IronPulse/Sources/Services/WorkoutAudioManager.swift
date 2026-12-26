import AVFoundation
import Foundation
import MediaPlayer
import Observation
import UIKit

@Observable
final class WorkoutAudioManager: NSObject, AVAudioPlayerDelegate {
    var currentTrackId: String?
    var currentTrack: TrackItem?
    var isPlaying: Bool = false
    var positionSec: Double = 0
    var durationSec: Double = 0
    var shuffleEnabled: Bool = false
    var repeatMode: MusicRepeatMode = .all
    var isMiniPlayerDismissed: Bool = false
    var errorMessage: String?

    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var currentQueue: [TrackItem] = []
    private var urlResolver: ((TrackItem) -> URL?)?
    private var onTrackStarted: ((TrackItem) -> Void)?
    private var onPlaybackStateChange: ((TrackItem?, Bool) -> Void)?
    private var remoteCommandsConfigured = false
    private var artworkCache: [Int: MPMediaItemArtwork] = [:]

    func configure(
        urlResolver: @escaping (TrackItem) -> URL?,
        onTrackStarted: @escaping (TrackItem) -> Void,
        onPlaybackStateChange: @escaping (TrackItem?, Bool) -> Void
    ) {
        self.urlResolver = urlResolver
        self.onTrackStarted = onTrackStarted
        self.onPlaybackStateChange = onPlaybackStateChange
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Audio session fallback
        }
        setupRemoteCommandsIfNeeded()
    }

    private func setupRemoteCommandsIfNeeded() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if !self.isPlaying { self.togglePlayPause() }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if self.isPlaying { self.togglePlayPause() }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.togglePlayPause()
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.playNext(queue: self.currentQueue)
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.playPrevious(queue: self.currentQueue)
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self,
                  let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            self.seek(to: posEvent.positionTime)
            return .success
        }
    }

    func playTrack(_ track: TrackItem, queue: [TrackItem]) {
        currentQueue = queue
        isMiniPlayerDismissed = false
        if currentTrackId == track.id, player != nil {
            togglePlayPause()
            return
        }

        stopPlayer()
        guard let url = urlResolver?(track) else {
            currentTrackId = track.id
            currentTrack = track
            errorMessage = "Аудиофайл не найден"
            onPlaybackStateChange?(track, false)
            return
        }

        do {
            try AVAudioSession.sharedInstance().setActive(true)
            let p = try AVAudioPlayer(contentsOf: url)
            p.delegate = self
            p.prepareToPlay()
            p.play()
            player = p
            currentTrackId = track.id
            currentTrack = track
            isPlaying = true
            positionSec = 0
            durationSec = max(p.duration, Double(track.durationSec))
            errorMessage = nil
            startTicker()
            onTrackStarted?(track)
            onPlaybackStateChange?(track, true)
            updateNowPlayingInfo()
        } catch {
            currentTrackId = track.id
            currentTrack = track
            isPlaying = false
            errorMessage = "Ошибка воспроизведения трека"
            onPlaybackStateChange?(track, false)
        }
    }

    func togglePlayPause() {
        guard let p = player else {
            if let track = currentTrack {
                playTrack(track, queue: currentQueue)
            }
            return
        }
        if p.isPlaying {
            p.pause()
            isPlaying = false
            stopTicker()
        } else {
            p.play()
            isPlaying = true
            isMiniPlayerDismissed = false
            startTicker()
        }
        onPlaybackStateChange?(currentTrack, isPlaying)
        updateNowPlayingInfo()
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func seek(to seconds: Double) {
        guard let p = player else { return }
        let clamped = min(max(0, seconds), max(1, p.duration))
        p.currentTime = clamped
        positionSec = clamped
        updateNowPlayingInfo()
    }

    func playNext(queue: [TrackItem]) {
        let list = queue.isEmpty ? currentQueue : queue
        guard !list.isEmpty else { return }

        if shuffleEnabled && list.count > 1 {
            let candidates = list.filter { $0.id != currentTrackId }
            if let picked = candidates.randomElement() {
                playTrack(picked, queue: list)
                return
            }
        }

        if let idx = list.firstIndex(where: { $0.id == currentTrackId }) {
            if idx + 1 < list.count {
                playTrack(list[idx + 1], queue: list)
            } else if repeatMode == .all || !isPlaying {
                playTrack(list[0], queue: list)
            }
        } else {
            playTrack(list[0], queue: list)
        }
    }

    func playPrevious(queue: [TrackItem]) {
        let list = queue.isEmpty ? currentQueue : queue
        guard !list.isEmpty else { return }
        if positionSec > 3.0 {
            seek(to: 0)
            return
        }
        if let idx = list.firstIndex(where: { $0.id == currentTrackId }), idx > 0 {
            playTrack(list[idx - 1], queue: list)
        } else {
            playTrack(list[list.count - 1], queue: list)
        }
    }

    func stopAndDismissMiniPlayer() {
        stopPlayer()
        isMiniPlayerDismissed = true
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        onPlaybackStateChange?(currentTrack, false)
    }

    func stopIfPlaying(trackId: String) {
        if currentTrackId == trackId {
            stopPlayer()
            currentTrackId = nil
            currentTrack = nil
            positionSec = 0
            durationSec = 0
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            onPlaybackStateChange?(nil, false)
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.repeatMode == .one, let track = self.currentTrack {
                player.currentTime = 0
                player.play()
                self.positionSec = 0
                self.isPlaying = true
                self.onTrackStarted?(track)
                self.updateNowPlayingInfo()
                return
            }
            if self.repeatMode == .off,
               let idx = self.currentQueue.firstIndex(where: { $0.id == self.currentTrackId }),
               idx + 1 >= self.currentQueue.count,
               !self.shuffleEnabled {
                self.isPlaying = false
                self.positionSec = self.durationSec
                self.stopTicker()
                self.updateNowPlayingInfo()
                self.onPlaybackStateChange?(self.currentTrack, false)
                return
            }
            self.playNext(queue: self.currentQueue)
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyPlaybackDuration: max(1, durationSec),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: positionSec,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        info[MPMediaItemPropertyArtwork] = cachedArtwork(colorIndex: track.colorIndex)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func cachedArtwork(colorIndex: Int) -> MPMediaItemArtwork {
        let idx = abs(colorIndex) % IronColors.trackUIColorPalette.count
        if let cached = artworkCache[idx] { return cached }
        let color = IronColors.trackUIColorPalette[idx]
        let artwork = MPMediaItemArtwork(boundsSize: CGSize(width: 512, height: 512)) { size in
            UIGraphicsImageRenderer(size: size).image { ctx in
                UIColor(red: 0x0A / 255.0, green: 0x0B / 255.0, blue: 0x0D / 255.0, alpha: 1).setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                let badge = CGRect(x: 96, y: 96, width: size.width - 192, height: size.height - 192)
                let path = UIBezierPath(roundedRect: badge, cornerRadius: 72)
                color.setFill()
                path.fill()
                let symbolConfig = UIImage.SymbolConfiguration(pointSize: 140, weight: .bold)
                if let img = UIImage(systemName: "music.note", withConfiguration: symbolConfig)?
                    .withTintColor(.black, renderingMode: .alwaysOriginal) {
                    let pt = CGPoint(
                        x: (size.width - img.size.width) / 2,
                        y: (size.height - img.size.height) / 2
                    )
                    img.draw(at: pt)
                }
            }
        }
        artworkCache[idx] = artwork
        return artwork
    }

    private func startTicker() {
        stopTicker()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self, let p = self.player, p.isPlaying else { return }
            self.positionSec = p.currentTime
            self.durationSec = max(p.duration, self.durationSec)
        }
    }

    private func stopTicker() {
        timer?.invalidate()
        timer = nil
    }

    private func stopPlayer() {
        stopTicker()
        player?.stop()
        player = nil
        isPlaying = false
    }
}
