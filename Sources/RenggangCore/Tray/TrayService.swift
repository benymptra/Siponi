import Foundation
import Observation

public enum TrayDestinationKind: String, Codable, CaseIterable, Sendable {
    case localDefault
    case iCloudDrive
    case oneDrive
    case googleDrive
    case custom

    public var label: String {
        switch self {
        case .localDefault: return "Folder Lokal (TrayFiles)"
        case .iCloudDrive: return "iCloud Drive"
        case .oneDrive: return "OneDrive"
        case .googleDrive: return "Google Drive"
        case .custom: return "Folder Kustom"
        }
    }
}

public struct TrayDestination: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var kind: TrayDestinationKind
    public var path: String

    public init(id: UUID = UUID(), name: String, kind: TrayDestinationKind, path: String) {
        self.id = id
        self.name = name
        self.kind = kind
        self.path = path
    }

    public var url: URL {
        URL(fileURLWithPath: path, isDirectory: true)
    }
}

public enum TrayTransferStatus: String, Codable, Equatable, Sendable {
    case pending
    case copying
    case completed
    case cancelled
    case failed
}

public struct TrayTransferItem: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let fileName: String
    public let sourcePath: String
    public var destinationPath: String?
    public var destinationLabel: String
    public var status: TrayTransferStatus
    public var progress: Double
    public var errorMessage: String?
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        fileName: String,
        sourcePath: String,
        destinationPath: String? = nil,
        destinationLabel: String,
        status: TrayTransferStatus = .pending,
        progress: Double = 0,
        errorMessage: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.fileName = fileName
        self.sourcePath = sourcePath
        self.destinationPath = destinationPath
        self.destinationLabel = destinationLabel
        self.status = status
        self.progress = progress
        self.errorMessage = errorMessage
        self.createdAt = createdAt
    }
}

public struct TextClipItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let createdAt: Date

    public init(id: UUID = UUID(), text: String, createdAt: Date = Date()) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
    }
}

public enum TraySubView: String, CaseIterable, Identifiable, Sendable {
    case files
    case textClips

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .files: return "Berkas"
        case .textClips: return "Klip Teks"
        }
    }
}

@MainActor
@Observable
public final class TrayService {
    public var activeSubView: TraySubView = .files
    public private(set) var destinations: [TrayDestination] = []
    public var activeDestinationID: UUID?
    public private(set) var transfers: [TrayTransferItem] = []
    public private(set) var textClips: [TextClipItem] = []

    private let destinationsURL: URL
    private let transfersURL: URL
    private var runningTasks: [UUID: Task<Void, Never>] = [:]

    public var activeDestination: TrayDestination {
        if let id = activeDestinationID, let found = destinations.first(where: { $0.id == id }) {
            return found
        }
        return destinations.first ?? TrayDestination(
            name: "Folder Lokal (TrayFiles)",
            kind: .localDefault,
            path: AppPaths.defaultTrayDirectory().path
        )
    }

    public init(baseDirectory: URL? = nil) {
        self.destinationsURL = AppPaths.fileURL("tray-destinations.json", baseDirectory: baseDirectory)
        self.transfersURL = AppPaths.fileURL("tray-transfers.json", baseDirectory: baseDirectory)
        loadDestinations(baseDirectory: baseDirectory)
        loadTransfers()
    }

    public func selectDestination(_ id: UUID) {
        activeDestinationID = id
        persistDestinations()
    }

    public func addCustomDestination(url: URL) {
        let dest = TrayDestination(name: url.lastPathComponent, kind: .custom, path: url.path)
        destinations.append(dest)
        activeDestinationID = dest.id
        persistDestinations()
    }

    public func enqueueFiles(_ urls: [URL]) {
        for url in urls {
            enqueueFile(url)
        }
    }

    @discardableResult
    public func enqueueFile(_ sourceURL: URL) -> TrayTransferItem {
        let dest = activeDestination
        let item = TrayTransferItem(
            fileName: sourceURL.lastPathComponent,
            sourcePath: sourceURL.path,
            destinationLabel: dest.name,
            status: .copying,
            progress: 0.15
        )
        transfers.insert(item, at: 0)
        persistTransfers()
        startCopyTask(for: item, destinationDir: dest.url)
        return item
    }

    public func cancelTransfer(_ id: UUID) {
        runningTasks[id]?.cancel()
        runningTasks[id] = nil
        if let idx = transfers.firstIndex(where: { $0.id == id }) {
            transfers[idx].status = .cancelled
            persistTransfers()
        }
    }

    public func retryTransfer(_ id: UUID) {
        guard let idx = transfers.firstIndex(where: { $0.id == id }) else { return }
        let dest = activeDestination
        transfers[idx].status = .copying
        transfers[idx].progress = 0.15
        transfers[idx].errorMessage = nil
        transfers[idx].destinationLabel = dest.name
        let item = transfers[idx]
        persistTransfers()
        startCopyTask(for: item, destinationDir: dest.url)
    }

    public func addTextClip(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        textClips.insert(TextClipItem(text: trimmed), at: 0)
    }

    public func removeTextClip(_ id: UUID) {
        textClips.removeAll { $0.id == id }
    }

