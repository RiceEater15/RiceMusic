import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var player: PlayerManager

    @State private var query = ""
    @State private var results: [Track] = []
    @State private var state: LoadState = .idle

    private let genres: [(name: String, term: String)] = [
        ("Pop", "pop hits"), ("Hip-Hop", "hip hop"), ("Rock", "rock"),
        ("Chill", "chill"), ("Jazz", "jazz"), ("Electronic", "electronic"),
        ("Indie", "indie"), ("R&B", "r&b soul"),
    ]

    var body: some View {
        NavigationStack {
            Group {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    browse
                } else {
                    resultsList
                }
            }
            .background(Theme.bg)
            .navigationTitle("Search")
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Songs, artists, albums"
            )
            .autocorrectionDisabled()
            .miniPlayerInset()
            // Re-runs (and cancels the previous run) on every keystroke, which gives us debouncing for free.
            .task(id: query) { await search() }
        }
    }

    private var browse: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Browse")
                    .font(.title3.bold())
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(genres, id: \.name) { genre in
                        Button { query = genre.term } label: {
                            let hue = Double(stableHash(genre.name) % 360) / 360.0
                            Text(genre.name)
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                                .padding(12)
                                .background(
                                    LinearGradient(
                                        colors: [
                                            Color(hue: hue, saturation: 0.6, brightness: 0.7),
                                            Color(hue: hue, saturation: 0.75, brightness: 0.4),
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
    }

    private var resultsList: some View {
        List {
            ForEach(Array(results.enumerated()), id: \.offset) { i, track in
                TrackRow(track: track) { player.play(results, startAt: i) }
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            switch state {
            case .loading where results.isEmpty:
                ProgressView()
            case .failed(let message):
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(32)
            case .idle where results.isEmpty:
                Text("No results for \"\(query)\"")
                    .foregroundStyle(.secondary)
            default:
                EmptyView()
            }
        }
    }

    private func search() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else {
            results = []
            state = .idle
            return
        }
        try? await Task.sleep(nanoseconds: 350_000_000)
        if Task.isCancelled { return }
        state = .loading
        do {
            let found = try await API.search(q)
            if Task.isCancelled { return }
            results = found
            state = .idle
        } catch {
            if Task.isCancelled { return }
            state = .failed(error.localizedDescription)
        }
    }
}
