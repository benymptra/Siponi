import SwiftUI
import AppKit
import UniformTypeIdentifiers
import RenggangCore

struct RecordingView: View {
    @Bindable var recording: RecordingService
    @Bindable var transcription: TranscriptionService
    let onSendToMultica: (RecordingManifest) -> Void

    @State private var transcriptDraft = ""

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    NotchSegmentControl(
                        options: RecordingMode.allCases,
                        selection: $recording.selectedMode,
                        label: \.label,
                        accent: NotchPalette.amber
                    )
                    Spacer()
                    if recording.isRecording {
                        Text(formatDuration(recording.elapsedSeconds))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.red)
                    }
                }

                if recording.selectedMode == .meeting {
                    NotchInputField(placeholder: "Aplikasi rapat (Google Meet / Zoom)", text: $recording.selectedMeetingApp)
                }

                NotchPillButton(
                    title: recording.isRecording ? "Hentikan Rekaman (⌥⇧R)" : "Mulai Rekam",
                    icon: recording.isRecording ? "stop.fill" : "record.circle",
                    tint: recording.isRecording ? .red : NotchPalette.amber,
                    isProminent: true
                ) {
                    Task { await recording.toggleRecording() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(recording.sessions) { session in
                            let isSelected = recording.selectedSessionID == session.id
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(isSelected ? NotchPalette.amber : Color.clear)
                                    .frame(width: 3, height: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(session.title)
                                        .font(.system(size: 11, weight: .semibold))
                                        .lineLimit(1)
                                    Text("\(session.mode.label) · \(formatDuration(session.durationSeconds))")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.white.opacity(0.5))
                                }
                                Spacer()
                                NotchCircleButton(
                                    icon: recording.isPlayingSessionID == session.id ? "stop.fill" : "play.fill",
                                    size: 24
                                ) {
                                    recording.togglePlayback(for: session.id)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSelected ? NotchPalette.cardFillStrong : NotchPalette.cardFill)
                            )
                            .onTapGesture {
                                recording.selectedSessionID = session.id
                                transcriptDraft = session.transcript
                            }
                        }
                    }
                }
            }
            .frame(width: 265)

            NotchVerticalHairline()

            VStack(alignment: .leading, spacing: 8) {
                if let session = recording.selectedSession {
                    HStack(spacing: 6) {
                        Text("Transkrip")
                            .font(.system(size: 12.5, weight: .bold))
                        Spacer()
                        NotchPillButton(title: "Transkripsi", icon: "waveform") {
                            Task {
                                if let seg = session.segments.first {
                                    let url = recording.segmentURL(sessionID: session.id, fileName: seg)
                                    if let text = await transcription.transcribe(audioURL: url) {
                                        transcriptDraft = text
                                        recording.updateTranscript(for: session.id, transcript: text)
                                    }
                                }
                            }
                        }
                        NotchPillButton(title: "Impor .txt", icon: "square.and.arrow.down") {
                            importTranscript(for: session.id)
                        }
                        NotchPillButton(title: "WAV", icon: "arrow.down.doc") {
                            exportWAV(for: session)
                        }
                        NotchPillButton(title: "Multica", icon: "paperplane.fill", tint: NotchPalette.purple, isProminent: true) {
                            onSendToMultica(session)
                        }
                    }

                    if let msg = transcription.statusMessage ?? recording.statusMessage {
                        Text(msg)
                            .font(.system(size: 10))
                            .foregroundStyle(NotchPalette.amber)
                    }

                    TextEditor(text: $transcriptDraft)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.9))
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .onChange(of: transcriptDraft) { _, newValue in
                            recording.updateTranscript(for: session.id, transcript: newValue)
                        }
                } else {
                    Text("Rekam Memo Suara atau Rapat untuk memutar, mengekspor WAV, atau menyusun transkrip.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .notchCard()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.vertical, 2)
        .onAppear {
            transcriptDraft = recording.selectedSession?.transcript ?? ""
        }
    }

    private func importTranscript(for sessionID: UUID) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText]
        if panel.runModal() == .OK, let url = panel.url,
           let text = try? transcription.importTranscriptText(from: url) {
            transcriptDraft = text
            recording.updateTranscript(for: sessionID, transcript: text)
        }
    }

    private func exportWAV(for session: RecordingManifest) {
        let savePanel = NSSavePanel()
        savePanel.nameFieldStringValue = "\(session.title).wav"
        savePanel.allowedContentTypes = [.wav]
        if savePanel.runModal() == .OK, let url = savePanel.url {
            try? recording.exportMixedWAV(for: session.id, to: url)
        }
    }

    private func formatDuration(_ secs: TimeInterval) -> String {
        let total = Int(secs)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
