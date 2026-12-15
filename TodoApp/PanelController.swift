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
            styleMask: [.nonactivatingPanel, .titled, .resizable, .fullSizeContentView],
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
    private static let defaultSize = NSSize(width: 600, height: 460)
    private static let minSize = NSSize(width: 400, height: 240)
    private static let frameDefaultsKey = "panelFrame"

    private let store: PanelStore
    private let panel: FloatingPanel

    init(store: PanelStore) {
        self.store = store
        panel = FloatingPanel(size: Self.defaultSize)
        panel.contentMinSize = Self.minSize
        let hostingView = NSHostingView(rootView: PanelView(store: store))
        // サイズはウィンドウ側で決める（SwiftUI の内容サイズに縛られないようにする）
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        panel.onKeyDown = { [weak self] event in self?.handleKeyDown(event) ?? false }
        panel.onResignKey = { [weak self] in self?.hide() }
        store.onClose = { [weak self] in self?.hide() }
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: panel, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.saveFrame() }
            }
        }
    }

    func toggle() {
        panel.isVisible ? hide() : show()
    }

    func show() {
        if let frame = savedFrame() ?? defaultFrame() {
            panel.setFrame(frame, display: false)
        }
        panel.makeKeyAndOrderFront(nil)
    }

    /// マウスのある画面の中央やや上に既定サイズで表示
    private func defaultFrame() -> NSRect? {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return nil }
        let size = Self.defaultSize
        return NSRect(
            x: visible.midX - size.width / 2,
            y: visible.midY - size.height / 2 + visible.height * 0.1,
            width: size.width,
            height: size.height
        )
    }

    /// 保存済みの位置とサイズ。つまみ部分が画面外になる場合は nil
    private func savedFrame() -> NSRect? {
        guard let string = UserDefaults.standard.string(forKey: Self.frameDefaultsKey) else { return nil }
        var frame = NSRectFromString(string)
        frame.size.width = max(frame.width, Self.minSize.width)
        frame.size.height = max(frame.height, Self.minSize.height)
        let handle = NSPoint(x: frame.midX, y: frame.maxY - 7)
        guard NSScreen.screens.contains(where: { $0.visibleFrame.contains(handle) }) else { return nil }
        return frame
    }

    private func saveFrame() {
        UserDefaults.standard.set(NSStringFromRect(panel.frame), forKey: Self.frameDefaultsKey)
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
        case (6, .command): return .undo
        default: return nil
        }
    }
}
