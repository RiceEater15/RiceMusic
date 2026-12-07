import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var library: LibraryStore

    @State private var sections: [HomeSection] = []
    @State private var state: LoadState = .loading

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour >= 5 && hour < 12 { return "Good morning" }
        if hour >= 12 && hour < 18 { return "Good afternoon" }
        return "Good evening"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if !library.recent.isEmpty {
                        shelf("Recently played", library.recent)
                    }
                    ForEach(sections) { section in
                        shelf(section.title, section.tracks)
                    }
                    statusView
                }
                .padding(.vertical)
            }
            .background(Theme.bg)
            .navigationTitle(greeting)
            .miniPlayerInset()
            .task { await load() }
            .refreshable { await load() }
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch state {
        case .loading where sections.isEmpty:
            ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
        case .failed(let message) where sections.isEmpty:
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text("Can't reach the server")
                    .font(.headline)
                Text("\(message)\nIs the backend running? You can change the address in Library > Settings.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Try again") { Task { await load() } }
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 32)
            .padding(.top, 40)
        default:
            EmptyView()
        }
    }

    private func shelf(_ title: String, _ tracks: [Track]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.bold())
                .padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(tracks.enumerated()), id: \.offset) { i, track in
                        Button {
                            player.play(tracks, startAt: i)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkView(urlString: track.artwork, seed: track.id, corner: 10)
                                    .frame(width: 140, height: 140)
                                Text(track.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 140, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func load() async {
        if sections.isEmpty { state = .loading }
        do {
            sections = try await API.home()
            state = .idle
        } catch {
            if Task.isCancelled { return }
            state = .failed(error.localizedDescription)
        }
    }
}
