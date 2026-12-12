import Foundation
import Speech
import Observation

@MainActor
@Observable
public final class TranscriptionService {
    public private(set) var isTranscribing: Bool = false
    public private(set) var statusMessage: String?

    public var isOnDeviceSpeechSupported: Bool {
        if #available(macOS 26.0, *) {
            return true
        }
        return false
    }

    public init() {}

    public func transcribe(audioURL: URL, localeIdentifier: String = "id-ID") async -> String? {
        guard isOnDeviceSpeechSupported else {
            statusMessage = "Transkripsi di perangkat memerlukan macOS 26+. Gunakan impor .txt atau tempel teks."
            return nil
        }

        let auth = await requestSpeechAuthorization()
        guard auth == .authorized else {
            statusMessage = "Izin Speech Recognition belum diberikan."
            return nil
        }

        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)),
              recognizer.isAvailable else {
            statusMessage = "Model bahasa \(localeIdentifier) belum siap di perangkat ini."
            return nil
        }

        isTranscribing = true
        statusMessage = "Mentranskripsi audio di perangkat…"
        defer { isTranscribing = false }

        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        request.shouldReportPartialResults = false

        return await withCheckedContinuation { continuation in
            var resumed = false
            recognizer.recognitionTask(with: request) { result, error in
                guard !resumed else { return }
                if let error {
                    resumed = true
                    Task { @MainActor in
                        self.statusMessage = "Transkripsi gagal: \(error.localizedDescription)"
                    }
                    continuation.resume(returning: nil)
                } else if let result, result.isFinal {
                    resumed = true
                    Task { @MainActor in
                        self.statusMessage = "Transkripsi selesai."
                    }
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }

    public func importTranscriptText(from url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    private func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }
}
