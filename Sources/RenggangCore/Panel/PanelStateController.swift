import Foundation
import CoreGraphics
import Observation

public enum PanelTab: String, CaseIterable, Identifiable, Sendable {
    case home
    case calendar
    case focus
    case music
    case notes
    case tray
    case prompter
    case mirror
    case prayer
    case recording
    case multica
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .home: return "Home"
        case .calendar: return "Kalender"
        case .focus: return "Fokus"
        case .music: return "Musik"
        case .notes: return "Quick Note"
        case .tray: return "Tray"
        case .prompter: return "Prompter"
        case .mirror: return "Cermin"
        case .prayer: return "Shalat"
        case .recording: return "Rekam"
        case .multica: return "Multica"
        case .settings: return "Pengaturan"
        }
    }

    public var symbolName: String {
        switch self {
        case .home: return "square.grid.2x2.fill"
        case .calendar: return "calendar"
        case .focus: return "timer"
        case .music: return "music.note"
        case .notes: return "note.text"
        case .tray: return "tray.and.arrow.down.fill"
        case .prompter: return "text.viewfinder"
        case .mirror: return "camera.fill"
        case .prayer: return "moon.stars.fill"
        case .recording: return "waveform.circle.fill"
        case .multica: return "paperplane.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

public enum PanelPresentationState: String, Codable, Equatable, Sendable {
    case compact
    case preview
    case expanded
    case pinned

    public var isOpen: Bool {
        self == .expanded || self == .pinned
    }
}

public struct NotchGeometry: Equatable, Sendable {
    public let screenFrame: CGRect
    public let hasPhysicalNotch: Bool
    public let notchWidth: CGFloat
    public let notchHeight: CGFloat
    public let topSafeInset: CGFloat

    public init(
        screenFrame: CGRect,
        hasPhysicalNotch: Bool,
        notchWidth: CGFloat,
        notchHeight: CGFloat,
        topSafeInset: CGFloat
    ) {
        self.screenFrame = screenFrame
        self.hasPhysicalNotch = hasPhysicalNotch
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        self.topSafeInset = topSafeInset
    }

    public func panelFrame(for state: PanelPresentationState, expandedSize: CGSize = CGSize(width: 900, height: 310)) -> CGRect {
        let size: CGSize
        switch state {
        case .compact:
            if hasPhysicalNotch {
                size = CGSize(width: max(notchWidth, 210), height: max(notchHeight, 32))
            } else {
                size = CGSize(width: 170, height: 26)
            }
        case .preview:
            size = CGSize(width: max(notchWidth + 140, 340), height: max(notchHeight + 6, 38))
        case .expanded, .pinned:
            size = expandedSize
        }

        let x = screenFrame.midX - (size.width / 2.0)
        let y = screenFrame.maxY - size.height
        return CGRect(x: round(x), y: round(y), width: size.width, height: size.height)
    }
}

@MainActor
@Observable
public final class PanelStateController {
    public var presentation: PanelPresentationState = .compact {
        didSet {
            if oldValue != presentation {
                onPresentationChanged?(presentation)
            }
        }
    }
    public var selectedTab: PanelTab = .home
    public var reminderBubbleText: String? = nil

    @ObservationIgnored
    public var onPresentationChanged: ((PanelPresentationState) -> Void)?

    public init() {}

    public func expand(to tab: PanelTab? = nil) {
        if let tab {
            selectedTab = tab
        }
        if presentation != .pinned {
            presentation = .expanded
        }
    }

    public func toggleExpanded() {
        if presentation.isOpen {
            presentation = .compact
        } else {
            presentation = .expanded
        }
    }

    public func togglePinned() {
        if presentation == .pinned {
            presentation = .expanded
        } else {
            presentation = .pinned
        }
    }

    public func collapseIfNotPinned() {
        guard presentation != .pinned else { return }
        presentation = .compact
    }

    public func showPreviewIfCompact() {
        guard presentation == .compact else { return }
        presentation = .preview
    }

    public func dismissReminderBubble() {
        reminderBubbleText = nil
    }
}
