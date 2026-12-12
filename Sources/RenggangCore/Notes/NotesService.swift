import Foundation
import Observation

public struct NoteItem: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var body: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String = "",
        body: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let firstLine = body
            .split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return firstLine.isEmpty ? "Catatan Tanpa Judul" : String(firstLine.prefix(48))
    }

    public func toMarkdown() -> String {
        let header = "# \(displayTitle)\n\n"
        return header + body
    }
}

@MainActor
@Observable
public final class NotesService {
    public private(set) var notes: [NoteItem] = []
    public var selectedNoteID: UUID?
    public var searchQuery: String = ""
    public var lastSaveError: String?
    public private(set) var pendingDraft: NoteItem?

    private let storeURL: URL

    public var filteredNotes: [NoteItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return notes }
        return notes.filter {
            $0.title.lowercased().contains(q) || $0.body.lowercased().contains(q)
        }
    }

    public var selectedNote: NoteItem? {
        guard let id = selectedNoteID else { return nil }
        return notes.first(where: { $0.id == id })
    }

    public init(baseDirectory: URL? = nil) {
        self.storeURL = AppPaths.fileURL("notes.json", baseDirectory: baseDirectory)
        load()
    }

    @discardableResult
    public func createNote(title: String = "", body: String = "") -> NoteItem {
        let note = NoteItem(title: title, body: body)
        notes.insert(note, at: 0)
        selectedNoteID = note.id
        save(draftOnFailure: note)
        return note
    }

    public func updateNote(id: UUID, title: String, body: String) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[idx].title = title
        notes[idx].body = body
        notes[idx].updatedAt = Date()
        let updated = notes[idx]
        notes.sort { $0.updatedAt > $1.updatedAt }
        save(draftOnFailure: updated)
    }

    public func deleteNote(id: UUID) {
        notes.removeAll { $0.id == id }
        if selectedNoteID == id {
            selectedNoteID = notes.first?.id
        }
        save(draftOnFailure: nil)
    }

    public func exportMarkdown(for noteID: UUID, to destinationURL: URL) throws {
        guard let note = notes.first(where: { $0.id == noteID }) else { return }
        try note.toMarkdown().write(to: destinationURL, atomically: true, encoding: .utf8)
    }

    private func load() {
        if let loaded = JSONStore.load([NoteItem].self, from: storeURL) {
            notes = loaded.sorted { $0.updatedAt > $1.updatedAt }
            selectedNoteID = notes.first?.id
        } else {
            let welcome = NoteItem(
                title: "Selamat Datang di Renggang",
                body: "Gunakan ⌥ ⇧ N kapan saja untuk membuka Quick Note.\nCatatan tersimpan otomatis secara lokal dan dapat diekspor ke Markdown."
            )
            notes = [welcome]
            selectedNoteID = welcome.id
            save(draftOnFailure: welcome)
        }
    }

    private func save(draftOnFailure: NoteItem?) {
        do {
            try JSONStore.save(notes, to: storeURL)
            lastSaveError = nil
            pendingDraft = nil
        } catch {
            lastSaveError = error.localizedDescription
            if let draftOnFailure {
                pendingDraft = draftOnFailure
            }
        }
    }
}
