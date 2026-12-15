import SwiftUI
import TodoCore

struct PanelView: View {
    @Bindable var store: PanelStore

    var body: some View {
        VStack(spacing: 0) {
            dragHandle
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(store.state.rows, id: \.self) { row in
                            RowView(store: store, row: row)
                                .id(row)
                        }
                    }
                    .padding(8)
                }
                .onChange(of: store.state.focus) { _, focus in
                    proxy.scrollTo(focus)
                }
            }
            Divider()
            footer
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .gesture(WindowDragGesture())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    /// ドラッグでパネルを移動するためのつまみ
    private var dragHandle: some View {
        Capsule()
            .fill(.secondary.opacity(0.5))
            .frame(width: 36, height: 4)
            .frame(maxWidth: .infinity)
            .frame(height: 14)
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
    }

    @ViewBuilder
    private var footer: some View {
        if case .confirmingGenreDeletion(let id) = store.state.mode,
            let genre = store.state.board.genres.first(where: { $0.id == id })
        {
            HStack {
                Text("「\(genre.name)」と TODO \(genre.todos.count) 件を削除しますか？")
                Spacer()
                Button("キャンセル (esc)") { store.cancelGenreDeletion() }
                Button("削除 (↵)", role: .destructive) { store.confirmGenreDeletion() }
            }
        } else if let message = store.errorMessage ?? store.notesMirrorErrorMessage {
            Text(message)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text("↑↓ 移動   ←→ 折りたたみ   ↵ 編集/新規   ⇧↵ 確定   ⌃⌫ 完了/削除   ⌘Z 取り消し   esc 取消/閉じる")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct RowView: View {
    @Bindable var store: PanelStore
    let row: PanelRow

    private var isFocused: Bool { store.state.focus == row }

    var body: some View {
        content
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isFocused ? Color.accentColor.opacity(0.25) : .clear)
            )
            .contentShape(Rectangle())
            .onTapGesture(perform: tapped)
    }

    @ViewBuilder
    private var content: some View {
        switch row {
        case .genre(let id):
            let genre = store.state.board.genres.first { $0.id == id }
            HStack(spacing: 6) {
                Button {
                    store.toggleCollapsed(genre: id)
                } label: {
                    Image(systemName: genre?.isCollapsed == true ? "chevron.right" : "chevron.down")
                        .frame(width: 14)
                }
                .buttonStyle(.plain)
                if store.state.mode == .editing(.genreName(id)) {
                    SingleLineEditor(text: $store.editingText, placeholder: "ジャンル名")
                } else {
                    Text(genre?.name ?? "").fontWeight(.semibold)
                }
            }
        case .todo(let id):
            Group {
                if store.state.mode == .editing(.todo(id)) {
                    MultiLineEditor(text: $store.editingText)
                } else {
                    Text(title(of: id))
                }
            }
            .padding(.leading, 20)
        case .addTodo(let genre):
            Group {
                if store.state.mode == .editing(.newTodo(genre: genre)) {
                    MultiLineEditor(text: $store.editingText)
                } else {
                    Image(systemName: "plus").foregroundStyle(.secondary)
                }
            }
            .padding(.leading, 20)
        case .addGenre:
            if store.state.mode == .editing(.newGenre) {
                SingleLineEditor(text: $store.editingText, placeholder: "ジャンル名（#ジャンル 内容 で TODO を登録）")
            } else {
                Label("ジャンル追加", systemImage: "plus").foregroundStyle(.secondary)
            }
        }
    }

    private func tapped() {
        switch row {
        case .addTodo, .addGenre:
            store.activate(row)
        case .genre, .todo:
            store.setFocus(row)
        }
    }

    private func title(of id: TodoItem.ID) -> String {
        store.state.board.genres.lazy.flatMap(\.todos).first { $0.id == id }?.title ?? ""
    }
}

/// ジャンル名用（1行）
private struct SingleLineEditor: View {
    @Binding var text: String
    let placeholder: String
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .focused($focused)
            .onAppear { focused = true }
    }
}

/// TODO 用（↵ で改行、⇧↵ で確定）
private struct MultiLineEditor: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    private var height: CGFloat {
        let lines = max(1, min(text.split(separator: "\n", omittingEmptySubsequences: false).count, 6))
        return CGFloat(lines) * 17 + 6
    }

    var body: some View {
        TextEditor(text: $text)
            .font(.body)
            .scrollContentBackground(.hidden)
            .frame(height: height)
            .focused($focused)
            .onAppear { focused = true }
    }
}
