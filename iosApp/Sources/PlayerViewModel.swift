import AVFoundation
import MediaPlayer
import MusicCore
import SwiftUI

final class PlayerViewModel: NSObject, ObservableObject {
    @Published var results: [IosTrack] = []
    @Published var query: String = ""
    @Published var currentTitle: String = ""
    @Published var isPlaying: Bool = false

    private let core = MusicCore()
    private var player: AVPlayer?
    private var itemObserver: NSKeyValueObservation?
    private var currentTrack: IosTrack?
    private var retryCount = 0

    override init() {
        super.init()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        setupRemoteCommands()
    }

    func search() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        core.search(query: q) { [weak self] tracks in
            DispatchQueue.main.async {
                self?.results = tracks
            }
        }
    }

    func play(_ track: IosTrack) {
        currentTrack = track
        retryCount = 0
        extractAndPlay(track)
    }

    func togglePlay() {
        guard let player else { return }
        if player.rate > 0 {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    private func extractAndPlay(_ track: IosTrack) {
        core.stream(trackId: track.id) { [weak self] stream in
            guard let self, let stream, let url = URL(string: stream.audioUrl) else {
                DispatchQueue.main.async {
                    self?.currentTitle = "Stream unavailable"
                }
                return
            }
            DispatchQueue.main.async {
                self?.startPlayback(url: url, headers: stream.headers, track: track, stream: stream)
            }
        }
    }

    private func startPlayback(url: URL, headers: [String: String], track: IosTrack, stream: IosStream) {
        let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let item = AVPlayerItem(asset: asset)
        itemObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard let self, item.status == .failed else { return }
            // Signed URLs expire; re-extract once instead of giving up.
            guard self.retryCount < 1, let track = self.currentTrack else { return }
            self.retryCount += 1
            self.extractAndPlay(track)
        }
        player = AVPlayer(playerItem: item)
        player?.play()
        isPlaying = true
        currentTitle = "\(track.title) — \(track.artist)"
        updateNowPlaying(track: track, duration: stream.expiresAtEpochMs)
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            self?.togglePlay()
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.togglePlay()
            return .success
        }
    }

    private func updateNowPlaying(track: IosTrack, duration: Int64?) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
        ]
        if let durationSeconds = track.durationSeconds {
            info[MPMediaItemPropertyPlaybackDuration] = durationSeconds
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
