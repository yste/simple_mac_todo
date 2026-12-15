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
            SettingsView(onNotesMirrorEnabled: { appDelegate.store?.mirrorToNotesNow() })
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var panelController: PanelController?
    private(set) var store: PanelStore?

    private var watcher: DirectoryWatcher?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let fileURL = Self.realHomeDirectory.appending(path: ".todoapp/todos.md")
        let repository = MarkdownFileTodoRepository(
            fileURL: fileURL,
            // v0.1 の保存先（Sandbox コンテナ内の JSON）から移行する
            legacyJSONURL: URL.applicationSupportDirectory.appending(path: "TodoApp/todos.json")
        )
        let store = PanelStore(repository: repository, notesMirror: NotesMirrorController())
        self.store = store
        // Markdown が外部（Claude やエディタ）で編集されている場合もあるため、起動時に一度書き出す
        store.mirrorToNotesNow()
        watchExternalChanges(of: fileURL, store: store)
        let controller = PanelController(store: store)
        panelController = controller

        KeyboardShortcuts.onKeyUp(for: .togglePanel) { [weak controller] in
            controller?.toggle()
        }
    }

    /// todos.md の外部変更（Claude やエディタ）をパネルに反映する
    private func watchExternalChanges(of fileURL: URL, store: PanelStore) {
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        watcher = DirectoryWatcher(directory: directory) { [weak store] in
            // エディタのアトミック保存の途中（置換前）でファイルが無い瞬間は、空として読み込まない
            guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
            store?.reloadFromDisk()
        }
    }

    /// Sandbox 内では NSHomeDirectory() がコンテナを指すため、実際のホームディレクトリを取得する
    private static var realHomeDirectory: URL {
        guard let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir else {
            return URL(filePath: NSHomeDirectory())
        }
        return URL(filePath: String(cString: dir), directoryHint: .isDirectory)
    }
}
