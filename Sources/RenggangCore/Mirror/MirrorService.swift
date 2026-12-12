import Foundation
import AVFoundation
import Observation

private final class SessionBox: @unchecked Sendable {
    let session: AVCaptureSession
    init(_ session: AVCaptureSession) { self.session = session }
}

@MainActor
@Observable
public final class MirrorService {
    public private(set) var authorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    public private(set) var isRunning: Bool = false
    public private(set) var errorMessage: String?

    public let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.renggang.mirror.session")
    private var isConfigured = false

    public init() {}

    public func startPreview() async {
        authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
        if authorizationStatus == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authorizationStatus = granted ? .authorized : .denied
        }
        guard authorizationStatus == .authorized else {
            errorMessage = "Izin kamera belum diberikan. Buka Pengaturan Sistem → Privasi & Keamanan → Kamera."
            return
        }

        if !isConfigured {
            configureSession()
        }
        guard isConfigured else { return }

        if !session.isRunning {
            let box = SessionBox(session)
            await withCheckedContinuation { continuation in
                sessionQueue.async {
                    box.session.startRunning()
                    continuation.resume()
                }
            }
        }
        isRunning = session.isRunning
        errorMessage = nil
    }

    public func stopPreview() {
        guard session.isRunning else {
            isRunning = false
            return
        }
        let box = SessionBox(session)
        sessionQueue.async {
            box.session.stopRunning()
        }
        isRunning = false
    }

    private func configureSession() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .medium

        guard let device = AVCaptureDevice.default(for: .video) else {
            errorMessage = "Kamera tidak ditemukan pada perangkat ini."
            return
        }
        do {
            let input = try AVCaptureDeviceInput(device: device)
            if session.canAddInput(input) {
                session.addInput(input)
                isConfigured = true
            }
        } catch {
            errorMessage = "Gagal menyiapkan kamera: \(error.localizedDescription)"
        }
    }
}
