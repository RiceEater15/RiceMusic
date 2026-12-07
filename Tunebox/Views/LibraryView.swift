import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        LikedScreen()
                    } label: {
                        row(icon: "heart.fill", tint: Theme.accent, title: "Liked Songs", detail: "\(library.liked.count) songs")
                    }
                    NavigationLink {
                        RecentScreen()
                    } label: {
                        row(icon: "clock.fill", tint: .indigo, title: "Recently Played", detail: "\(library.recent.count) songs")
                    }
                }

                Section("Playlists") {
                    Button {
                        library.requestNewPlaylist(adding: nil)
                    } label: {
                        Label("New Playlist", systemImage: "plus")
                    }

                    ForEach(library.playlists) { playlist in
                        NavigationLink {
                            PlaylistScreen(id: playlist.id)
                        } label: {
                            HStack(spacing: 12) {
                                ArtworkView(urlString: playlist.tracks.first?.artwork, seed: playlist.id.uuidString)
                                    .frame(width: 48, height: 48)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(playlist.name)
                                    Text("\(playlist.tracks.count) songs")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { library.deletePlaylists(at: $0) }
                }

                Section {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Library")
            .miniPlayerInset()
        }
    }

    private func row(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(tint.gradient)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct LikedScreen: View {
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        TrackListScreen(
            title: "Liked Songs",
            tracks: library.liked,
            emptyText: "Tap the heart on a song to save it here",
            onDelete: { library.unlike(at: $0) }
        )
    }
}

struct RecentScreen: View {
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        TrackListScreen(
            title: "Recently Played",
            tracks: library.recent,
            emptyText: "Songs you play show up here"
        )
    }
}

struct PlaylistScreen: View {
    @EnvironmentObject private var library: LibraryStore
    let id: UUID

    var body: some View {
        if let playlist = library.playlists.first(where: { $0.id == id }) {
            TrackListScreen(
                title: playlist.name,
                tracks: playlist.tracks,
                emptyText: "Use \"Add to Playlist\" on any song",
                onDelete: { library.removeTracks(at: $0, from: id) },
                onMove: { library.moveTracks($0, to: $1, in: id) }
            )
        }
    }
}
