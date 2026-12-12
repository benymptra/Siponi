import SwiftUI
import RenggangCore

struct MulticaView: View {
    @Bindable var multica: MulticaService
    @Bindable var settings: AppSettings

    @State private var patInput = ""

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("Koneksi Multica")
                        .font(.system(size: 12.5, weight: .bold))
                    Spacer()
                    Text(multica.hasPAT ? "Terhubung" : "Belum ada PAT")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(multica.hasPAT ? NotchPalette.mint : .white.opacity(0.5))
                }

                HStack(spacing: 6) {
                    NotchInputField(placeholder: "Personal Access Token (PAT)", text: $patInput, isSecure: true)
                    NotchPillButton(title: "Simpan", tint: NotchPalette.purple, isProminent: true) {
                        try? multica.savePAT(patInput)
                        patInput = ""
                    }
                }

                NotchInputField(placeholder: "Workspace ID (X-Workspace-ID)", text: $settings.multicaWorkspaceID)
                NotchInputField(placeholder: "Agent ID", text: $settings.multicaAgentID)
                NotchInputField(placeholder: "API URL (https://api.multica.ai)", text: $settings.multicaAPIBaseURL)

                Spacer(minLength: 0)
            }
            .frame(width: 265)

            NotchVerticalHairline()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Pratinjau & Riwayat Kiriman")
                        .font(.system(size: 12.5, weight: .bold))
                    Spacer()
                    NotchPillButton(title: "Draf Baru", icon: "plus") {
                        _ = multica.createDraft(
                            from: nil,
                            title: "Issue Baru",
                            text: "Tulis ringkasan atau tindak lanjut rapat untuk dikirim ke Multica."
                        )
                    }
                }

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 6) {
                        if multica.submissions.isEmpty {
                            Text("Belum ada kiriman Multica. Buat draf baru atau kirim dari tab Rekam.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.5))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        } else {
                            ForEach(multica.submissions) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(item.title)
                                            .font(.system(size: 12, weight: .bold))
                                        Spacer()
                                        statusChip("Issue: \(item.issueStatus.rawValue)", color: NotchPalette.purple)
                                        statusChip("Agent: \(item.agentRunStatus.rawValue)", color: NotchPalette.sky)
                                    }

                                    Text(item.approvedText)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.75))
                                        .lineLimit(2)

                                    if let err = item.errorMessage {
                                        Text(err)
                                            .font(.system(size: 10))
                                            .foregroundStyle(NotchPalette.amber)
                                    }

                                    if item.issueStatus == .draft || item.issueStatus == .failed {
                                        NotchPillButton(title: "Setujui & Kirim", icon: "paperplane.fill", tint: NotchPalette.purple, isProminent: true) {
                                            Task { await multica.submitApprovedDraft(item.id) }
                                        }
                                    }
                                }
                                .padding(10)
                                .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.vertical, 2)
    }

    private func statusChip(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.18), in: Capsule())
    }
}
