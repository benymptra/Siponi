import Foundation
import Observation

public struct HotKeyBinding: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32
    public var displayString: String

    public init(keyCode: UInt32, modifiers: UInt32, displayString: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.displayString = displayString
    }

    // Carbon modifier masks: cmdKey = 256, shiftKey = 512, optionKey = 2048, controlKey = 4096
    public static let defaultTogglePanel = HotKeyBinding(keyCode: 49, modifiers: 2048, displayString: "⌥ Spasi")
    public static let defaultQuickNote = HotKeyBinding(keyCode: 45, modifiers: 2048 | 512, displayString: "⌥ ⇧ N")
    public static let defaultStopRecording = HotKeyBinding(keyCode: 15, modifiers: 2048 | 512, displayString: "⌥ ⇧ R")
}

public enum PrayerReminderLeadTime: Int, CaseIterable, Codable, Identifiable, Sendable {
    case onTime = 0
    case fiveMinutes = 5
    case fifteenMinutes = 15

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .onTime: return "Tepat waktu"
        case .fiveMinutes: return "5 menit sebelumnya"
        case .fifteenMinutes: return "15 menit sebelumnya"
        }
    }
}

@MainActor
@Observable
public final class AppSettings {
    private let defaults: UserDefaults

    public var hoverEnabled: Bool {
        didSet { defaults.set(hoverEnabled, forKey: Keys.hoverEnabled) }
    }
    public var hoverOpenDelay: Double {
        didSet { defaults.set(hoverOpenDelay, forKey: Keys.hoverOpenDelay) }
    }
    public var hoverCloseDelay: Double {
        didSet { defaults.set(hoverCloseDelay, forKey: Keys.hoverCloseDelay) }
    }
    public var showNonNotchPill: Bool {
        didSet { defaults.set(showNonNotchPill, forKey: Keys.showNonNotchPill) }
    }
    public var useLiquidGlass: Bool {
        didSet { defaults.set(useLiquidGlass, forKey: Keys.useLiquidGlass) }
    }
    public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    // Focus settings
    public var focusDurationMinutes: Int {
        didSet { defaults.set(focusDurationMinutes, forKey: Keys.focusDurationMinutes) }
    }
    public var breakDurationMinutes: Int {
        didSet { defaults.set(breakDurationMinutes, forKey: Keys.breakDurationMinutes) }
    }
    public var focusAutoStartNextPhase: Bool {
        didSet { defaults.set(focusAutoStartNextPhase, forKey: Keys.focusAutoStartNextPhase) }
    }

    // Prayer settings
    public var prayerCity: String {
        didSet { defaults.set(prayerCity, forKey: Keys.prayerCity) }
    }
    public var prayerReminderEnabled: Bool {
        didSet { defaults.set(prayerReminderEnabled, forKey: Keys.prayerReminderEnabled) }
    }
    public var prayerReminderLeadTime: PrayerReminderLeadTime {
        didSet { defaults.set(prayerReminderLeadTime.rawValue, forKey: Keys.prayerReminderLeadTime) }
    }

    // Spotify Connect optional settings
    public var spotifyConnectEnabled: Bool {
        didSet { defaults.set(spotifyConnectEnabled, forKey: Keys.spotifyConnectEnabled) }
    }
    public var spotifyClientID: String {
        didSet { defaults.set(spotifyClientID, forKey: Keys.spotifyClientID) }
    }

    // Multica settings
    public var multicaAPIBaseURL: String {
        didSet { defaults.set(multicaAPIBaseURL, forKey: Keys.multicaAPIBaseURL) }
    }
    public var multicaWebBaseURL: String {
        didSet { defaults.set(multicaWebBaseURL, forKey: Keys.multicaWebBaseURL) }
    }
    public var multicaWorkspaceID: String {
        didSet { defaults.set(multicaWorkspaceID, forKey: Keys.multicaWorkspaceID) }
    }
    public var multicaAgentID: String {
        didSet { defaults.set(multicaAgentID, forKey: Keys.multicaAgentID) }
    }

    // Global hotkeys
    public var togglePanelHotKey: HotKeyBinding {
        didSet { saveHotKey(togglePanelHotKey, forKey: Keys.togglePanelHotKey) }
    }
    public var quickNoteHotKey: HotKeyBinding {
        didSet { saveHotKey(quickNoteHotKey, forKey: Keys.quickNoteHotKey) }
    }
    public var stopRecordingHotKey: HotKeyBinding {
        didSet { saveHotKey(stopRecordingHotKey, forKey: Keys.stopRecordingHotKey) }
    }

