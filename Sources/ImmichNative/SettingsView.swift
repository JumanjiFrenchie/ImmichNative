import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject private var model: LibraryViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var status: String?

    var body: some View {
        Form {
            Section("Immich server") {
                TextField("Server URL", text: $model.client.serverURL)
                SecureField("API key (recommended)", text: $model.client.apiKey)
                Picker("Media quality", selection: $model.client.mediaQuality) {
                    ForEach(MediaQuality.allCases) { quality in Text(quality.label).tag(quality) }
                }
                Text("Original loads full-resolution photos and videos. Data saver uses smaller previews for slower networks.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("API keys are stored in UserDefaults for this prototype; production builds should move them to Keychain.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Password login") {
                TextField("Email", text: $email)
                SecureField("Password", text: $password)
                HStack {
                    Button("Sign In") {
                        Task {
                            do {
                                try await model.client.login(email: email, password: password)
                                status = "Signed in"
                                await model.load()
                            } catch {
                                status = error.localizedDescription
                            }
                        }
                    }
                    if let status { Text(status).font(.caption).foregroundStyle(.secondary) }
                }
            }
            Section("About") {
                HStack(spacing: 12) {
                    let icon = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
                    Image(nsImage: icon).resizable().frame(width: 34, height: 34)
                    Text("Immich Native").font(.headline)
                }
                Text("Created by Kyle Georgeneau")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }.padding(24).frame(width: 520)
    }
}
