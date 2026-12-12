import Foundation
import Observation

public enum PrompterMode: String, CaseIterable, Identifiable, Sendable {
    case scroll
    case voice

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .scroll: return "Scroll"
        case .voice: return "Voice"
        }
    }
}

public struct PrompterScript: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var content: String
    public var updatedAt: Date

    public init(id: UUID = UUID(), title: String, content: String, updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.content = content
        self.updatedAt = updatedAt
    }
}

@MainActor
@Observable
public final class PrompterService {
    public private(set) var scripts: [PrompterScript] = []
    public var selectedScriptID: UUID?
    public var mode: PrompterMode = .scroll
    public var speedMultiplier: Double = 1.0 // 0.5x - 3.0x
    public var isPlaying: Bool = false
    public var scrollOffset: Double = 0
    public var voiceStatusMessage: String?

    private let storeURL: URL
    private var scrollTask: Task<Void, Never>?

    public var selectedScript: PrompterScript? {
        guard let id = selectedScriptID else { return nil }
        return scripts.first(where: { $0.id == id })
    }

    public var isVoiceSupportedOnCurrentOS: Bool {
        if #available(macOS 26.0, *) {
            return true
        }
        return false
    }

    public init(baseDirectory: URL? = nil) {
        self.storeURL = AppPaths.fileURL("prompter-scripts.json", baseDirectory: baseDirectory)
        load()
    }

    @discardableResult
    public func createScript(title: String = "Naskah Baru", content: String = "") -> PrompterScript {
        let script = PrompterScript(title: title, content: content)
        scripts.insert(script, at: 0)
        selectedScriptID = script.id
        persist()
        return script
    }

    public func updateScript(id: UUID, title: String, content: String) {
        guard let idx = scripts.firstIndex(where: { $0.id == id }) else { return }
        scripts[idx].title = title
        scripts[idx].content = content
        scripts[idx].updatedAt = Date()
        persist()
    }

    public func deleteScript(id: UUID) {
        scripts.removeAll { $0.id == id }
        if selectedScriptID == id {
            selectedScriptID = scripts.first?.id
        }
        persist()
    }

    public func importScript(from url: URL) throws {
        let content = try String(contentsOf: url, encoding: .utf8)
        let title = url.deletingPathExtension().lastPathComponent
        createScript(title: title, content: content)
    }

    public func setSpeed(_ value: Double) {
        speedMultiplier = min(3.0, max(0.5, value))
    }

    public func togglePlayPause(isRecorderUsingMic: Bool = false) {
        if isPlaying {
            pause()
        } else {
            play(isRecorderUsingMic: isRecorderUsingMic)
        }
    }

    public func play(isRecorderUsingMic: Bool = false) {
        if mode == .voice {
            if isRecorderUsingMic {
                voiceStatusMessage = "Mikrofon sedang dipakai perekam. Gunakan mode Scroll."
                mode = .scroll
            } else if !isVoiceSupportedOnCurrentOS {
                voiceStatusMessage = "Mode Voice memerlukan macOS 26+. Beralih ke mode Scroll."
                mode = .scroll
            } else {
                voiceStatusMessage = "Mendengarkan ucapan di perangkat…"
            }
        }
        isPlaying = true
        startScrollLoop()
    }

    public func pause() {
        isPlaying = false
        scrollTask?.cancel()
        scrollTask = nil
    }

    public func nudge(by delta: Double) {
        scrollOffset = max(0, scrollOffset + delta)
    }

    public func resetToTop() {
        pause()
        scrollOffset = 0
    }

    private func startScrollLoop() {
        scrollTask?.cancel()
        scrollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard let self, self.isPlaying else { return }
                let pixelsPerTick = 1.6 * self.speedMultiplier
                self.scrollOffset += pixelsPerTick
            }
        }
    }

    private func load() {
        if let loaded = JSONStore.load([PrompterScript].self, from: storeURL), !loaded.isEmpty {
            scripts = loaded
            selectedScriptID = loaded.first?.id
        } else {
            let sample = PrompterScript(
                title: "Pembukaan Presentasi",
                content: "Halo semuanya, selamat datang di sesi demo hari ini.\n\nDengan Renggang Prompter, Anda bisa membaca naskah tepat di bawah kamera MacBook sehingga kontak mata tetap terjaga secara alami.\n\nTekan Spasi untuk memulai atau menjeda guliran, gunakan panah atas/bawah untuk menggeser manual, dan ⌘ R untuk kembali ke awal."
            )
            scripts = [sample]
            selectedScriptID = sample.id
            persist()
        }
    }

    private func persist() {
        try? JSONStore.save(scripts, to: storeURL)
    }
}
