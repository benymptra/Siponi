import SwiftUI
import RenggangCore

struct FocusView: View {
    @Bindable var focus: FocusService
    @Bindable var settings: AppSettings

    var body: some View {
        let isFocus = focus.phase == .focus
        let accent = isFocus ? NotchPalette.amber : NotchPalette.mint

        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    NotchSegmentControl(
                        options: [FocusPhase.focus, FocusPhase.shortBreak],
                        selection: Binding(
                            get: { focus.phase },
                            set: { focus.selectPhase($0) }
                        ),
                        label: \.label,
                        accent: accent
                    )
                    Spacer()
                    Text("\(focus.completedSessions) sesi selesai")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }

                HStack(alignment: .center, spacing: 20) {
                    Text(focus.formattedRemaining)
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(accent)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            NotchPillButton(
                                title: focus.isRunning ? "Jeda" : "Mulai",
                                icon: focus.isRunning ? "pause.fill" : "play.fill",
                                tint: accent,
                                isProminent: true
                            ) {
                                focus.toggleStartPause()
                            }
                            NotchCircleButton(icon: "arrow.counterclockwise", size: 30, helpText: "Reset") {
                                focus.reset()
                            }
                            NotchCircleButton(icon: "forward.end.fill", size: 30, helpText: "Lewati Fase") {
                                focus.skipPhase()
                            }
                            NotchCircleButton(
                                icon: "repeat",
                                size: 30,
                                isActive: settings.focusAutoStartNextPhase,
                                activeTint: accent,
                                helpText: "Mulai fase berikutnya otomatis"
                            ) {
                                settings.focusAutoStartNextPhase.toggle()
                            }
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.12)).frame(height: 5)
                                Capsule().fill(accent).frame(width: max(6, geo.size.width * focus.progress), height: 5)
                            }
                        }
                        .frame(height: 6)
                    }
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)

            NotchVerticalHairline()

            VStack(alignment: .leading, spacing: 10) {
                Text("Konfigurasi Pomodoro")
                    .font(.system(size: 12.5, weight: .bold))

                durationRow(
                    title: "Durasi Fokus",
                    value: settings.focusDurationMinutes,
                    unit: "mnt",
                    accent: NotchPalette.amber,
                    onDecrement: { focus.setCurrentPhaseDuration(minutes: max(5, settings.focusDurationMinutes - 5)) },
                    onIncrement: { focus.setCurrentPhaseDuration(minutes: min(90, settings.focusDurationMinutes + 5)) }
                )

                durationRow(
                    title: "Durasi Jeda",
                    value: settings.breakDurationMinutes,
                    unit: "mnt",
                    accent: NotchPalette.mint,
                    onDecrement: { settings.breakDurationMinutes = max(1, settings.breakDurationMinutes - 1) },
                    onIncrement: { settings.breakDurationMinutes = min(30, settings.breakDurationMinutes + 1) }
                )

                NotchToggleRow(
                    title: "Mulai fase otomatis",
                    isOn: $settings.focusAutoStartNextPhase,
                    accent: accent
                )
                .padding(.top, 2)

                Spacer(minLength: 0)
            }
            .frame(width: 260)
        }
        .padding(.vertical, 4)
    }

    private func durationRow(
        title: String,
        value: Int,
        unit: String,
        accent: Color,
        onDecrement: @escaping () -> Void,
        onIncrement: @escaping () -> Void
    ) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
            Spacer()
            NotchCircleButton(icon: "minus", size: 22, action: onDecrement)
            Text("\(value) \(unit)")
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundStyle(accent)
                .frame(width: 54)
            NotchCircleButton(icon: "plus", size: 22, action: onIncrement)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

extension FocusPhase: Identifiable {
    public var id: String { rawValue }
}
