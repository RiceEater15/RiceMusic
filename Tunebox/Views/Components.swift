import SwiftUI

// MARK: - Artwork

/// Remote artwork with a colorful placeholder (derived from the track id) underneath,
/// so tracks without artwork, or still loading, still look intentional.
struct ArtworkView: View {
    let urlString: String?
    let seed: String
    var corner: CGFloat = 8

    var body: some View {
        let hue = Double(stableHash(seed) % 360) / 360.0
        LinearGradient(
            colors: [
                Color(hue: hue, saturation: 0.55, brightness: 0.78),
                Color(hue: (hue + 0.08).truncatingRemainder(dividingBy: 1), saturation: 0.7, brightness: 0.35),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay {
            Image(systemName: "music.note")
                .font(.system(size: 22))
                .foregroundStyle(.white.opacity(0.7))
        }
        .overlay {
            if let s = urlString, let url = URL(string: s) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color.clear
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

// MARK: - Track row

struct TrackRow: View {
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var library: LibraryStore

    let track: Track
    let onPlay: () -> Void

    var body: some View {
        let isCurrent = player.current?.id == track.id
        let liked = library.isLiked(track)

        HStack(spacing: 8) {
            Button(action: onPlay) {
                HStack(spacing: 12) {
                    ArtworkView(urlString: track.artwork, seed: track.id)
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.body)
                            .lineLimit(1)
                            .foregroundStyle(isCurrent ? Theme.accent : Color.primary)
                        HStack(spacing: 4) {
                            if isCurrent && player.isPlaying {
                                Image(systemName: "waveform")
                                    .font(.caption2)
                                    .foregroundStyle(Theme.accent)
                            }
                            Text(track.artist)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button { player.playNext(track) } label: {
                    Label("Play Next", systemImage: "text.insert")
                }
                Button { player.addToQueue(track) } label: {
                    Label("Add to Queue", systemImage: "text.append")
                }
                Button { library.toggleLike(track) } label: {
                    Label(liked ? "Remove from Liked Songs" : "Add to Liked Songs",
                          systemImage: liked ? "heart.slash" : "heart")
                }
                Menu {
                    ForEach(library.playlists) { playlist in
                        Button(playlist.name) { library.add(track, to: playlist.id) }
                    }
                    Button { library.requestNewPlaylist(adding: track) } label: {
                        Label("New Playlist…", systemImage: "plus")
                    }
                } label: {
                    Label("Add to Playlist", systemImage: "plus.square.on.square")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
        }
    }
}

// MARK: - Generic track list screen (Liked, Recent, Playlist)

struct TrackListScreen: View {
    @EnvironmentObject private var player: PlayerManager

    let title: String
    let tracks: [Track]
    var emptyText = "Nothing here yet"
    var onDelete: ((IndexSet) -> Void)? = nil
    var onMove: ((IndexSet, Int) -> Void)? = nil

    var body: some View {
        List {
            if !tracks.isEmpty {
                HStack(spacing: 12) {
                    Button {
                        player.play(tracks, startAt: 0, shuffle: false)
                    } label: {
                        Label("Play", systemImage: "play.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        player.play(tracks, startAt: Int.random(in: 0..<tracks.count), shuffle: true)
                    } label: {
                        Label("Shuffle", systemImage: "shuffle").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }

            ForEach(Array(tracks.enumerated()), id: \.offset) { i, track in
                TrackRow(track: track) { player.play(tracks, startAt: i) }
                    .listRowBackground(Color.clear)
            }
            .onDelete(perform: onDelete)
            .onMove(perform: onMove)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .overlay {
            if tracks.isEmpty {
                Text(emptyText).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if onMove != nil { EditButton() }
        }
        .miniPlayerInset()
    }
}

// MARK: - Mini player

struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        if let track = player.current {
            let liked = library.isLiked(track)
            let progress = player.duration > 0 ? min(1, player.currentTime / player.duration) : 0

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ArtworkView(urlString: track.artwork, seed: track.id, corner: 6)
                        .frame(width: 42, height: 42)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(track.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text(player.errorMessage ?? track.artist)
                            .font(.caption)
                            .foregroundStyle(player.errorMessage == nil ? Color.secondary : Theme.accent)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)

                    Button { library.toggleLike(track) } label: {
                        Image(systemName: liked ? "heart.fill" : "heart")
                            .foregroundStyle(liked ? Theme.accent : Color.primary)
                            .frame(width: 36, height: 36)
                    }
                    Button { player.togglePlay() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                            .frame(width: 36, height: 36)
                    }
                    Button { player.next() } label: {
                        Image(systemName: "forward.fill")
                            .frame(width: 36, height: 36)
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)

                GeometryReader { geo in
                    Rectangle()
                        .fill(Theme.accent)
                        .frame(width: geo.size.width * progress)
                }
                .frame(height: 2)
            }
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, 8)
            .padding(.bottom, 6)
            .contentShape(Rectangle())
            .onTapGesture { player.showFullPlayer = true }
        }
    }
}

/// Pins the mini player above the tab bar and keeps scroll content from hiding behind it.
struct MiniPlayerInset: ViewModifier {
    @EnvironmentObject private var player: PlayerManager

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if player.current != nil {
                MiniPlayerView()
            }
        }
    }
}

extension View {
    func miniPlayerInset() -> some View {
        modifier(MiniPlayerInset())
    }
}
