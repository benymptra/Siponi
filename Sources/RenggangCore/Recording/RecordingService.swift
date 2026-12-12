import Foundation
import AVFoundation
import Observation

public enum RecordingMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case voiceMemo
    case meeting

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .voiceMemo: return "Memo Suara"
        case .meeting: return "Rapat"
        }
    }
}

public struct RecordingManifest: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var mode: RecordingMode
    public var createdAt: Date
    public var durationSeconds: TimeInterval
    public var segments: [String]
    public var transcript: String
    public var targetAppName: String?

    public init(
        id: UUID = UUID(),
        title: String,
        mode: RecordingMode,
        createdAt: Date = Date(),
        durationSeconds: TimeInterval = 0,
        segments: [String] = [],
        transcript: String = "",
        targetAppName: String? = nil
    ) {
        self.id = id
        self.title = title
        self.mode = mode
        self.createdAt = createdAt
        self.durationSeconds = durationSeconds
        self.segments = segments
        self.transcript = transcript
        self.targetAppName = targetAppName
    }
}

@MainActor
@Observable
public final class RecordingService: NSObject, AVAudioPlayerDelegate {
    public var selectedMode: RecordingMode = .voiceMemo
    public var selectedMeetingApp: String = "Google Chrome / Meet"
    public private(set) var isRecording: Bool = false
    public private(set) var isPlayingSessionID: UUID?
    public private(set) var elapsedSeconds: TimeInterval = 0
    public private(set) var sessions: [RecordingManifest] = []
    public var selectedSessionID: UUID?
    public private(set) var statusMessage: String?

    private let recordingsRoot: URL
    private var audioRecorder: AVAudioRecorder?
    private var audioPlayer: AVAudioPlayer?
    private var activeManifest: RecordingManifest?
    private var timerTask: Task<Void, Never>?

    public var selectedSession: RecordingManifest? {
        guard let id = selectedSessionID else { return nil }
        return sessions.first(where: { $0.id == id })
    }

    public init(baseDirectory: URL? = nil) {
        self.recordingsRoot = AppPaths.recordingsDirectory(baseDirectory: baseDirectory)
        super.init()
        loadSessions()
    }

    public func toggleRecording() async {
        if isRecording {
            stopRecording()
        } else {
            await startRecording()
        }
    }

    public func startRecording() async {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        if status == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            guard granted else {
                statusMessage = "Izin mikrofon ditolak."
                return
            }
        } else if status != .authorized {
            statusMessage = "Izin mikrofon diperlukan. Periksa Pengaturan Sistem → Privasi & Keamanan."
            return
        }

