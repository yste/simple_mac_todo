import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    var onNotesMirrorEnabled: () -> Void = {}
    @AppStorage(NotesMirrorController.enabledKey) private var notesMirrorEnabled = false

    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("パネルを開くホットキー:", name: .togglePanel)
            Toggle("メモ（iCloud）にも書き出す", isOn: $notesMirrorEnabled)
            Text("TODO を「メモ」アプリのノートに Markdown のまま書き出します（一方向）。メモ側での編集は次の保存で上書きされます。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onChange(of: notesMirrorEnabled) { _, enabled in
            if enabled { onNotesMirrorEnabled() }
        }
        .padding(20)
        .frame(width: 380)
        .onAppear {
            // メニューバー常駐アプリのため、設定画面を前面に出す
            NSApp.activate()
        }
    }
}
