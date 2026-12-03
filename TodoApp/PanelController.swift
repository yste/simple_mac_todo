import AppKit
import SwiftUI
import TodoCore

/// ホットキーで表示するフローティングパネル
final class FloatingPanel: NSPanel {
    var onKeyDown: ((NSEvent) -> Bool)?
    var onResignKey: (() -> Void)?

    init(size: NSSize) {
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, onKeyDown?(event) == true { return }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}

@MainActor
final class PanelController {
    private static let panelSize = NSSize(width: 600, height: 460)

    private let store: PanelStore
    private let panel: FloatingPanel

    init(store: PanelStore) {
        self.store = store
        panel = FloatingPanel(size: Self.panelSize)
        panel.contentView = NSHostingView(rootView: PanelView(store: store))
        panel.onKeyDown = { [weak self] event in self?.handleKeyDown(event) ?? false }
        panel.onResignKey = { [weak self] in self?.hide() }
        store.onClose = { [weak self] in self?.hide() }
    }

    func toggle() {
        panel.isVisible ? hide() : show()
    }

    func show() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            // 画面中央よりやや上
            let origin = NSPoint(
                x: frame.midX - Self.panelSize.width / 2,
                y: frame.midY - Self.panelSize.height / 2 + frame.height * 0.1
            )
            panel.setFrameOrigin(origin)
        }
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        store.cancelGenreDeletion()
        panel.orderOut(nil)
    }

    /// キー入力を PanelState に渡す。処理した場合は true（以降の既定処理を止める）
    private func handleKeyDown(_ event: NSEvent) -> Bool {
        // IME 変換中のキーは IME に任せる
        if let textView = panel.firstResponder as? NSTextView, textView.hasMarkedText() {
            return false
        }
        guard let key = Self.panelKey(for: event) else { return false }

        switch store.state.mode {
        case .editing:
            // それ以外（↵ の改行や矢印キー）は入力欄に任せる
            guard key == .shiftEnter || key == .escape else { return false }
        case .confirmingGenreDeletion:
            if key == .enter {
                store.confirmGenreDeletion()
                return true
            }
        case .browsing:
            break
        }
        store.handle(key)
        return true
    }

    private static func panelKey(for event: NSEvent) -> PanelKey? {
        let modifiers = event.modifierFlags
            .intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .numericPad, .function])
        switch (event.keyCode, modifiers) {
        case (126, []): return .up
        case (125, []): return .down
        case (123, []): return .left
        case (124, []): return .right
        case (36, []), (76, []): return .enter
        case (36, .shift), (76, .shift): return .shiftEnter
        case (53, []): return .escape
        case (51, .control): return .ctrlBackspace
        default: return nil
        }
    }
}
