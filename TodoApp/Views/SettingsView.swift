import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("パネルを開くホットキー:", name: .togglePanel)
        }
        .padding(20)
        .frame(width: 380)
        .onAppear {
            // メニューバー常駐アプリのため、設定画面を前面に出す
            NSApp.activate()
        }
    }
}
