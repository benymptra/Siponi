import Foundation
import Observation

public enum FocusPhase: String, Codable, Sendable {
    case focus
    case shortBreak

    public var label: String {
        switch self {
        case .focus: return "Fokus"
        case .shortBreak: return "Jeda"
        }
    }
}

public struct PersistedFocusState: Codable, Equatable, Sendable {
    public var phase: FocusPhase
    public var isRunning: Bool
    public var deadline: Date?
    public var remainingSeconds: TimeInterval
    public var completedSessions: Int

    public init(
        phase: FocusPhase = .focus,
        isRunning: Bool = false,
        deadline: Date? = nil,
        remainingSeconds: TimeInterval = 25 * 60,
        completedSessions: Int = 0
    ) {
        self.phase = phase
        self.isRunning = isRunning
        self.deadline = deadline
        self.remainingSeconds = remainingSeconds
        self.completedSessions = completedSessions
    }
}

@MainActor
@Observable
public final class FocusService {
    public private(set) var phase: FocusPhase = .focus
    public private(set) var isRunning: Bool = false
    public private(set) var deadline: Date?
    public private(set) var remainingSeconds: TimeInterval = 25 * 60
    public private(set) var completedSessions: Int = 0

    private let stateURL: URL
    private let settings: AppSettings
    private var tickerTask: Task<Void, Never>?

    public var totalPhaseDuration: TimeInterval {
        let minutes = (phase == .focus) ? settings.focusDurationMinutes : settings.breakDurationMinutes
        return TimeInterval(max(1, minutes) * 60)
    }

    public var progress: Double {
        let total = totalPhaseDuration
        guard total > 0 else { return 0 }
        return min(1.0, max(0.0, 1.0 - (remainingSeconds / total)))
    }

    public var formattedRemaining: String {
        let secs = max(0, Int(ceil(remainingSeconds)))
        let m = secs / 60
        let s = secs % 60
        return String(format: "%02d:%02d", m, s)
    }

    public init(settings: AppSettings, baseDirectory: URL? = nil, autoStartTicker: Bool = true) {
        self.settings = settings
        self.stateURL = AppPaths.fileURL("focus-state.json", baseDirectory: baseDirectory)
        loadState()
        if autoStartTicker && isRunning {
            startTicker()
        }
    }

    public func toggleStartPause(now: Date = Date()) {
        if isRunning {
            pause(now: now)
        } else {
            start(now: now)
        }
    }

    public func start(now: Date = Date()) {
        if remainingSeconds <= 0 {
            remainingSeconds = totalPhaseDuration
        }
        deadline = now.addingTimeInterval(remainingSeconds)
        isRunning = true
        persist()
        startTicker()
    }

    public func pause(now: Date = Date()) {
        if let deadline {
            remainingSeconds = max(0, deadline.timeIntervalSince(now))
        }
        self.deadline = nil
        isRunning = false
        tickerTask?.cancel()
        tickerTask = nil
        persist()
    }

    public func reset() {
        tickerTask?.cancel()
        tickerTask = nil
        isRunning = false
        deadline = nil
        remainingSeconds = totalPhaseDuration
        persist()
    }

    public func skipPhase(now: Date = Date()) {
        advancePhase(now: now, autoStart: settings.focusAutoStartNextPhase)
    }

    public func selectPhase(_ newPhase: FocusPhase) {
        guard phase != newPhase else { return }
        tickerTask?.cancel()
        tickerTask = nil
        isRunning = false
        deadline = nil
        phase = newPhase
        remainingSeconds = totalPhaseDuration
        persist()
    }

    public func setCurrentPhaseDuration(minutes: Int) {
        let clamped = min(90, max(5, minutes))
        if phase == .focus {
            settings.focusDurationMinutes = clamped
        } else {
            settings.breakDurationMinutes = min(30, max(1, clamped))
        }
        if !isRunning {
            remainingSeconds = totalPhaseDuration
            persist()
        }
    }

    public func reconcile(now: Date = Date()) {
        guard isRunning, let deadline else { return }
        let remaining = deadline.timeIntervalSince(now)
        if remaining <= 0 {
            advancePhase(now: now, autoStart: settings.focusAutoStartNextPhase)
        } else {
            remainingSeconds = remaining
        }
    }

    private func advancePhase(now: Date, autoStart: Bool) {
        if phase == .focus {
            completedSessions += 1
            phase = .shortBreak
        } else {
            phase = .focus
        }
        remainingSeconds = totalPhaseDuration
        if autoStart {
            deadline = now.addingTimeInterval(remainingSeconds)
            isRunning = true
            startTicker()
        } else {
            deadline = nil
            isRunning = false
            tickerTask?.cancel()
            tickerTask = nil
        }
        persist()
    }

    private func startTicker() {
        tickerTask?.cancel()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self else { return }
                self.reconcile()
            }
        }
    }

    private func loadState() {
        if let saved = JSONStore.load(PersistedFocusState.self, from: stateURL) {
            self.phase = saved.phase
            self.completedSessions = saved.completedSessions
            if saved.isRunning, let savedDeadline = saved.deadline {
                let now = Date()
                let rem = savedDeadline.timeIntervalSince(now)
                if rem > 0 {
                    self.isRunning = true
                    self.deadline = savedDeadline
                    self.remainingSeconds = rem
                } else {
                    self.isRunning = false
                    self.deadline = nil
                    self.remainingSeconds = 0
                    advancePhase(now: now, autoStart: settings.focusAutoStartNextPhase)
                }
            } else {
                self.isRunning = false
                self.deadline = nil
                self.remainingSeconds = saved.remainingSeconds > 0 ? saved.remainingSeconds : totalPhaseDuration
            }
        } else {
            self.remainingSeconds = totalPhaseDuration
        }
    }

    private func persist() {
        let state = PersistedFocusState(
            phase: phase,
            isRunning: isRunning,
            deadline: deadline,
            remainingSeconds: remainingSeconds,
            completedSessions: completedSessions
        )
        try? JSONStore.save(state, to: stateURL)
    }
}
