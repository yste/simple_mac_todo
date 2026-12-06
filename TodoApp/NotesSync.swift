import AppKit
import Carbon
import Observation
import TodoCore

/// AppleScript でメモアプリのノートを作成・更新する
/// NSAppleScript はメインスレッドでのみ使う（呼び出し元の NotesMirrorController が @MainActor）
final class AppleScriptNotesClient: NotesClient, @unchecked Sendable {
    enum ClientError: LocalizedError {
        case compileFailed
        case scriptFailed(String)

        var errorDescription: String? {
            switch self {
            case .compileFailed: "AppleScript のコンパイルに失敗しました"
            case .scriptFailed(let message): message
            }
        }
    }

    /// ノートが無い・削除済み（「最近削除した項目」内）の場合は新規作成する
    /// 削除済みノートも ID で取得でき、container 名は日本語環境でも "Recently Deleted" になることを確認済み
    private static let source = """
        on upsertnote(noteId, htmlBody)
            tell application "Notes"
                if noteId is not "" then
                    try
                        set n to note id noteId
                        set folderName to name of (get container of n)
                        if folderName is not in {"Recently Deleted", "最近削除した項目"} then
                            set body of n to htmlBody
                            return noteId
                        end if
                    end try
                end if
                set n to make new note at (default folder of default account) with properties {body:htmlBody}
                return id of n
            end tell
        end upsertnote
        """

    private lazy var script: NSAppleScript? = {
        let script = NSAppleScript(source: Self.source)
        var error: NSDictionary?
        return script?.compileAndReturnError(&error) == true ? script : nil
    }()

    func upsertNote(id: String?, html: String) throws -> String {
        guard let script else { throw ClientError.compileFailed }

        // ハンドラ呼び出しの引数は文字列連結せず Apple Event のパラメータで渡す（スクリプト注入を防ぐ）
        let parameters = NSAppleEventDescriptor.list()
        parameters.insert(NSAppleEventDescriptor(string: id ?? ""), at: 1)
        parameters.insert(NSAppleEventDescriptor(string: html), at: 2)
        let event = NSAppleEventDescriptor(
            eventClass: AEEventClass(kASAppleScriptSuite),
            eventID: AEEventID(kASSubroutineEvent),
            targetDescriptor: .currentProcess(),
            returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )
        event.setDescriptor(NSAppleEventDescriptor(string: "upsertnote"), forKeyword: AEKeyword(keyASSubroutineName))
        event.setDescriptor(parameters, forKeyword: AEKeyword(keyDirectObject))

        var error: NSDictionary?
        let result = script.executeAppleEvent(event, error: &error)
        if let error {
            let message = error[NSAppleScript.errorMessage] as? String ?? "不明なエラー"
            let number = error[NSAppleScript.errorNumber] as? Int ?? 0
            throw ClientError.scriptFailed("\(message) (\(number))")
        }
        guard let noteID = result.stringValue, !noteID.isEmpty else {
            throw ClientError.scriptFailed("ノート ID を取得できませんでした")
        }
        return noteID
    }
}

final class UserDefaultsNoteIDStore: NoteIDStore, @unchecked Sendable {
    private static let key = "notesMirrorNoteID"

    var noteID: String? {
        get { UserDefaults.standard.string(forKey: Self.key) }
        set { UserDefaults.standard.set(newValue, forKey: Self.key) }
    }
}

/// 保存のたびに（少し待ってまとめて）メモアプリへ書き出す。失敗しても Markdown の保存には影響させない
@MainActor
@Observable
final class NotesMirrorController {
    static let enabledKey = "notesMirrorEnabled"
    private static let debounce: Duration = .seconds(1.5)

    private(set) var errorMessage: String?

    @ObservationIgnored private let mirror = NotesMirror(client: AppleScriptNotesClient(), idStore: UserDefaultsNoteIDStore())
    @ObservationIgnored private var pending: Task<Void, Never>?

    private var isEnabled: Bool { UserDefaults.standard.bool(forKey: Self.enabledKey) }

    /// 保存後に呼ぶ。連続した変更はまとめて1回だけ書き出す
    func schedule(_ board: TodoBoard) {
        guard isEnabled else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: Self.debounce)
            guard !Task.isCancelled else { return }
            self?.mirrorNow(board)
        }
    }

    func mirrorNow(_ board: TodoBoard) {
        guard isEnabled else {
            errorMessage = nil
            return
        }
        do {
            try mirror.mirror(board)
            errorMessage = nil
        } catch {
            errorMessage = "メモへの書き出しに失敗しました: \(error.localizedDescription)"
        }
    }
}
