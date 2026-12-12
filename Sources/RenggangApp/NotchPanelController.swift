import AppKit
import SwiftUI
import RenggangCore

final class FloatingNotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
public final class NotchPanelController {
    private let container: AppContainer
    private let panel: FloatingNotchPanel
    private let hostingView: NSHostingView<PanelRootView>

    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var hoverOpenTask: Task<Void, Never>?
    private var hoverCloseTask: Task<Void, Never>?
    private var lastAppliedPresentation: PanelPresentationState = .compact
    private var lastMouseCheckTime: CFAbsoluteTime = 0

    private static let expandedPanelSize = CGSize(width: 900, height: 310)

    public init(container: AppContainer) {
        self.container = container
        let initialGeometry = Self.currentScreenGeometry()
        let initialFrame = initialGeometry.panelFrame(for: .compact, expandedSize: Self.expandedPanelSize)

        self.panel = FloatingNotchPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.acceptsMouseMovedEvents = true

        let rootView = PanelRootView(container: container)
        self.hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = CGRect(origin: .zero, size: initialFrame.size)
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView

        panel.orderFrontRegardless()

        container.panel.onPresentationChanged = { [weak self] newState in
            guard let self else { return }
            self.applyCurrentFrame(animated: true)
            self.container.handlePanelVisibilityChanged(isOpen: newState.isOpen)
        }

        installMonitors()
    }

    public func togglePanel() {
        container.panel.toggleExpanded()
        if container.panel.presentation.isOpen {
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    public func openPanel(tab: PanelTab) {
        container.selectTab(tab)
        container.panel.expand(to: tab)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func collapsePanel() {
        container.panel.collapseIfNotPinned()
    }

    public func applyCurrentFrame(animated: Bool) {
        let geometry = Self.currentScreenGeometry()
        let state = container.panel.presentation
        let shouldShowCompactPill = geometry.hasPhysicalNotch
            || container.settings.showNonNotchPill
            || container.recording.isRecording
            || container.focus.isRunning

        if state == .compact && !shouldShowCompactPill {
            panel.alphaValue = 0.01
        } else {
            panel.alphaValue = 1.0
        }

        guard state != lastAppliedPresentation || panel.frame.size != geometry.panelFrame(for: state, expandedSize: Self.expandedPanelSize).size else {
            return
        }

        let targetFrame = geometry.panelFrame(for: state, expandedSize: Self.expandedPanelSize)
        lastAppliedPresentation = state

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if animated && !reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(targetFrame, display: true)
            }
        } else {
            panel.setFrame(targetFrame, display: true)
        }
    }

    public static func currentScreenGeometry() -> NotchGeometry {
        let mouseLoc = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLoc) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let screen else {
            return NotchGeometry(
                screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
                hasPhysicalNotch: false,
                notchWidth: 200,
                notchHeight: 32,
                topSafeInset: 0
            )
        }

        let topInset = screen.safeAreaInsets.top
        let hasNotch = topInset > 0
        var notchWidth: CGFloat = 210
        if hasNotch,
           let leftRect = screen.auxiliaryTopLeftArea,
           let rightRect = screen.auxiliaryTopRightArea {
            let computed = rightRect.minX - leftRect.maxX
            if computed > 80 {
                notchWidth = computed + 20
            }
        }
        return NotchGeometry(
            screenFrame: screen.frame,
            hasPhysicalNotch: hasNotch,
            notchWidth: notchWidth,
            notchHeight: hasNotch ? topInset : 28,
            topSafeInset: topInset
        )
    }

    private func installMonitors() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown]) { [weak self] event in
            let type = event.type
            Task { @MainActor [weak self] in
                self?.handlePointerEvent(type: type)
            }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            let now = CFAbsoluteTimeGetCurrent()
            if let self, now - self.lastMouseCheckTime >= 0.05 {
                self.lastMouseCheckTime = now
                self.handlePointerEvent(type: .mouseMoved)
            }
            return event
        }
    }

    private func handlePointerEvent(type: NSEvent.EventType) {
        let loc = NSEvent.mouseLocation

        if type == .leftMouseDown {
            if container.panel.presentation == .expanded && !panel.frame.contains(loc) {
                collapsePanel()
            }
            return
        }

        guard container.settings.hoverEnabled else { return }

        let now = CFAbsoluteTimeGetCurrent()
        if now - lastMouseCheckTime < 0.04 { return }
        lastMouseCheckTime = now

        let state = container.panel.presentation
        if state == .compact || state == .preview {
            let geometry = Self.currentScreenGeometry()
            let triggerRect = CGRect(
                x: geometry.screenFrame.midX - 115,
                y: geometry.screenFrame.maxY - max(geometry.notchHeight, 34),
                width: 230,
                height: max(geometry.notchHeight, 34) + 6
            )
            if triggerRect.contains(loc) {
                hoverCloseTask?.cancel()
                if hoverOpenTask == nil {
                    let delay = container.settings.hoverOpenDelay
                    hoverOpenTask = Task { [weak self] in
                        try? await Task.sleep(for: .seconds(delay))
                        guard let self, !Task.isCancelled else { return }
                        self.hoverOpenTask = nil
                        self.container.panel.expand()
                    }
                }
            } else {
                hoverOpenTask?.cancel()
                hoverOpenTask = nil
            }
        } else if state == .expanded {
            let expandedHitZone = panel.frame.insetBy(dx: -16, dy: -16)
            if expandedHitZone.contains(loc) {
                hoverCloseTask?.cancel()
                hoverCloseTask = nil
            } else if hoverCloseTask == nil {
                let delay = container.settings.hoverCloseDelay
                hoverCloseTask = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(delay))
                    guard let self, !Task.isCancelled else { return }
                    self.hoverCloseTask = nil
                    self.collapsePanel()
                }
            }
        }
    }
}
