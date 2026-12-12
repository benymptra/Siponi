import SwiftUI
import UniformTypeIdentifiers
import RenggangCore

struct PanelRootView: View {
    @Bindable var container: AppContainer

    private let dockTabs: [PanelTab] = [
        .home, .music, .calendar, .tray, .prompter, .focus, .prayer, .mirror, .recording, .multica
    ]

    var body: some View {
        Group {
            if container.panel.presentation.isOpen {
                expandedNotchLayout
            } else {
                compactPill
            }
        }
        .preferredColorScheme(.dark)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleFileDrop(providers)
        }
    }

    private var compactPill: some View {
        HStack(spacing: 8) {
            if container.recording.isRecording {
                HStack(spacing: 4) {
                    Circle()
                        .fill(.red)
                        .frame(width: 7, height: 7)
                    Text("REC")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(.red)
                }
            } else if container.focus.isRunning {
                HStack(spacing: 4) {
                    Image(systemName: "timer")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(NotchPalette.amber)
                    Text(container.focus.formattedRemaining)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                }
            } else if container.music.currentTrack.isPlaying {
                HStack(spacing: 4) {
                    Image(systemName: "waveform")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(NotchPalette.spotifyGreen)
                    Text(container.music.currentTrack.title)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                }
            } else {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 34, height: 4)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .notchSurface(useLiquidGlass: container.settings.useLiquidGlass, bottomRadius: 14)
        .contentShape(Rectangle())
        .onTapGesture {
            container.panel.expand()
        }
        .accessibilityLabel("Buka Panel Renggang")
    }

    private var expandedNotchLayout: some View {
        VStack(spacing: 10) {
            // Main dark obsidian notch body
            VStack(spacing: 0) {
                topUtilityRow
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                if let bubble = container.panel.reminderBubbleText {
                    HStack(spacing: 8) {
                        Image(systemName: "moon.stars.fill")
                            .foregroundStyle(.teal)
                        Text(bubble)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white)
                        Spacer()
                        Button {
                            container.panel.dismissReminderBubble()
                            container.prayer.activeReminderMessage = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.teal.opacity(0.22), in: RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
                }

                activeTabContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .notchSurface(useLiquidGlass: container.settings.useLiquidGlass, bottomRadius: 22)

            // Floating bottom dock pill (centered below the notch body)
            floatingBottomDock
                .padding(.bottom, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var topUtilityRow: some View {
        HStack(spacing: 8) {
            if container.recording.isRecording {
                Button {
                    container.selectTab(.recording)
                } label: {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(.red)
                            .frame(width: 6, height: 6)
                        Text("REC")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.red.opacity(0.22), in: Capsule())
                    .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
            }

            if container.panel.selectedTab != .home {
                Text(container.panel.selectedTab.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }

            Spacer()

            utilityCircleButton(
                symbol: "square.and.pencil",
                isActive: container.panel.selectedTab == .notes,
                activeColor: NotchPalette.amber,
                helpText: "Quick Note (⌥ ⇧ N)"
            ) {
                container.selectTab(.notes)
            }

            utilityCircleButton(
                symbol: container.panel.presentation == .pinned ? "pin.fill" : "pin",
                isActive: container.panel.presentation == .pinned,
                activeColor: NotchPalette.amber,
                helpText: container.panel.presentation == .pinned ? "Lepas Pin Panel" : "Sematkan Panel"
            ) {
                container.panel.togglePinned()
            }

            utilityCircleButton(
                symbol: "gearshape",
                isActive: container.panel.selectedTab == .settings,
                activeColor: .white,
                helpText: "Pengaturan"
            ) {
                container.selectTab(.settings)
            }
        }
    }

    private func utilityCircleButton(
        symbol: String,
        isActive: Bool,
        activeColor: Color,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isActive ? activeColor : .white.opacity(0.65))
                .frame(width: 26, height: 26)
                .background(
                    Circle()
                        .fill(isActive ? activeColor.opacity(0.18) : Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .help(helpText)
    }

    private var floatingBottomDock: some View {
        HStack(spacing: 4) {
            ForEach(dockTabs) { tab in
                let isSelected = container.panel.selectedTab == tab
                Button {
                    container.selectTab(tab)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: dockSymbol(for: tab))
                            .font(.system(size: 12, weight: .medium))
                        if isSelected {
                            Text(tab.title)
                                .font(.system(size: 12, weight: .semibold))
                        }
                    }
                    .padding(.horizontal, isSelected ? 12 : 9)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(isSelected ? Color.white.opacity(0.16) : Color.clear)
                    )
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.6))
                }
                .buttonStyle(.plain)
                .help(tab.title)
                .accessibilityLabel(tab.title)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(Color(red: 0.13, green: 0.14, blue: 0.18).opacity(0.94))
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
        )
    }

    private func dockSymbol(for tab: PanelTab) -> String {
        switch tab {
        case .home: return "sparkles"
        case .music: return "play.fill"
        case .calendar: return "calendar"
        case .tray: return "tray.fill"
        case .prompter: return "text.quote"
        case .focus: return "timer"
        case .prayer: return "moon.stars"
        case .mirror: return "camera"
        case .recording: return "waveform"
        case .multica: return "paperplane"
        case .notes: return "square.and.pencil"
        case .settings: return "gearshape"
        }
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch container.panel.selectedTab {
        case .home:
            HomeView(container: container)
        case .calendar:
            CalendarView(agenda: container.agenda)
        case .focus:
            FocusView(focus: container.focus, settings: container.settings)
        case .music:
            MusicView(music: container.music)
        case .notes:
            QuickNoteView(notes: container.notes)
        case .tray:
            TrayView(tray: container.tray)
        case .prompter:
            PrompterView(prompter: container.prompter, isRecorderUsingMic: container.recording.isRecording)
        case .mirror:
            MirrorView(mirror: container.mirror)
        case .prayer:
            PrayerView(prayer: container.prayer, settings: container.settings)
        case .recording:
            RecordingView(
                recording: container.recording,
                transcription: container.transcription,
                onSendToMultica: { session in
                    _ = container.multica.createDraft(
                        from: session,
                        title: session.title,
                        text: session.transcript.isEmpty ? "Ringkasan sesi \(session.title)" : session.transcript
                    )
                    container.selectTab(.multica)
                }
            )
        case .multica:
            MulticaView(multica: container.multica, settings: container.settings)
        case .settings:
            SettingsView(container: container)
        }
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    if let data = item as? Data,
                       let url = URL(dataRepresentation: data, relativeTo: nil) {
                        Task { @MainActor in
                            container.tray.enqueueFile(url)
                            container.selectTab(.tray)
                            container.panel.expand(to: .tray)
                        }
                    }
                }
            }
        }
        return handled
    }
}
