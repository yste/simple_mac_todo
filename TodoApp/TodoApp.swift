import SwiftUI

@main
struct TodoApp: App {
    var body: some Scene {
        MenuBarExtra("TodoApp", systemImage: "checklist") {
            Button("終了") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}
