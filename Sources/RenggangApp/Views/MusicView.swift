import SwiftUI
import AppKit
import UniformTypeIdentifiers
import RenggangCore

struct MusicView: View {
    @Bindable var music: MusicService
    @State private var showPasteSheet = false
    @State private var pastedLyricsDraft = ""

    var body: some View {
        let isSpotify = music.selectedProvider == .spotify
        let accent = isSpotify ? NotchPalette.spotifyGreen : Color.pink

        HStack(spacing: 16) {
            if music.displayMode == .player || music.displayMode == .playerAndLyrics {
                playerColumn(accent: accent, isSpotify: isSpotify)
                    .frame(width: music.displayMode == .player ? nil : 300)
                    .frame(maxWidth: music.displayMode == .player ? .infinity : 300, maxHeight: .infinity)
            }

            if music.displayMode == .playerAndLyrics {
                NotchVerticalHairline()
            }

            if music.displayMode == .playerAndLyrics || music.displayMode == .lyricsOnly {
                lyricsColumn(accent: accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .overlay {
            HStack(spacing: 0) {
                Button("") { music.displayMode = .player }.keyboardShortcut("1", modifiers: .command)
                Button("") { music.displayMode = .playerAndLyrics }.keyboardShortcut("2", modifiers: .command)
                Button("") { music.displayMode = .lyricsOnly }.keyboardShortcut("3", modifiers: .command)
            }
            .frame(width: 0, height: 0)
            .opacity(0)
        }
        .sheet(isPresented: $showPasteSheet) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Tempel Lirik (.txt atau .lrc)")
                    .font(.headline)
                TextEditor(text: $pastedLyricsDraft)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(width: 420, height: 220)
                HStack {
                    Spacer()
                    NotchPillButton(title: "Batal") { showPasteSheet = false }
                    NotchPillButton(title: "Simpan", tint: accent, isProminent: true) {
                        music.saveLyrics(pastedLyricsDraft)
                        showPasteSheet = false
                    }
                }
            }
            .padding(16)
            .preferredColorScheme(.dark)
        }
    }

    private func playerColumn(accent: Color, isSpotify: Bool) -> some View {
        let track = music.currentTrack
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                NotchSegmentControl(
                    options: MusicProvider.allCases,
                    selection: Binding(
                        get: { music.selectedProvider },
                        set: { music.switchProvider(to: $0) }
                    ),
                    label: \.displayName,
                    accent: accent
                )

                NotchSegmentControl(
                    options: MusicDisplayMode.allCases,
                    selection: $music.displayMode,
                    label: \.label,
                    accent: .white
                )

                Spacer()

                NotchPillButton(
                    title: isSpotify ? "Hubungkan" : "Hubungkan",
                    icon: "link"
                ) {
                    music.connectDesktopPlayer()
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isSpotify
                                ? [Color(red: 0.2, green: 0.45, blue: 0.62), Color(red: 0.85, green: 0.65, blue: 0.45)]
                                : [.pink.opacity(0.85), .purple.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(track.isEmpty ? "Tidak ada pemutaran aktif" : track.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(track.isEmpty ? "Buka \(music.selectedProvider.displayName) lalu klik Hubungkan" : "\(track.artist) • \(track.album)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        NotchCircleButton(icon: "backward.fill", size: 30) { music.previousTrack() }
                        NotchCircleButton(icon: track.isPlaying ? "pause.fill" : "play.fill", size: 34, isActive: true, activeTint: accent) {
                            music.playPause()
                        }
                        NotchCircleButton(icon: "forward.fill", size: 30) { music.nextTrack() }
                    }
                    .padding(.top, 4)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Text(formatTime(track.position))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
                GeometryReader { geo in
                    let ratio = track.duration > 0 ? min(1, max(0, track.position / track.duration)) : 0
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.14)).frame(height: 4)
                        Capsule().fill(.white).frame(width: max(6, geo.size.width * ratio), height: 4)
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 10)
                Text(formatTime(track.duration))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(.vertical, 4)
    }

    private func lyricsColumn(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if music.displayMode == .lyricsOnly {
                    NotchSegmentControl(
                        options: MusicDisplayMode.allCases,
                        selection: $music.displayMode,
                        label: \.label,
                        accent: .white
                    )
                } else {
                    Text("Lirik")
                        .font(.system(size: 12.5, weight: .bold))
                }
                if music.currentLyricsIsSynced {
                    Text("LRC")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(NotchPalette.darkText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(NotchPalette.mint, in: Capsule())
                }
                Spacer()
                NotchPillButton(title: "Tempel", icon: "doc.on.clipboard") {
                    pastedLyricsDraft = NSPasteboard.general.string(forType: .string) ?? ""
                    showPasteSheet = true
                }
                NotchPillButton(title: "Impor .lrc", icon: "square.and.arrow.down") {
                    importLyricsDialog()
                }
            }

            let lines = music.currentLyricsLines
            if lines.isEmpty {
                VStack(spacing: 6) {
                    Text("Belum ada lirik untuk lagu ini")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                    Text("Tempel teks lirik atau impor berkas .txt / .lrc.")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .notchCard()
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 6) {
                            let activeIdx = music.activeLyricLineIndex
                            ForEach(Array(lines.enumerated()), id: \.element.id) { idx, line in
                                Text(line.text)
                                    .font(.system(size: activeIdx == idx ? 14 : 12, weight: activeIdx == idx ? .bold : .regular))
                                    .foregroundStyle(activeIdx == idx ? .white : .white.opacity(0.55))
                                    .id(idx)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                    }
                    .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .onChange(of: music.activeLyricLineIndex) { _, newIdx in
                        if let newIdx {
                            withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(newIdx, anchor: .center) }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func importLyricsDialog() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            try? music.importLyricsFile(from: url)
        }
    }

    private func formatTime(_ secs: TimeInterval) -> String {
        let total = max(0, Int(secs))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
