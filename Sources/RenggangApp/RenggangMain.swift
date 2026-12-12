import AppKit
import SwiftUI
import RenggangCore

@main
@MainActor
final class RenggangMain: NSObject, NSApplicationDelegate {
    private var container: AppContainer!
    private var panelController: NotchPanelController!
    private var statusBarController: StatusBarController!
    private var hotKeyManager: GlobalHotKeyManager!
    private var badgeSyncTask: Task<Void, Never>?

    static func main() {
        let args = CommandLine.arguments
        if let captureIdx = args.firstIndex(of: "--capture-views"), args.indices.contains(captureIdx + 1) {
            let outputDir = URL(fileURLWithPath: args[captureIdx + 1], isDirectory: true)
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            runSnapshotCapture(to: outputDir)
            return
        }

        let app = NSApplication.shared
        let delegate = RenggangMain()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        container = AppContainer()
        panelController = NotchPanelController(container: container)
        statusBarController = StatusBarController(
            onTogglePanel: { [weak self] in
                self?.panelController.togglePanel()
            },
            onOpenQuickNote: { [weak self] in
                self?.panelController.openPanel(tab: .notes)
            },
            onOpenSettings: { [weak self] in
                self?.panelController.openPanel(tab: .settings)
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )

        hotKeyManager = GlobalHotKeyManager()
        hotKeyManager.start(settings: container.settings) { [weak self] action in
            guard let self else { return }
            switch action {
            case .togglePanel:
                self.panelController.togglePanel()
            case .quickNote:
                self.panelController.openPanel(tab: .notes)
            case .stopRecording:
                self.container.recording.stopRecording()
            }
        }

        container.onHotKeysChanged = { [weak self] in
            guard let self else { return }
            self.hotKeyManager.registerAll(from: self.container.settings)
        }

        badgeSyncTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                let focusBadge = self.container.focus.isRunning ? self.container.focus.formattedRemaining : nil
                self.statusBarController.updateBadge(
                    isRecording: self.container.recording.isRecording,
                    focusText: focusBadge
                )
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        container?.mirror.stopPreview()
        if container?.recording.isRecording == true {
            container?.recording.stopRecording()
        }
        hotKeyManager?.unregisterAll()
    }

    private static func runSnapshotCapture(to directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let container = AppContainer()
        container.settings.useLiquidGlass = false
        container.panel.presentation = .expanded
        container.agenda.injectSyntheticEvents([
            AgendaEvent(
                id: "demo-1",
                title: "Standup Tim Produk",
                startDate: Date().addingTimeInterval(1800),
                endDate: Date().addingTimeInterval(3600),
                calendarTitle: "Kerja",
                meetingURL: URL(string: "https://meet.google.com/abc-defg-hij")
            )
        ])
        container.music.injectSyntheticTrack(
            TrackInfo(
                title: "Lampu Kuning",
                artist: "Juicy Luicy",
                album: "Nonfiksi",
                duration: 215,
                position: 42,
                isPlaying: true,
                provider: .appleMusic
            )
        )

        let tabsToCapture: [PanelTab] = [.home, .calendar, .focus, .music, .notes, .tray, .prompter, .prayer, .recording, .multica, .settings]
        for tab in tabsToCapture {
            container.panel.selectedTab = tab
            let view = PanelRootView(container: container)
                .environment(\.colorScheme, .dark)
                .foregroundStyle(.white)
                .frame(width: 900, height: 310)
                .padding(18)
                .background(Color(red: 0.05, green: 0.055, blue: 0.075))
            let hosting = NSHostingView(rootView: view)
            let size = CGSize(width: 936, height: 346)
            hosting.frame = CGRect(origin: .zero, size: size)
            hosting.appearance = NSAppearance(named: .darkAqua)
            hosting.layoutSubtreeIfNeeded()
            if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
                hosting.cacheDisplay(in: hosting.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    let fileURL = directory.appendingPathComponent("\(tab.rawValue).png")
                    try? png.write(to: fileURL)
                }
            }
        }
        print("Captured \(tabsToCapture.count) views to \(directory.path)")
        exit(0)
    }
}
