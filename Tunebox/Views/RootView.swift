import SwiftUI

struct RootView: View {
    @EnvironmentObject private var player: PlayerManager
    @EnvironmentObject private var library: LibraryStore
    @State private var newPlaylistName = ""

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
            SearchView()
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
            LibraryView()
                .tabItem { Label("Library", systemImage: "books.vertical.fill") }
        }
        .fullScreenCover(isPresented: $player.showFullPlayer) {
            NowPlayingView()
                .environmentObject(player)
                .environmentObject(library)
        }
        .alert("New Playlist", isPresented: $library.showNewPlaylistPrompt) {
            TextField("Name", text: $newPlaylistName)
            Button("Create") {
                library.confirmNewPlaylist(name: newPlaylistName)
                newPlaylistName = ""
            }
            Button("Cancel", role: .cancel) { newPlaylistName = "" }
        }
        .task { player.attach(library: library) }
    }
}
