import SwiftUI

/// Liked songs, playlists and play history, saved as JSON in Application Support.
@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var liked: [Track] = []
    @Published private(set) var playlists: [Playlist] = []
    @Published private(set) var recent: [Track] = []

    /// Drives the single "New Playlist" alert hosted in RootView.
    @Published var showNewPlaylistPrompt = false
    private var pendingTrack: Track?

    private struct Snapshot: Codable {
        var liked: [Track]
        var playlists: [Playlist]
        var recent: [Track]
    }

    private let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("library.json")
        if let data = try? Data(contentsOf: fileURL),
           let snap = try? JSONDecoder().decode(Snapshot.self, from: data) {
            liked = snap.liked
            playlists = snap.playlists
            recent = snap.recent
        }
    }

    private func save() {
        let snap = Snapshot(liked: liked, playlists: playlists, recent: recent)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: Likes

    func isLiked(_ track: Track) -> Bool {
        liked.contains { $0.id == track.id }
    }

    func toggleLike(_ track: Track) {
        if let i = liked.firstIndex(where: { $0.id == track.id }) {
            liked.remove(at: i)
        } else {
            liked.insert(track.slim, at: 0)
        }
        save()
    }

    func unlike(at offsets: IndexSet) {
        liked.remove(atOffsets: offsets)
        save()
    }

    // MARK: Recents

    func addRecent(_ track: Track) {
        recent.removeAll { $0.id == track.id }
        recent.insert(track.slim, at: 0)
        if recent.count > 30 { recent.removeLast(recent.count - 30) }
        save()
    }

    // MARK: Playlists

    func requestNewPlaylist(adding track: Track?) {
        pendingTrack = track
        showNewPlaylistPrompt = true
    }

    func confirmNewPlaylist(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        defer { pendingTrack = nil }
        guard !trimmed.isEmpty else { return }
        let first = pendingTrack.map { [$0.slim] } ?? []
        playlists.append(Playlist(name: trimmed, tracks: first))
        save()
    }

    func add(_ track: Track, to playlistID: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        if !playlists[i].tracks.contains(where: { $0.id == track.id }) {
            playlists[i].tracks.append(track.slim)
            save()
        }
    }

    func removeTracks(at offsets: IndexSet, from playlistID: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        playlists[i].tracks.remove(atOffsets: offsets)
        save()
    }

    func moveTracks(_ source: IndexSet, to destination: Int, in playlistID: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        playlists[i].tracks.move(fromOffsets: source, toOffset: destination)
        save()
    }

    func deletePlaylists(at offsets: IndexSet) {
        playlists.remove(atOffsets: offsets)
        save()
    }
}
