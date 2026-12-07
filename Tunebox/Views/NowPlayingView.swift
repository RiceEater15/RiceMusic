import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    /// Non-nil while the user is dragging the slider.
    @State private var scrub: Double?
    @State private var showQueue = false

    var body: some View {
        ZStack {
            background
            if let track = player.current {
                content(track)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showQueue) {
            QueueView()
                .environmentObject(player)
                .presentationDetents([.medium, .large])
        }
        .onChange(of: player.current == nil) { empty in
            if empty { dismiss() }
        }
    }

    // MARK: Background

    private var background: some View {
        ZStack {
            Theme.bg
            if let track = player.current {
                ArtworkView(urlString: track.artwork, seed: track.id, corner: 0)
                    .scaleEffect(2.4)
                    .blur(radius: 70)
                    .opacity(0.55)
            }
            LinearGradient(colors: [.clear, Theme.bg.opacity(0.9)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }

    // MARK: Content

    private func content(_ track: Track) -> some View {
        VStack(spacing: 0) {
            topBar

            Spacer(minLength: 16)

            ArtworkView(urlString: track.artwork, seed: track.id, corner: 14)
                .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                .padding(.horizontal, player.isPlaying ? 28 : 52)
                .animation(.spring(response: 0.45, dampingFraction: 0.75), value: player.isPlaying)

            Spacer(minLength: 16)

            titleRow(track)
            scrubber
            controls
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            Spacer()
            Text("NOW PLAYING")
                .font(.caption.weight(.semibold))
                .tracking(1.5)
                .foregroundStyle(.secondary)
            Spacer()
            Button { showQueue = true } label: {
                Image(systemName: "list.bullet")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
    }

    private func titleRow(_ track: Track) -> some View {
        let liked = library.isLiked(track)
        return VStack(spacing: 4) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title)
                        .font(.title2.bold())
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Button { library.toggleLike(track) } label: {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.title2)
                        .foregroundStyle(liked ? Theme.accent : Color.primary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
            }
            if let error = player.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 28)
    }

    private var scrubber: some View {
        let shown = scrub ?? player.currentTime
        return VStack(spacing: 4) {
            Slider(
                value: Binding(get: { scrub ?? player.currentTime }, set: { scrub = $0 }),
                in: 0...max(player.duration, 1)
            ) { editing in
                if !editing, let target = scrub {
                    player.seek(to: target)
                    scrub = nil
                }
            }
            .tint(.white)

            HStack {
                Text(formatTime(shown))
                Spacer()
                if player.isLoading { ProgressView().scaleEffect(0.7) }
                Spacer()
                Text("-" + formatTime(max(0, player.duration - shown)))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
    }

    private var controls: some View {
        HStack {
            Button { player.toggleShuffle() } label: {
                Image(systemName: "shuffle")
                    .font(.title3)
                    .foregroundStyle(player.shuffle ? Theme.accent : Color.secondary)
            }
            Spacer()
            Button { player.previous() } label: {
                Image(systemName: "backward.fill").font(.title)
            }
            Spacer()
            Button { player.togglePlay() } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 76))
            }
            Spacer()
            Button { player.next() } label: {
                Image(systemName: "forward.fill").font(.title)
            }
            Spacer()
            Button { player.cycleRepeat() } label: {
                Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.title3)
                    .foregroundStyle(player.repeatMode == .off ? Color.secondary : Theme.accent)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 32)
        .padding(.top, 16)
        .padding(.bottom, 28)
    }
}
