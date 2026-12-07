import SwiftUI
import AVFoundation
import MediaPlayer

enum RepeatMode: Int {
    case off, all, one
}

/// Owns the queue and the AVPlayer. Also wires up lock-screen / Control Center controls.
@MainActor
final class PlayerManager: ObservableObject {
    @Published private(set) var queue: [Track] = []
    @Published private(set) var index = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var shuffle = false
    @Published private(set) var repeatMode: RepeatMode = .off
    @Published private(set) var errorMessage: String?
    @Published var showFullPlayer = false

    var current: Track? { queue.indices.contains(index) ? queue[index] : nil }

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var itemObservation: NSKeyValueObservation?
    private var loadTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?
    private var history: [Int] = []
    private weak var library: LibraryStore?

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in self?.tick(time) }
        }

        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let playing = player.timeControlStatus != .paused
            Task { @MainActor in
                self?.isPlaying = playing
                self?.updateNowPlayingPlayback()
            }
        }

        setupRemoteCommands()
    }

    /// Lets the player record plays in "Recently Played".
    func attach(library: LibraryStore) {
        self.library = library
    }

    // MARK: - Controls

    func play(_ tracks: [Track], startAt: Int = 0, shuffle shuffleOn: Bool? = nil) {
        guard !tracks.isEmpty else { return }
        queue = tracks
        history = []
        if let shuffleOn { shuffle = shuffleOn }
        index = min(max(startAt, 0), tracks.count - 1)
        loadCurrent()
    }

    func playNext(_ track: Track) {
        if queue.isEmpty { play([track]) } else { queue.insert(track, at: index + 1) }
    }

    func addToQueue(_ track: Track) {
        if queue.isEmpty { play([track]) } else { queue.append(track) }
    }

    func jump(to i: Int) {
        guard queue.indices.contains(i) else { return }
        history.append(index)
        index = i
        loadCurrent()
    }

    func removeFromQueue(at offsets: IndexSet) {
        let removable = IndexSet(offsets.filter { $0 != index })
        guard !removable.isEmpty else { return }
        let before = removable.filter { $0 < index }.count
        queue.remove(atOffsets: removable)
        index -= before
        history = []
    }

    func togglePlay() {
        guard current != nil else { return }
        if player.timeControlStatus == .paused { resume() } else { pause() }
    }

    func resume() {
        guard current != nil else { return }
        if player.currentItem == nil { loadCurrent() } else { player.play() }
    }

    func pause() {
        player.pause()
    }

    func next(auto: Bool = false) {
        guard !queue.isEmpty else { return }
        if auto && repeatMode == .one {
            player.seek(to: .zero)
            player.play()
            return
        }
        var target: Int?
        if shuffle && queue.count > 1 {
            var n = index
            while n == index { n = Int.random(in: 0..<queue.count) }
            target = n
        } else if index < queue.count - 1 {
            target = index + 1
        } else if repeatMode == .all || !auto {
            target = 0
        }
        guard let target else {
            // End of queue with repeat off.
            player.pause()
            seek(to: 0)
            return
        }
        history.append(index)
        index = target
        loadCurrent()
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if currentTime > 3 || (history.isEmpty && index == 0) {
            seek(to: 0)
            return
        }
        if let last = history.popLast() { index = last } else { index -= 1 }
        loadCurrent()
    }

    func seek(to seconds: Double) {
        let upper = duration > 0 ? duration : seconds
        let t = max(0, min(seconds, upper))
        currentTime = t
        player.seek(
            to: CMTime(seconds: t, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { [weak self] _ in
            Task { @MainActor in self?.updateNowPlayingPlayback() }
        }
    }

    func toggleShuffle() {
        shuffle.toggle()
    }

    func cycleRepeat() {
        repeatMode = RepeatMode(rawValue: (repeatMode.rawValue + 1) % 3) ?? .off
    }

    // MARK: - Loading

    private func loadCurrent() {
        loadTask?.cancel()
        guard let track = current else { return }
        currentTime = 0
        duration = track.duration ?? 0
        errorMessage = nil
        isLoading = true
        library?.addRecent(track)
        updateNowPlayingMetadata(track)

        loadTask = Task { [weak self] in
            do {
                let url = try await API.audioURL(for: track)
                guard !Task.isCancelled, let self else { return }
                self.start(url: url, track: track)
            } catch {
                if Task.isCancelled { return }
                self?.fail("Couldn't play \"\(track.title)\"")
            }
        }
    }

    private func start(url: URL, track: Track) {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        let item = AVPlayerItem(url: url)
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.next(auto: true) }
        }
        itemObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let status = item.status
            Task { @MainActor in
                if status == .failed { self?.fail("Couldn't play \"\(track.title)\"") }
                if status == .readyToPlay { self?.isLoading = false }
            }
        }
        player.replaceCurrentItem(with: item)
        player.play()
    }

    private func fail(_ message: String) {
        isLoading = false
        errorMessage = message
    }

    private func tick(_ time: CMTime) {
        let seconds = time.seconds
        if seconds.isFinite { currentTime = seconds }
        if let d = player.currentItem?.duration.seconds, d.isFinite, d > 0, abs(d - duration) > 0.5 {
            duration = d
            updateNowPlayingPlayback()
        }
    }

    // MARK: - Lock screen / Control Center

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlay() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = event.positionTime
            Task { @MainActor in self?.seek(to: position) }
            return .success
        }
    }

    private func updateNowPlayingMetadata(_ track: Track) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0,
            MPNowPlayingInfoPropertyPlaybackRate: 0.0,
        ]
        if let album = track.album { info[MPMediaItemPropertyAlbumTitle] = album }
        if let d = track.duration { info[MPMediaItemPropertyPlaybackDuration] = d }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        artworkTask?.cancel()
        guard let s = track.artwork, let url = URL(string: s) else { return }
        artworkTask = Task { [weak self] in
            guard let result = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: result.0),
                  !Task.isCancelled,
                  let self,
                  self.current?.id == track.id else { return }
            var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        }
    }

    private func updateNowPlayingPlayback() {
        guard current != nil else { return }
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
