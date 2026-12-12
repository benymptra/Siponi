import Foundation
import AppKit
import ServiceManagement
import Observation
import RenggangCore

@MainActor
@Observable
public final class AppContainer {
    public let settings: AppSettings
    public let panel: PanelStateController
    public let systemMetrics: SystemMetricsService
    public let agenda: AgendaService
    public let focus: FocusService
    public let music: MusicService
    public let notes: NotesService
    public let tray: TrayService
    public let prompter: PrompterService
    public let mirror: MirrorService
    public let prayer: PrayerService
    public let recording: RecordingService
    public let transcription: TranscriptionService
    public let multica: MulticaService

    @ObservationIgnored
    public var onHotKeysChanged: (() -> Void)?

    public init() {
        let settings = AppSettings()
        self.settings = settings
        self.panel = PanelStateController()
        self.systemMetrics = SystemMetricsService()
        self.agenda = AgendaService()
        self.focus = FocusService(settings: settings)
        self.music = MusicService()
        self.notes = NotesService()
        self.tray = TrayService()
        self.prompter = PrompterService()
        self.mirror = MirrorService()
        self.prayer = PrayerService(settings: settings)
        self.recording = RecordingService()
        self.transcription = TranscriptionService()
        self.multica = MulticaService(settings: settings)
    }

    public func handlePanelVisibilityChanged(isOpen: Bool) {
        music.isPanelVisible = isOpen
        if !isOpen {
            mirror.stopPreview()
            prompter.pause()
        } else {
            systemMetrics.refreshBattery()
            systemMetrics.refreshAudioVolumeSync()
            if panel.selectedTab == .mirror {
                Task { await mirror.startPreview() }
            }
            if panel.selectedTab == .home || panel.selectedTab == .music {
                Task { await music.refreshNowPlaying() }
            }
        }
    }

    public func selectTab(_ tab: PanelTab) {
        guard panel.selectedTab != tab else { return }
        let previous = panel.selectedTab
        panel.selectedTab = tab
        if previous == .mirror {
            mirror.stopPreview()
        }
        if tab == .mirror && panel.presentation.isOpen {
            Task { await mirror.startPreview() }
        }
        if tab == .calendar && agenda.integrationEnabled && agenda.isAuthorized && agenda.monthEvents.isEmpty {
            agenda.reloadEvents(for: agenda.selectedDate)
        }
        if tab == .music {
            Task { await music.refreshNowPlaying() }
        }
    }

    public func applyLaunchAtLogin(_ enabled: Bool) {
        settings.launchAtLogin = enabled
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {}
    }
}
