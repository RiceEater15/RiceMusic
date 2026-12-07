import Foundation

/// Matches the backend's Track shape (see backend/providers/template.js).
struct Track: Codable, Identifiable, Hashable {
    let id: String
    var title: String
    var artist: String
    var album: String?
    var artwork: String?
    var duration: Double?
    var audioUrl: String?

    /// Copy without the audio URL. Stream URLs can expire, so saved tracks
    /// (likes, playlists, recents) re-resolve them from the backend when played.
    var slim: Track {
        var copy = self
        copy.audioUrl = nil
        return copy
    }
}

struct HomeSection: Decodable, Identifiable {
    let title: String
    let tracks: [Track]
    var id: String { title }
}

struct Playlist: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var tracks: [Track] = []
}

// MARK: - API responses

struct SearchResponse: Decodable { let tracks: [Track] }
struct HomeResponse: Decodable { let sections: [HomeSection] }
struct ResolveResponse: Decodable { let audioUrl: String }
struct HealthResponse: Decodable { let ok: Bool; let provider: String }
