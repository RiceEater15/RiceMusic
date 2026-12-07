import SwiftUI

struct SettingsView: View {
    @AppStorage(API.baseKey) private var apiBase = API.defaultBase
    @State private var status: String?
    @State private var testing = false

    var body: some View {
        Form {
            Section {
                TextField("http://192.168.1.20:3000", text: $apiBase)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            } header: {
                Text("Server address")
            } footer: {
                Text("iOS Simulator: http://localhost:3000\nReal iPhone: your Mac's address on the same Wi-Fi (like http://192.168.1.20:3000), or your deployed https:// URL.")
            }

            Section {
                Button {
                    Task { await test() }
                } label: {
                    HStack {
                        Text("Test connection")
                        if testing {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                if let status {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Settings")
        .miniPlayerInset()
    }

    private func test() async {
        testing = true
        status = nil
        defer { testing = false }
        do {
            let health = try await API.health()
            status = "Connected. Provider: \(health.provider)"
        } catch {
            status = "Couldn't connect: \(error.localizedDescription)"
        }
    }
}