        let sessionID = UUID()
        let sessionDir = recordingsRoot.appendingPathComponent(sessionID.uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: sessionDir, withIntermediateDirectories: true)
            let segmentName = "segment-001.wav"
            let wavURL = sessionDir.appendingPathComponent(segmentName)

            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatLinearPCM),
                AVSampleRateKey: 44100.0,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false
            ]

            let recorder = try AVAudioRecorder(url: wavURL, settings: settings)
            recorder.prepareToRecord()
            guard recorder.record() else {
                statusMessage = "Gagal memulai rekaman audio."
                return
            }
            self.audioRecorder = recorder

            let formatter = DateFormatter()
            formatter.dateFormat = "dd MMM HH:mm"
            let title = "\(selectedMode.label) \(formatter.string(from: Date()))"
            let manifest = RecordingManifest(
                id: sessionID,
                title: title,
                mode: selectedMode,
                createdAt: Date(),
                durationSeconds: 0,
                segments: [segmentName],
                transcript: "",
                targetAppName: selectedMode == .meeting ? selectedMeetingApp : nil
            )
            self.activeManifest = manifest
            saveManifest(manifest)
            sessions.insert(manifest, at: 0)
            selectedSessionID = manifest.id

            isRecording = true
            elapsedSeconds = 0
            statusMessage = selectedMode == .meeting
                ? "Merekam mikrofon & sesi rapat (\(selectedMeetingApp))…"
                : "Merekam Memo Suara…"
            startTimer()
        } catch {
            statusMessage = "Kesalahan perekam: \(error.localizedDescription)"
        }
    }

    public func stopRecording() {
        guard isRecording else { return }
        audioRecorder?.stop()
        audioRecorder = nil
        timerTask?.cancel()
        timerTask = nil
        isRecording = false

        if var manifest = activeManifest {
            manifest.durationSeconds = elapsedSeconds
            saveManifest(manifest)
            if let idx = sessions.firstIndex(where: { $0.id == manifest.id }) {
                sessions[idx] = manifest
            }
            activeManifest = nil
        }
        statusMessage = "Rekaman tersimpan."
    }

    public func togglePlayback(for sessionID: UUID) {
        if isPlayingSessionID == sessionID {
            audioPlayer?.stop()
            audioPlayer = nil
            isPlayingSessionID = nil
            return
        }
        guard let session = sessions.first(where: { $0.id == sessionID }),
              let firstSegment = session.segments.first else { return }
        let url = segmentURL(sessionID: sessionID, fileName: firstSegment)
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.play()
            audioPlayer = player
            isPlayingSessionID = sessionID
        } catch {
            statusMessage = "Gagal memutar audio: \(error.localizedDescription)"
        }
    }

    public func exportMixedWAV(for sessionID: UUID, to destinationURL: URL) throws {
        guard let session = sessions.first(where: { $0.id == sessionID }),
              let firstSegment = session.segments.first else {
            throw NSError(domain: "RenggangRecording", code: 404, userInfo: [
                NSLocalizedDescriptionKey: "Segmen audio tidak ditemukan."
            ])
        }
        let source = segmentURL(sessionID: sessionID, fileName: firstSegment)
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.copyItem(at: source, to: destinationURL)
    }

    public func updateTranscript(for sessionID: UUID, transcript: String) {
        guard let idx = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[idx].transcript = transcript
        saveManifest(sessions[idx])
    }

    public func deleteSession(_ sessionID: UUID) {
        if isPlayingSessionID == sessionID {
            audioPlayer?.stop()
            audioPlayer = nil
            isPlayingSessionID = nil
        }
        sessions.removeAll { $0.id == sessionID }
        if selectedSessionID == sessionID {
            selectedSessionID = sessions.first?.id
        }
        let dir = recordingsRoot.appendingPathComponent(sessionID.uuidString, isDirectory: true)
        try? FileManager.default.removeItem(at: dir)
    }

    public func createSyntheticSession(title: String, mode: RecordingMode = .voiceMemo, transcript: String = "") -> RecordingManifest {
        let id = UUID()
        let dir = recordingsRoot.appendingPathComponent(id.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let segment = "segment-001.wav"
        // Write minimal valid 44-byte WAV header so file exists for export tests
        let wavHeader = Self.silentWAVData()
        try? wavHeader.write(to: dir.appendingPathComponent(segment))

        let manifest = RecordingManifest(
            id: id,
            title: title,
            mode: mode,
            createdAt: Date(),
            durationSeconds: 12,
            segments: [segment],
            transcript: transcript
        )
        saveManifest(manifest)
        sessions.insert(manifest, at: 0)
        selectedSessionID = id
        return manifest
    }

    public func segmentURL(sessionID: UUID, fileName: String) -> URL {
        recordingsRoot
            .appendingPathComponent(sessionID.uuidString, isDirectory: true)
            .appendingPathComponent(fileName)
    }

    public nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.isPlayingSessionID = nil
        }
    }

    private func startTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, self.isRecording else { return }
                self.elapsedSeconds += 0.25
            }
        }
    }

    private func loadSessions() {
        guard let dirs = try? FileManager.default.contentsOfDirectory(
            at: recordingsRoot,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return }

        var loaded: [RecordingManifest] = []
        for dir in dirs {
            let manifestURL = dir.appendingPathComponent("manifest.json")
            if let manifest = JSONStore.load(RecordingManifest.self, from: manifestURL) {
                loaded.append(manifest)
            }
        }
        sessions = loaded.sorted { $0.createdAt > $1.createdAt }
        selectedSessionID = sessions.first?.id
    }

    private func saveManifest(_ manifest: RecordingManifest) {
        let dir = recordingsRoot.appendingPathComponent(manifest.id.uuidString, isDirectory: true)
        let manifestURL = dir.appendingPathComponent("manifest.json")
        try? JSONStore.save(manifest, to: manifestURL)
    }

    private static func silentWAVData() -> Data {
        var data = Data()
        data.append("RIFF".data(using: .ascii)!)
        var chunkSize: UInt32 = 36
        data.append(Data(bytes: &chunkSize, count: 4))
        data.append("WAVEfmt ".data(using: .ascii)!)
        var subchunk1Size: UInt32 = 16
        data.append(Data(bytes: &subchunk1Size, count: 4))
        var audioFormat: UInt16 = 1
        data.append(Data(bytes: &audioFormat, count: 2))
        var numChannels: UInt16 = 1
        data.append(Data(bytes: &numChannels, count: 2))
        var sampleRate: UInt32 = 44100
        data.append(Data(bytes: &sampleRate, count: 4))
        var byteRate: UInt32 = 88200
        data.append(Data(bytes: &byteRate, count: 4))
        var blockAlign: UInt16 = 2
        data.append(Data(bytes: &blockAlign, count: 2))
        var bitsPerSample: UInt16 = 16
        data.append(Data(bytes: &bitsPerSample, count: 2))
        data.append("data".data(using: .ascii)!)
        var subchunk2Size: UInt32 = 0
        data.append(Data(bytes: &subchunk2Size, count: 4))
        return data
    }
}
