import Foundation
import IOKit.ps
import CoreAudio
import AudioToolbox
import Observation

public struct BatteryMetrics: Equatable, Sendable {
    public let percentage: Int
    public let isCharging: Bool
    public let isAvailable: Bool

    public init(percentage: Int, isCharging: Bool, isAvailable: Bool) {
        self.percentage = percentage
        self.isCharging = isCharging
        self.isAvailable = isAvailable
    }

    public static let unavailable = BatteryMetrics(percentage: 0, isCharging: false, isAvailable: false)
}

public struct CodexQuotaMetrics: Equatable, Sendable {
    public let remainingPercent: Int?
    public let windowDescription: String
    public let isAvailable: Bool

    public init(remainingPercent: Int?, windowDescription: String, isAvailable: Bool) {
        self.remainingPercent = remainingPercent
        self.windowDescription = windowDescription
        self.isAvailable = isAvailable
    }

    public static let unavailable = CodexQuotaMetrics(
        remainingPercent: nil,
        windowDescription: "Tanpa data",
        isAvailable: false
    )
}

@MainActor
@Observable
public final class SystemMetricsService {
    public private(set) var battery: BatteryMetrics = .unavailable
    public private(set) var codexQuota: CodexQuotaMetrics = .unavailable
    public private(set) var audioVolumePercent: Int = 50
    public private(set) var isAudioMuted: Bool = false

    private var refreshTask: Task<Void, Never>?

    public init(autoRefresh: Bool = true) {
        refreshBattery()
        refreshAudioVolumeSync()
        if autoRefresh {
            startPeriodicRefresh()
        }
    }

    public func refreshBattery() {
        battery = Self.readBatteryMetrics()
    }

    public func refreshAudioVolumeSync() {
        let result = Self.readCoreAudioVolume()
        audioVolumePercent = result.volume
        isAudioMuted = result.muted
    }

    public func setAudioVolume(_ percent: Int) {
        let clamped = min(100, max(0, percent))
        guard clamped != audioVolumePercent else { return }
        audioVolumePercent = clamped
        isAudioMuted = clamped == 0
        Self.writeCoreAudioVolume(clamped)
    }

    public func refreshCodexQuota() async {
        let metrics = await Task.detached(priority: .utility) {
            Self.probeCodexCLI()
        }.value
        codexQuota = metrics
    }

    private func startPeriodicRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.refreshBattery()
                self.refreshAudioVolumeSync()
                await self.refreshCodexQuota()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    public nonisolated static func readBatteryMetrics() -> BatteryMetrics {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              let first = sources.first,
              let desc = IOPSGetPowerSourceDescription(snapshot, first)?.takeUnretainedValue() as? [String: Any] else {
            return .unavailable
        }
        let current = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
        let maxCap = desc[kIOPSMaxCapacityKey as String] as? Int ?? 100
        let isCharging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
        let pct = maxCap > 0 ? Int(round(Double(current) / Double(maxCap) * 100.0)) : current
        return BatteryMetrics(percentage: min(100, max(0, pct)), isCharging: isCharging, isAvailable: true)
    }

    private nonisolated static func probeCodexCLI() -> CodexQuotaMetrics {
        let candidatePaths = [
            "/opt/homebrew/bin/codex",
            "/usr/local/bin/codex",
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/codex").path
        ]
        guard candidatePaths.contains(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return .unavailable
        }
        return .unavailable
    }

    private nonisolated static func defaultOutputDeviceID() -> AudioDeviceID {
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        return deviceID
    }

    private nonisolated static func readCoreAudioVolume() -> (volume: Int, muted: Bool) {
        let deviceID = defaultOutputDeviceID()
        guard deviceID != kAudioObjectUnknown else { return (50, false) }

        var volume: Float32 = 0.5
        var volSize = UInt32(MemoryLayout<Float32>.size)
        var volAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let volStatus = AudioObjectGetPropertyData(deviceID, &volAddress, 0, nil, &volSize, &volume)

        var muteVal: UInt32 = 0
        var muteSize = UInt32(MemoryLayout<UInt32>.size)
        var muteAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let muteStatus = AudioObjectGetPropertyData(deviceID, &muteAddress, 0, nil, &muteSize, &muteVal)

        let pct = volStatus == noErr ? Int(round(volume * 100.0)) : 50
        let muted = (muteStatus == noErr && muteVal != 0) || pct == 0
        return (min(100, max(0, pct)), muted)
    }

    private nonisolated static func writeCoreAudioVolume(_ percent: Int) {
        let deviceID = defaultOutputDeviceID()
        guard deviceID != kAudioObjectUnknown else { return }

        var volume = Float32(min(100, max(0, percent))) / 100.0
        let volSize = UInt32(MemoryLayout<Float32>.size)
        var volAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(deviceID, &volAddress, 0, nil, volSize, &volume)

        var muteVal: UInt32 = (percent == 0) ? 1 : 0
        let muteSize = UInt32(MemoryLayout<UInt32>.size)
        var muteAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(deviceID, &muteAddress, 0, nil, muteSize, &muteVal)
    }
}
