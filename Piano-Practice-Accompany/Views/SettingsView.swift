import SwiftUI

struct SettingsView: View {
    @Bindable var state: AppState
    @State private var showResetConfirm = false

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }

    var body: some View {
        Form {
            Section("About") {
                Text("Piano Practice")
                    .font(.headline)
                Text("An iPad-native practice log for piano, built around PDF-highlighted segments and tempo progression.")
                    .foregroundStyle(.secondary)
            }

            Section("Version") {
                Text(appVersion).foregroundStyle(.secondary)
            }

            Section("Danger zone") {
                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    Label("Reset all data", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Reset all data?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Reset", role: .destructive) {
                state.resetAllData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes all pieces, segments, sessions, and attempts.")
        }
    }
}
