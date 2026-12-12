import AppKit
import RenggangCore

@MainActor
public final class StatusBarController: NSObject {
    private let statusItem: NSStatusItem
    private let onTogglePanel: () -> Void
    private let onOpenQuickNote: () -> Void
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    public init(
        onTogglePanel: @escaping () -> Void,
        onOpenQuickNote: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.onTogglePanel = onTogglePanel
        self.onOpenQuickNote = onOpenQuickNote
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        super.init()
        configureButton()
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        if let image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Renggang") {
            image.isTemplate = true
            button.image = image
        } else {
            button.title = "Renggang"
        }
        button.target = self
        button.action = #selector(handleStatusBarClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    public func updateBadge(isRecording: Bool, focusText: String?) {
        guard let button = statusItem.button else { return }
        if isRecording {
            button.title = " ● REC"
        } else if let focusText {
            button.title = " \(focusText)"
        } else {
            button.title = ""
        }
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            onTogglePanel()
            return
        }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showContextMenu()
        } else {
            onTogglePanel()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Buka / Tutup Panel (⌥ Spasi)", action: #selector(menuTogglePanel), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quick Note (⌥ ⇧ N)", action: #selector(menuQuickNote), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Pengaturan…", action: #selector(menuSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Keluar dari Renggang", action: #selector(menuQuit), keyEquivalent: "q").target = self
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuTogglePanel() { onTogglePanel() }
    @objc private func menuQuickNote() { onOpenQuickNote() }
    @objc private func menuSettings() { onOpenSettings() }
    @objc private func menuQuit() { onQuit() }
}
