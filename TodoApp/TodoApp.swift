import KeyboardShortcuts
import SwiftUI
import TodoCore

extension KeyboardShortcuts.Name {
    static let togglePanel = Self("togglePanel", initial: .init(.space, modifiers: [.option]))
}

@main
struct TodoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("TodoApp", systemImage: "checklist") {
            Button("パネルを開く") { appDelegate.panelController?.show() }
            SettingsLink { Text("設定...") }
                .keyboardShortcut(",")
            Divider()
            Button("終了") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var panelController: PanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let fileURL = URL.applicationSupportDirectory.appending(path: "TodoApp/todos.json")
        let store = PanelStore(repository: JSONFileTodoRepository(fileURL: fileURL))
        let controller = PanelController(store: store)
        panelController = controller

        KeyboardShortcuts.onKeyUp(for: .togglePanel) { [weak controller] in
            controller?.toggle()
        }
    }
}
