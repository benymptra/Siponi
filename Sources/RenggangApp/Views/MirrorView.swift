import SwiftUI
import AVFoundation
import RenggangCore

struct CameraPreviewNSView: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        previewLayer.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1))
        view.layer = previewLayer
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let previewLayer = nsView.layer as? AVCaptureVideoPreviewLayer {
            previewLayer.frame = nsView.bounds
        }
    }
}

struct MirrorView: View {
    @Bindable var mirror: MirrorService

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                if mirror.isRunning {
                    CameraPreviewNSView(session: mirror.session)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                        )
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 28))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(mirror.errorMessage ?? "Pratinjau Cermin siap diaktifkan")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 320)
                        NotchPillButton(title: "Aktifkan Kamera", icon: "camera.fill", tint: NotchPalette.sky, isProminent: true) {
                            Task { await mirror.startPreview() }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .notchCard()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            NotchVerticalHairline()

            VStack(alignment: .leading, spacing: 8) {
                Text("Cermin Kamera")
                    .font(.system(size: 13, weight: .bold))
                Text("Pratinjau langsung tepat di bawah kamera MacBook untuk memeriksa tampilan sebelum rapat.")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(mirror.isRunning ? NotchPalette.mint : Color.white.opacity(0.25))
                        .frame(width: 7, height: 7)
                    Text(mirror.isRunning ? "Kamera aktif" : "Kamera berhenti")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                }
                Text("Kamera berhenti otomatis saat panel ditutup.")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .frame(width: 210, alignment: .leading)
        }
        .padding(.vertical, 2)
        .onAppear {
            Task { await mirror.startPreview() }
        }
        .onDisappear {
            mirror.stopPreview()
        }
    }
}
