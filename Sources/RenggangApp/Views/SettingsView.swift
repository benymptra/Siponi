import SwiftUI
import RenggangCore

struct SettingsView: View {
    @Bindable var container: AppContainer

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Left: Panel & Appearance
            VStack(alignment: .leading, spacing: 8) {
                Text("Panel & Tampilan")
                    .font(.system(size: 12.5, weight: .bold))

                NotchToggleRow(
                    title: "Hover otomatis di notch",
                    isOn: Binding(
                        get: { container.settings.hoverEnabled },
                        set: { container.settings.hoverEnabled = $0 }
                    )
                )

                NotchToggleRow(
                    title: "Pill untuk layar tanpa notch",
                    isOn: Binding(
                        get: { container.settings.showNonNotchPill },
                        set: { container.settings.showNonNotchPill = $0 }
                    )
                )

                NotchToggleRow(
                    title: "Liquid Glass (macOS 26+)",
                    isOn: Binding(
                        get: { container.settings.useLiquidGlass },
                        set: { container.settings.useLiquidGlass = $0 }
                    )
                )

                NotchToggleRow(
                    title: "Buka otomatis saat login",
                    isOn: Binding(
                        get: { container.settings.launchAtLogin },
                        set: { container.applyLaunchAtLogin($0) }
                    )
                )

                HStack(spacing: 10) {
                    Text(String(format: "Buka %.2fs", container.settings.hoverOpenDelay))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.65))
                    Slider(value: Binding(
                        get: { container.settings.hoverOpenDelay },
                        set: { container.settings.hoverOpenDelay = $0 }
                    ), in: 0.05...0.8, step: 0.05)
                    .tint(NotchPalette.amber)

                    Text(String(format: "Tutup %.2fs", container.settings.hoverCloseDelay))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.65))
                    Slider(value: Binding(
                        get: { container.settings.hoverCloseDelay },
                        set: { container.settings.hoverCloseDelay = $0 }
                    ), in: 0.1...1.2, step: 0.05)
                    .tint(NotchPalette.amber)
                }
                .padding(.top, 2)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)

            NotchVerticalHairline()

            // Middle: Global HotKeys
            VStack(alignment: .leading, spacing: 8) {
                Text("Pintasan Global")
                    .font(.system(size: 12.5, weight: .bold))

                hotkeyRow("Buka / Tutup Panel", container.settings.togglePanelHotKey.displayString)
                hotkeyRow("Quick Note", container.settings.quickNoteHotKey.displayString)
                hotkeyRow("Hentikan Rekaman", container.settings.stopRecordingHotKey.displayString)

                Spacer(minLength: 0)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Renggang v2.1.6 (Build 10)")
                        .font(.system(size: 11, weight: .semibold))
                    Text("com.siponi.app · Beny Machmud Putra")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .frame(width: 235)

            NotchVerticalHairline()

            // Right: Spotify Connect
            VStack(alignment: .leading, spacing: 8) {
                Text("Spotify Connect")
                    .font(.system(size: 12.5, weight: .bold))

                NotchToggleRow(
                    title: "Aktifkan Connect",
                    isOn: Binding(
                        get: { container.settings.spotifyConnectEnabled },
                        set: { container.settings.spotifyConnectEnabled = $0 }
                    ),
                    accent: NotchPalette.spotifyGreen
                )

                NotchInputField(
                    placeholder: "Spotify Client ID",
                    text: Binding(
                        get: { container.settings.spotifyClientID },
                        set: { container.settings.spotifyClientID = $0 }
                    )
                )

                Text("PKCE Redirect:\n\(MusicService.spotifyRedirectURI)")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))

                Spacer(minLength: 0)
            }
            .frame(width: 215)
        }
        .padding(.vertical, 2)
    }

    private func hotkeyRow(_ title: String, _ shortcut: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.8))
            Spacer()
            Text(shortcut)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(NotchPalette.amber)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(NotchPalette.amber.opacity(0.15), in: Capsule())
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
