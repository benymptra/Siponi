import Foundation
import Observation

public enum MulticaIssueStatus: String, Codable, Equatable, Sendable {
    case draft
    case submitting
    case created
    case ambiguous
    case failed
}

public enum MulticaAgentRunStatus: String, Codable, Equatable, Sendable {
    case idle
    case queued
    case running
    case completed
    case failed
}

public struct MulticaSubmission: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let localReferenceID: String
    public let recordingSessionID: UUID?
    public var title: String
    public var approvedText: String
    public var workspaceID: String
    public var agentID: String
    public var issueID: String?
    public var issueStatus: MulticaIssueStatus
    public var agentRunStatus: MulticaAgentRunStatus
    public var errorMessage: String?
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        localReferenceID: String = UUID().uuidString,
        recordingSessionID: UUID? = nil,
        title: String,
        approvedText: String,
        workspaceID: String,
        agentID: String,
        issueID: String? = nil,
        issueStatus: MulticaIssueStatus = .draft,
        agentRunStatus: MulticaAgentRunStatus = .idle,
        errorMessage: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.localReferenceID = localReferenceID
        self.recordingSessionID = recordingSessionID
        self.title = title
        self.approvedText = approvedText
        self.workspaceID = workspaceID
        self.agentID = agentID
        self.issueID = issueID
        self.issueStatus = issueStatus
        self.agentRunStatus = agentRunStatus
        self.errorMessage = errorMessage
        self.createdAt = createdAt
    }
}

@MainActor
@Observable
public final class MulticaService {
    public private(set) var submissions: [MulticaSubmission] = []
    public private(set) var hasPAT: Bool = false
    public private(set) var statusMessage: String?

    private let settings: AppSettings
    private let keychain: KeychainStore
    private let storeURL: URL
    private let patAccount = "multica.pat"

    public init(
        settings: AppSettings,
        baseDirectory: URL? = nil,
        keychain: KeychainStore = KeychainStore()
    ) {
        self.settings = settings
        self.keychain = keychain
        self.storeURL = AppPaths.fileURL("multica-submissions.json", baseDirectory: baseDirectory)
        self.hasPAT = !(keychain.get(account: patAccount)?.isEmpty ?? true)
        load()
    }

    public func savePAT(_ token: String) throws {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            keychain.delete(account: patAccount)
            hasPAT = false
        } else {
            try keychain.set(trimmed, for: patAccount)
            hasPAT = true
        }
    }

    public func createDraft(from session: RecordingManifest?, title: String, text: String) -> MulticaSubmission {
        let draft = MulticaSubmission(
            recordingSessionID: session?.id,
            title: title.isEmpty ? (session?.title ?? "Kiriman Rekaman") : title,
            approvedText: text,
            workspaceID: settings.multicaWorkspaceID,
            agentID: settings.multicaAgentID,
            issueStatus: .draft,
            agentRunStatus: .idle
        )
        submissions.insert(draft, at: 0)
        persist()
        return draft
    }

    public func submitApprovedDraft(_ submissionID: UUID) async {
        guard let idx = submissions.firstIndex(where: { $0.id == submissionID }) else { return }
        guard let pat = keychain.get(account: patAccount), !pat.isEmpty else {
            submissions[idx].issueStatus = .failed
            submissions[idx].errorMessage = "PAT Multica belum diatur."
            persist()
            return
        }
        guard !settings.multicaWorkspaceID.isEmpty else {
            submissions[idx].issueStatus = .failed
            submissions[idx].errorMessage = "Workspace ID belum dipilih."
            persist()
            return
        }

        submissions[idx].issueStatus = .submitting
        submissions[idx].errorMessage = nil
        persist()

        let item = submissions[idx]
        let baseURL = settings.multicaAPIBaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(baseURL)/v1/issues") else {
            submissions[idx].issueStatus = .failed
            submissions[idx].errorMessage = "URL API Multica tidak valid."
            persist()
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(pat)", forHTTPHeaderField: "Authorization")
        request.setValue(settings.multicaWorkspaceID, forHTTPHeaderField: "X-Workspace-ID")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: String] = [
            "title": item.title,
            "body": item.approvedText,
            "agent_id": item.agentID,
            "client_reference_id": item.localReferenceID
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                submissions[idx].issueStatus = .ambiguous
                submissions[idx].errorMessage = "Respons tidak diterima. Periksa rekonsiliasi sebelum mengulang."
                persist()
                return
            }
            if (200...299).contains(http.statusCode) {
                let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                submissions[idx].issueID = json?["id"] as? String ?? "issue-\(item.localReferenceID.prefix(8))"
                submissions[idx].issueStatus = .created
                submissions[idx].agentRunStatus = .queued
                statusMessage = "Issue berhasil dibuat di Multica."
            } else {
                submissions[idx].issueStatus = .failed
                submissions[idx].errorMessage = "HTTP \(http.statusCode) dari Multica API."
            }
        } catch {
            submissions[idx].issueStatus = .ambiguous
            submissions[idx].errorMessage = "Koneksi terputus: \(error.localizedDescription). Ref lokal: \(item.localReferenceID.prefix(8))"
        }
        persist()
    }

    private func load() {
        if let saved = JSONStore.load([MulticaSubmission].self, from: storeURL) {
            submissions = saved
        }
    }

    private func persist() {
        try? JSONStore.save(submissions, to: storeURL)
    }
}
