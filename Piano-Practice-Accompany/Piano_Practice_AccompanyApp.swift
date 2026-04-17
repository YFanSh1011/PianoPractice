import SwiftUI

@main
struct Piano_Practice_AccompanyApp: App {
    @State private var editorState = EditorState()

    var body: some Scene {
        WindowGroup {
            ContentView(state: editorState)
        }
    }
}
