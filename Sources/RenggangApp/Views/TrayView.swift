import SwiftUI
import AppKit
import RenggangCore

struct TrayView: View {
    @Bindable var tray: TrayService

    var body: some View {
        HStack(spacing: 16) {
            // Left controls & destinations
            VStack(alignment: .leading, spacing: 10) {
                NotchSegmentControl(
                    options: TraySubView.allCases,
                    selection: $tray.activeSubView,
                    label: \.label,
                    accent: NotchPalette.sky
                )

                if tray.activeSubView == .files {
                    Text("Tujuan Tray")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 4) {
                            ForEach(tray.destinations) { dest in
                                let isSelected = tray.activeDestination.id == dest.id
                                Button {
                                    tray.selectDestination(dest.id)
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(isSelected ? NotchPalette.sky : Color.white.opacity(0.2))
                                            .frame(width: 6, height: 6)
                                        Text(dest.name)
                                            .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                                            .foregroundStyle(isSelected ? .white : .white.opacity(0.7))
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(isSelected ? NotchPalette.sky.opacity(0.18) : NotchPalette.cardFill)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: 6) {
                        NotchPillButton(title: "Pilih Berkas", icon: "plus", tint: NotchPalette.sky, isProminent: true) {
                            pickFiles()
                        }
                        NotchPillButton(title: "Kustom…", icon: "folder") {
                            chooseCustomFolder()
                        }
                    }
                } else {
                    Text("Klip Teks Sesi")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("Tekan ⌘V untuk menyimpan teks clipboard selama sesi aplikasi berjalan.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    NotchPillButton(title: "Simpan Clipboard (⌘V)", icon: "doc.on.clipboard", tint: NotchPalette.sky, isProminent: true) {
                        pasteFromClipboard()
                    }
                }
            }
            .frame(width: 230)

            NotchVerticalHairline()

            // Right list
            Group {
                if tray.activeSubView == .files {
                    filesListColumn
                } else {
                    textClipsColumn
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.vertical, 2)
        .overlay {
            Button("") { pasteFromClipboard() }
                .keyboardShortcut("v", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
        }
    }

    private var filesListColumn: some View {
        Group {
            if tray.transfers.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 24))
                        .foregroundStyle(NotchPalette.sky)
                    Text("Seret berkas ke panel notch atau tekan ⌘V dari Finder")
                        .font(.system(size: 12, weight: .semibold))
                    Text(tray.activeDestination.path)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .notchCard()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 6) {
                        ForEach(tray.transfers) { item in
                            HStack(spacing: 10) {
                                Image(systemName: iconName(for: item.status))
                                    .foregroundStyle(iconColor(for: item.status))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.fileName)
                                        .font(.system(size: 12, weight: .semibold))
                                        .lineLimit(1)
                                    Text("\(item.destinationLabel) · \(item.errorMessage ?? item.status.rawValue)")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.55))
                                        .lineLimit(1)
                                }
                                Spacer()
                                if item.status == .copying {
                                    NotchPillButton(title: "Batal") { tray.cancelTransfer(item.id) }
                                } else if item.status == .failed || item.status == .cancelled {
                                    NotchPillButton(title: "Coba Lagi") { tray.retryTransfer(item.id) }
                                } else if item.status == .completed, let dest = item.destinationPath {
                                    NotchPillButton(title: "Finder", icon: "folder") {
                                        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: dest)])
                                    }
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var textClipsColumn: some View {
        Group {
            if tray.textClips.isEmpty {
                Text("Belum ada klip teks tersimpan.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .notchCard()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 6) {
                        ForEach(tray.textClips) { clip in
                            HStack(spacing: 10) {
                                Text(clip.text)
                                    .font(.system(size: 11.5))
                                    .lineLimit(2)
                                Spacer()
                                NotchPillButton(title: "Salin", icon: "doc.on.doc") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(clip.text, forType: .string)
                                }
                                NotchCircleButton(icon: "trash", size: 24) {
                                    tray.removeTextClip(clip.id)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            tray.enqueueFiles(panel.urls)
        }
    }

    private func chooseCustomFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            tray.addCustomDestination(url: url)
        }
    }

    private func pasteFromClipboard() {
        let pb = NSPasteboard.general
        if tray.activeSubView == .files,
           let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            tray.enqueueFiles(urls)
        } else if let text = pb.string(forType: .string), !text.isEmpty {
            tray.addTextClip(text)
            if tray.activeSubView == .files {
                tray.activeSubView = .textClips
            }
        }
    }

    private func iconName(for status: TrayTransferStatus) -> String {
        switch status {
        case .completed: return "checkmark.circle.fill"
        case .copying, .pending: return "arrow.triangle.2.circlepath.circle.fill"
        case .cancelled: return "xmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private func iconColor(for status: TrayTransferStatus) -> Color {
        switch status {
        case .completed: return NotchPalette.mint
        case .copying, .pending: return NotchPalette.sky
        case .cancelled: return .gray
        case .failed: return .red
        }
    }
}