    private enum Keys {
        static let hoverEnabled = "renggang.hoverEnabled"
        static let hoverOpenDelay = "renggang.hoverOpenDelay"
        static let hoverCloseDelay = "renggang.hoverCloseDelay"
        static let showNonNotchPill = "renggang.showNonNotchPill"
        static let useLiquidGlass = "renggang.useLiquidGlass"
        static let launchAtLogin = "renggang.launchAtLogin"
        static let focusDurationMinutes = "renggang.focusDurationMinutes"
        static let breakDurationMinutes = "renggang.breakDurationMinutes"
        static let focusAutoStartNextPhase = "renggang.focusAutoStartNextPhase"
        static let prayerCity = "renggang.prayerCity"
        static let prayerReminderEnabled = "renggang.prayerReminderEnabled"
        static let prayerReminderLeadTime = "renggang.prayerReminderLeadTime"
        static let spotifyConnectEnabled = "renggang.spotifyConnectEnabled"
        static let spotifyClientID = "renggang.spotifyClientID"
        static let multicaAPIBaseURL = "renggang.multicaAPIBaseURL"
        static let multicaWebBaseURL = "renggang.multicaWebBaseURL"
        static let multicaWorkspaceID = "renggang.multicaWorkspaceID"
        static let multicaAgentID = "renggang.multicaAgentID"
        static let togglePanelHotKey = "renggang.hotKey.togglePanel"
        static let quickNoteHotKey = "renggang.hotKey.quickNote"
        static let stopRecordingHotKey = "renggang.hotKey.stopRecording"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.hoverEnabled = defaults.object(forKey: Keys.hoverEnabled) as? Bool ?? true
        self.hoverOpenDelay = defaults.object(forKey: Keys.hoverOpenDelay) as? Double ?? 0.22
        self.hoverCloseDelay = defaults.object(forKey: Keys.hoverCloseDelay) as? Double ?? 0.35
        self.showNonNotchPill = defaults.object(forKey: Keys.showNonNotchPill) as? Bool ?? true
        self.useLiquidGlass = defaults.object(forKey: Keys.useLiquidGlass) as? Bool ?? true
        self.launchAtLogin = defaults.object(forKey: Keys.launchAtLogin) as? Bool ?? false

        let focusMin = defaults.integer(forKey: Keys.focusDurationMinutes)
        self.focusDurationMinutes = focusMin > 0 ? focusMin : 25
        let breakMin = defaults.integer(forKey: Keys.breakDurationMinutes)
        self.breakDurationMinutes = breakMin > 0 ? breakMin : 5
        self.focusAutoStartNextPhase = defaults.object(forKey: Keys.focusAutoStartNextPhase) as? Bool ?? false

        self.prayerCity = defaults.string(forKey: Keys.prayerCity) ?? "Jakarta"
        self.prayerReminderEnabled = defaults.object(forKey: Keys.prayerReminderEnabled) as? Bool ?? true
        let rawLead = defaults.object(forKey: Keys.prayerReminderLeadTime) as? Int ?? 5
        self.prayerReminderLeadTime = PrayerReminderLeadTime(rawValue: rawLead) ?? .fiveMinutes

        self.spotifyConnectEnabled = defaults.bool(forKey: Keys.spotifyConnectEnabled)
        self.spotifyClientID = defaults.string(forKey: Keys.spotifyClientID) ?? ""

        self.multicaAPIBaseURL = defaults.string(forKey: Keys.multicaAPIBaseURL) ?? "https://api.multica.ai"
        self.multicaWebBaseURL = defaults.string(forKey: Keys.multicaWebBaseURL) ?? "https://app.multica.ai"
        self.multicaWorkspaceID = defaults.string(forKey: Keys.multicaWorkspaceID) ?? ""
        self.multicaAgentID = defaults.string(forKey: Keys.multicaAgentID) ?? ""

        self.togglePanelHotKey = Self.loadHotKey(from: defaults, forKey: Keys.togglePanelHotKey) ?? .defaultTogglePanel
        self.quickNoteHotKey = Self.loadHotKey(from: defaults, forKey: Keys.quickNoteHotKey) ?? .defaultQuickNote
        self.stopRecordingHotKey = Self.loadHotKey(from: defaults, forKey: Keys.stopRecordingHotKey) ?? .defaultStopRecording
    }

    private func saveHotKey(_ binding: HotKeyBinding, forKey key: String) {
        if let data = try? JSONEncoder().encode(binding) {
            defaults.set(data, forKey: key)
        }
    }

    private static func loadHotKey(from defaults: UserDefaults, forKey key: String) -> HotKeyBinding? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(HotKeyBinding.self, from: data)
    }
}
