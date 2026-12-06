import MusicCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var player: PlayerViewModel
    @State private var searchText: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List(player.results, id: \.id) { track in
                    Button {
                        player.play(track)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(track.title)
                                    .font(.headline)
                                    .lineLimit(1)

                                Text(track.artist)
                                    .font(.subheadline)
                                    .lineLimit(1)
                            }

                            Spacer()

                            if let duration = track.durationSeconds {
                                Text(format(duration: duration.int64Value))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !player.currentTitle.isEmpty {
                    HStack {
                        Text(player.currentTitle)
                            .lineLimit(1)

                        Spacer()

                        Button(player.isPlaying ? "Pause" : "Play") {
                            player.togglePlay()
                        }
                    }
                    .padding()
                    .background(.bar)
                }
            }
            .navigationTitle("MusicApp")
            .searchable(text: $searchText, prompt: "Search music")
            .onSubmit(of: .search) {
                player.query = searchText
                player.search()
            }
        }
    }

    private func format(duration: Int64) -> String {
        let minutes = duration / 60
        let seconds = duration % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
