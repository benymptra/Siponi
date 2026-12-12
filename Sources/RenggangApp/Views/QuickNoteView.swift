import SwiftUI
import AppKit
import UniformTypeIdentifiers
import RenggangCore

struct QuickNoteView: View {
    @Bindable var notes: NotesService
    @State private var draftTitle = ""
    @State private var draftBody = ""

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    NotchInputField(placeholder: "Cari catatan…", text: $notes.searchQuery)
                    NotchCircleButton(icon: "plus", size: 28, isActive: true, activeTint: NotchPalette.amber, helpText: "Catatan Baru") {
                        let created = notes.createNote()
                        syncDraft(from: created)
                    }
                }

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(notes.filteredNotes) { item in
                            let isSelected = notes.selectedNoteID == item.id
                            Button {
                                notes.selectedNoteID = item.id
                                syncDraft(from: item)
                            } label: {
                                HStack(spacing: 8) {
                                    RoundedRectangle(cornerRadius: 1.5)
                                        .fill(isSelected ? NotchPalette.amber : Color.clear)
                                        .frame(width: 3, height: 22)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.displayTitle)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(isSelected ? .white : .white.opacity(0.8))
                                            .lineLimit(1)
                                        Text(item.updatedAt, style: .time)
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.white.opacity(0.45))
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(isSelected ? NotchPalette.cardFillStrong : NotchPalette.cardFill)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(width: 230)

            NotchVerticalHairline()

            VStack(spacing: 8) {
                if let current = notes.selectedNote {
                    HStack(spacing: 8) {
                        TextField("Judul catatan", text: $draftTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .onChange(of: draftTitle) { _, newValue in
                                notes.updateNote(id: current.id, title: newValue, body: draftBody)
                            }
                        Spacer()
                        NotchPillButton(title: "Ekspor .md", icon: "square.and.arrow.up") {
                            exportMarkdownDialog(noteID: current.id, suggestedName: current.displayTitle)
                        }
                        NotchCircleButton(icon: "trash", size: 26, helpText: "Hapus Catatan") {
                            notes.deleteNote(id: current.id)
                            syncDraft(from: notes.selectedNote)
                        }
                    }

                    Rectangle().fill(NotchPalette.divider).frame(height: 1)

                    TextEditor(text: $draftBody)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.92))
                        .scrollContentBackground(.hidden)
                        .onChange(of: draftBody) { _, newValue in
                            notes.updateNote(id: current.id, title: draftTitle, body: newValue)
                        }

                    if let err = notes.lastSaveError {
                        Text("Draf dipertahankan di memori: \(err)")
                            .font(.system(size: 10))
                            .foregroundStyle(NotchPalette.amber)
                    }
                } else {
                    Text("Pilih atau buat catatan baru.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.vertical, 2)
        .onAppear {
            syncDraft(from: notes.selectedNote)
        }
    }

    private func syncDraft(from note: NoteItem?) {
        draftTitle = note?.title ?? ""
        draftBody = note?.body ?? ""
    }

    private func exportMarkdownDialog(noteID: UUID, suggestedName: String) {
        let savePanel = NSSavePanel()
        savePanel.nameFieldStringValue = "\(suggestedName).md"
        savePanel.allowedContentTypes = [.plainText]
        if savePanel.runModal() == .OK, let url = savePanel.url {
            try? notes.exportMarkdown(for: noteID, to: url)
        }
    }
}
