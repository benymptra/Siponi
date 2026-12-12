import SwiftUI
import AppKit
import UniformTypeIdentifiers
import RenggangCore

struct PrompterView: View {
    @Bindable var prompter: PrompterService
    let isRecorderUsingMic: Bool
    @State private var isEditing = false
    @State private var editTitle = ""
    @State private var editContent = ""

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(prompter.scripts) { script in
                        Button(script.title) {
                            prompter.selectedScriptID = script.id
                        }
                    }
                    Divider()
                    Button("Naskah Baru") {
                        _ = prompter.createScript()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(prompter.selectedScript?.title ?? "Pilih Naskah")
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(NotchPalette.cardFillStrong, in: Capsule())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                NotchSegmentControl(
                    options: PrompterMode.allCases,
                    selection: $prompter.mode,
                    label: \.label,
                    accent: NotchPalette.amber
                )

                HStack(spacing: 4) {
                    NotchCircleButton(icon: "minus", size: 22) {
                        prompter.setSpeed(prompter.speedMultiplier - 0.2)
                    }
                    Text(String(format: "%.1f×", prompter.speedMultiplier))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(NotchPalette.amber)
                        .frame(width: 34)
                    NotchCircleButton(icon: "plus", size: 22) {
                        prompter.setSpeed(prompter.speedMultiplier + 0.2)
                    }
                }

                Spacer()

                NotchPillButton(title: isEditing ? "Selesai" : "Edit", icon: isEditing ? "checkmark" : "pencil") {
                    if isEditing, let current = prompter.selectedScript {
                        prompter.updateScript(id: current.id, title: editTitle, content: editContent)
                    } else if let current = prompter.selectedScript {
                        editTitle = current.title
                        editContent = current.content
                    }
                    isEditing.toggle()
                }

                NotchPillButton(title: "Impor .txt", icon: "square.and.arrow.down") {
                    importScriptDialog()
                }

                NotchPillButton(
                    title: prompter.isPlaying ? "Jeda" : "Mulai",
                    icon: prompter.isPlaying ? "pause.fill" : "play.fill",
                    tint: NotchPalette.amber,
                    isProminent: true
                ) {
                    prompter.togglePlayPause(isRecorderUsingMic: isRecorderUsingMic)
                }

                NotchCircleButton(icon: "arrow.counterclockwise", size: 28, helpText: "Kembali ke awal (⌘R)") {
                    prompter.resetToTop()
                }
                .keyboardShortcut("r", modifiers: .command)
            }

            if let msg = prompter.voiceStatusMessage {
                Text(msg)
                    .font(.system(size: 10.5))
                    .foregroundStyle(NotchPalette.amber)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if isEditing {
                VStack(spacing: 6) {
                    NotchInputField(placeholder: "Judul Naskah", text: $editTitle)
                    TextEditor(text: $editContent)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            } else {
                ZStack(alignment: .top) {
                    GeometryReader { _ in
                        Text(prompter.selectedScript?.content ?? "Pilih atau buat naskah.")
                            .font(.system(size: 17, weight: .semibold))
                            .lineSpacing(6)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white.opacity(0.95))
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 44)
                            .padding(.top, 18)
                            .offset(y: -prompter.scrollOffset)
                    }
                    .clipped()

                    Rectangle()
                        .fill(NotchPalette.amber.opacity(0.32))
                        .frame(height: 1.5)
                        .padding(.top, 38)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .notchCard(padding: 6)
            }
        }
        .padding(.vertical, 2)
        .overlay {
            HStack(spacing: 0) {
                Button("") { prompter.togglePlayPause(isRecorderUsingMic: isRecorderUsingMic) }.keyboardShortcut(.space, modifiers: [])
                Button("") { prompter.nudge(by: -32) }.keyboardShortcut(.upArrow, modifiers: [])
                Button("") { prompter.nudge(by: 32) }.keyboardShortcut(.downArrow, modifiers: [])
            }
            .frame(width: 0, height: 0)
            .opacity(0)
        }
    }

    private func importScriptDialog() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            try? prompter.importScript(from: url)
        }
    }
}