    private func startCopyTask(for item: TrayTransferItem, destinationDir: URL) {
        let id = item.id
        let sourceURL = URL(fileURLWithPath: item.sourcePath)
        let task = Task { [weak self] in
            let result: Result<URL, Error> = await Task.detached(priority: .utility) {
                Self.copyWithStaging(sourceURL: sourceURL, destinationDir: destinationDir)
            }.value

            guard let self, !Task.isCancelled else { return }
            if let idx = self.transfers.firstIndex(where: { $0.id == id }) {
                switch result {
                case .success(let finalURL):
                    self.transfers[idx].status = .completed
                    self.transfers[idx].progress = 1.0
                    self.transfers[idx].destinationPath = finalURL.path
                    self.transfers[idx].errorMessage = nil
                case .failure(let error):
                    self.transfers[idx].status = .failed
                    self.transfers[idx].errorMessage = error.localizedDescription
                }
                self.persistTransfers()
            }
            self.runningTasks[id] = nil
        }
        runningTasks[id] = task
    }

    /// Uses NSFileCoordinator + `.renggang-part` staging and resolves filename collisions without removing source.
    public nonisolated static func copyWithStaging(sourceURL: URL, destinationDir: URL) -> Result<URL, Error> {
        let fm = FileManager.default
        guard fm.fileExists(atPath: sourceURL.path) else {
            return .failure(NSError(domain: "RenggangTray", code: 404, userInfo: [
                NSLocalizedDescriptionKey: "Berkas sumber tidak ditemukan."
            ]))
        }
        do {
            try fm.createDirectory(at: destinationDir, withIntermediateDirectories: true)
            let finalURL = availableDestinationURL(for: sourceURL.lastPathComponent, in: destinationDir)
            let stagingURL = destinationDir.appendingPathComponent(".\(UUID().uuidString).renggang-part")

            var coordError: NSError?
            var copyError: Error?
            var didExecute = false
            let coordinator = NSFileCoordinator(filePresenter: nil)
            coordinator.coordinate(readingItemAt: sourceURL, options: [], writingItemAt: finalURL, options: .forReplacing, error: &coordError) { readURL, writeURL in
                didExecute = true
                do {
                    try fm.copyItem(at: readURL, to: stagingURL)
                    try fm.moveItem(at: stagingURL, to: writeURL)
                } catch {
                    try? fm.removeItem(at: stagingURL)
                    copyError = error
                }
            }
            if !didExecute && coordError != nil {
                // Fallback staged copy when filecoordinationd is unavailable (e.g. sandboxed test runner)
                try fm.copyItem(at: sourceURL, to: stagingURL)
                try fm.moveItem(at: stagingURL, to: finalURL)
                return .success(finalURL)
            }
            if let coordError { return .failure(coordError) }
            if let copyError { return .failure(copyError) }
            return .success(finalURL)
        } catch {
            return .failure(error)
        }
    }

    private nonisolated static func availableDestinationURL(for fileName: String, in directory: URL) -> URL {
        let fm = FileManager.default
        let candidate = directory.appendingPathComponent(fileName)
        if !fm.fileExists(atPath: candidate.path) {
            return candidate
        }
        let ext = candidate.pathExtension
        let stem = candidate.deletingPathExtension().lastPathComponent
        var counter = 2
        while true {
            let nextName = ext.isEmpty ? "\(stem) (\(counter))" : "\(stem) (\(counter)).\(ext)"
            let nextURL = directory.appendingPathComponent(nextName)
            if !fm.fileExists(atPath: nextURL.path) {
                return nextURL
            }
            counter += 1
        }
    }

    private func loadDestinations(baseDirectory: URL?) {
        if let saved = JSONStore.load([TrayDestination].self, from: destinationsURL), !saved.isEmpty {
            destinations = saved
            activeDestinationID = saved.first?.id
            return
        }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let defaultLocal = TrayDestination(
            name: TrayDestinationKind.localDefault.label,
            kind: .localDefault,
            path: AppPaths.defaultTrayDirectory(baseDirectory: baseDirectory).path
        )
        let iCloud = TrayDestination(
            name: TrayDestinationKind.iCloudDrive.label,
            kind: .iCloudDrive,
            path: home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/Renggang").path
        )
        let oneDrive = TrayDestination(
            name: TrayDestinationKind.oneDrive.label,
            kind: .oneDrive,
            path: home.appendingPathComponent("Library/CloudStorage/OneDrive-Personal/Renggang").path
        )
        let gDrive = TrayDestination(
            name: TrayDestinationKind.googleDrive.label,
            kind: .googleDrive,
            path: home.appendingPathComponent("Library/CloudStorage/GoogleDrive/My Drive/Renggang").path
        )
        destinations = [defaultLocal, iCloud, oneDrive, gDrive]
        activeDestinationID = defaultLocal.id
        persistDestinations()
    }

    private func persistDestinations() {
        try? JSONStore.save(destinations, to: destinationsURL)
    }

    private func loadTransfers() {
        if let saved = JSONStore.load([TrayTransferItem].self, from: transfersURL) {
            transfers = saved
        }
    }

    private func persistTransfers() {
        try? JSONStore.save(Array(transfers.prefix(50)), to: transfersURL)
    }
}
