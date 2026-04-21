import SwiftUI

@main
struct Piano_Practice_AccompanyApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            LaunchView {
                ContentView(state: appState)
            }
        }
    }
}
