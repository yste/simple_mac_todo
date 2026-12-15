import Foundation
import Observation
import TodoCore

/// PanelState を保持し、変更があれば保存する
@MainActor
@Observable
final class PanelStore {
    private(set) var state: PanelState
    private(set) var errorMessage: String?

    @ObservationIgnored private let repository: any TodoRepository
    @ObservationIgnored private let notesMirror: NotesMirrorController
    /// 読み込みに失敗した場合、既存データを上書きしないよう保存を止める
    @ObservationIgnored private var canSave = true
    @ObservationIgnored var onClose: () -> Void = {}

    init(repository: any TodoRepository, notesMirror: NotesMirrorController) {
        self.repository = repository
        self.notesMirror = notesMirror
        do {
            state = PanelState(board: try repository.load())
        } catch {
            state = PanelState(board: TodoBoard())
            canSave = false
            errorMessage = "データを読み込めませんでした。保存は無効です: \(error.localizedDescription)"
        }
    }

    var editingText: String {
        get { state.editingText }
        set { state.editingText = newValue }
    }

    /// メモへの書き出しのエラー（Markdown の保存エラーとは別に表示する）
    var notesMirrorErrorMessage: String? { notesMirror.errorMessage }

    /// 設定でメモへの書き出しを有効にしたとき等に、現在の内容をすぐ書き出す
    func mirrorToNotesNow() {
        guard canSave else { return }
        notesMirror.mirrorNow(state.board)
    }

    /// todos.md が外部（Claude やエディタ）で書き換えられたときに読み直して反映する。
    /// アプリ自身の保存による通知は内容が同じため反映されない（`PanelState.reloadBoard`）
    func reloadFromDisk() {
        let board: TodoBoard
        do {
            board = try repository.load()
        } catch {
            errorMessage = "外部で変更されたデータを読み込めませんでした: \(error.localizedDescription)"
            return
        }
        // 起動時の読み込み失敗で保存を止めていた場合も、読み込めたので再開する
        let recovered = !canSave
        canSave = true
        switch state.reloadBoard(board) {
        case .unchanged:
            if recovered { errorMessage = nil }
        case .applied:
            errorMessage = nil
            notesMirror.schedule(state.board)
        case .editingCancelled:
            errorMessage = "編集中の項目が外部で変更されたため、編集を中止しました"
            notesMirror.schedule(state.board)
        }
    }

    func handle(_ key: PanelKey) { apply(state.handle(key)) }
    func setFocus(_ row: PanelRow) { state.setFocus(row) }
    func activate(_ row: PanelRow) { apply(state.activate(row)) }
    func toggleCollapsed(genre: Genre.ID) { apply(state.toggleCollapsed(genre: genre)) }
    func confirmGenreDeletion() { apply(state.confirmGenreDeletion()) }
    func cancelGenreDeletion() { state.cancelGenreDeletion() }

    private func apply(_ effect: PanelEffect) {
        switch effect {
        case .none:
            break
        case .boardChanged:
            save()
        case .closePanel:
            onClose()
        }
    }

    private func save() {
        guard canSave else { return }
        do {
            try repository.save(state.board)
            errorMessage = nil
            notesMirror.schedule(state.board)
        } catch {
            errorMessage = "保存に失敗しました: \(error.localizedDescription)"
        }
    }
}
