import Foundation
import AppKit
import Observation

public enum MusicProvider: String, CaseIterable, Codable, Identifiable, Sendable {
    case appleMusic
    case spotify

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .appleMusic: return "Music"
        case .spotify: return "Spotify"
        }
    }
}

public enum MusicDisplayMode: String, CaseIterable, Identifiable, Sendable {
    case player
    case playerAndLyrics
    case lyricsOnly

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .player: return "Player"
        case .playerAndLyrics: return "Player + Lirik"
        case .lyricsOnly: return "Lirik"
        }
    }
}

public struct TrackInfo: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String
    public var duration: TimeInterval
    public var position: TimeInterval
    public var isPlaying: Bool
    public var provider: MusicProvider

    public init(
        title: String = "",
        artist: String = "",
        album: String = "",
        duration: TimeInterval = 0,
        position: TimeInterval = 0,
        isPlaying: Bool = false,
        provider: MusicProvider = .appleMusic
    ) {
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.position = position
        self.isPlaying = isPlaying
        self.provider = provider
    }

    public var lyricsKey: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let a = artist.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return "\(a)::\(t)"
    }

    public var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public struct LyricLine: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let timestamp: TimeInterval?
    public let text: String

    public init(id: UUID = UUID(), timestamp: TimeInterval? = nil, text: String) {
        self.id = id
        self.timestamp = timestamp
        self.text = text
    }
}

public struct SavedLyricsEntry: Codable, Equatable, Sendable {
    public let key: String
    public var title: String
    public var artist: String
    public var rawText: String
    public var isLRC: Bool
    public var updatedAt: Date

    public init(key: String, title: String, artist: String, rawText: String, isLRC: Bool, updatedAt: Date = Date()) {
        self.key = key
        self.title = title
        self.artist = artist
        self.rawText = rawText
        self.isLRC = isLRC
        self.updatedAt = updatedAt
    }
}

public enum LyricsParser {
    public static func parse(_ raw: String) -> (lines: [LyricLine], isLRC: Bool) {
        let rawLines = raw.components(separatedBy: .newlines)
        var parsed: [LyricLine] = []
        var foundTimestamp = false

        let regex = try? NSRegularExpression(pattern: #"^\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]\s*(.*)$"#)

        for rawLine in rawLines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            if let regex,
               let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)) {
                let minStr = Range(match.range(at: 1), in: trimmed).map { String(trimmed[$0]) } ?? "0"
                let secStr = Range(match.range(at: 2), in: trimmed).map { String(trimmed[$0]) } ?? "0"
                let fracStr = Range(match.range(at: 3), in: trimmed).map { String(trimmed[$0]) } ?? "0"
                let text = Range(match.range(at: 4), in: trimmed).map { String(trimmed[$0]) } ?? ""

                let mins = Double(minStr) ?? 0
                let secs = Double(secStr) ?? 0
                let frac: Double
                if fracStr.count == 3 {
                    frac = (Double(fracStr) ?? 0) / 1000.0
                } else if fracStr.count == 2 {
                    frac = (Double(fracStr) ?? 0) / 100.0
                } else {
                    frac = (Double(fracStr) ?? 0) / 10.0
                }
                foundTimestamp = true
                parsed.append(LyricLine(timestamp: mins * 60.0 + secs + frac, text: text))
            } else {
                parsed.append(LyricLine(timestamp: nil, text: trimmed))
            }
        }
        return (parsed, foundTimestamp)
    }

    public static func activeLineIndex(in lines: [LyricLine], at position: TimeInterval) -> Int? {
        var active: Int?
        for (idx, line) in lines.enumerated() {
            if let ts = line.timestamp, ts <= position + 0.2 {
                active = idx
            }
        }
        return active
    }
}

@MainActor
@Observable
public final class MusicService {
    public var selectedProvider: MusicProvider = .appleMusic
    public var displayMode: MusicDisplayMode = .player
    public private(set) var tracksByProvider: [MusicProvider: TrackInfo] = [
        .appleMusic: TrackInfo(provider: .appleMusic),
        .spotify: TrackInfo(provider: .spotify)
    ]
    public private(set) var savedLyrics: [String: SavedLyricsEntry] = [:]
    public private(set) var lastStatusMessage: String?

    public static let spotifyRedirectURI = "http://127.0.0.1:43821/callback"

    private let lyricsURL: URL
    private let keychain: KeychainStore
    private var pollTask: Task<Void, Never>?

    public var currentTrack: TrackInfo {
        tracksByProvider[selectedProvider] ?? TrackInfo(provider: selectedProvider)
    }

    public var currentLyricsLines: [LyricLine] {
        guard !currentTrack.isEmpty, let entry = savedLyrics[currentTrack.lyricsKey] else { return [] }
        return LyricsParser.parse(entry.rawText).lines
    }

    public var currentLyricsIsSynced: Bool {
        guard selectedProvider == .appleMusic,
              !currentTrack.isEmpty,
              let entry = savedLyrics[currentTrack.lyricsKey] else {
            return false
        }
        return entry.isLRC
    }

    public var activeLyricLineIndex: Int? {
        guard currentLyricsIsSynced else { return nil }
        return LyricsParser.activeLineIndex(in: currentLyricsLines, at: currentTrack.position)
    }

    public init(baseDirectory: URL? = nil, keychain: KeychainStore = KeychainStore(), autoPoll: Bool = true) {
        self.lyricsURL = AppPaths.fileURL("lyrics.json", baseDirectory: baseDirectory)
        self.keychain = keychain
        loadLyrics()
        if autoPoll {
            startPolling()
        }
    }

    public func switchProvider(to provider: MusicProvider) {
        selectedProvider = provider
        Task { await refreshNowPlaying(for: provider) }
    }

    public func playPause() {
        let provider = selectedProvider
        Task {
            await runAppleScript(for: provider, action: "playpause")
            await refreshNowPlaying(for: provider)
        }
    }

    public func nextTrack() {
        let provider = selectedProvider
        Task {
            await runAppleScript(for: provider, action: "next track")
            await refreshNowPlaying(for: provider)
        }
    }

    public func previousTrack() {
        let provider = selectedProvider
        Task {
            await runAppleScript(for: provider, action: "previous track")
            await refreshNowPlaying(for: provider)
        }
    }

    public func connectDesktopPlayer() {
        let provider = selectedProvider
        Task {
            await refreshNowPlaying(for: provider)
        }
    }

    public func saveLyrics(_ rawText: String, for track: TrackInfo? = nil) {
        let target = track ?? currentTrack
        guard !target.isEmpty else { return }
        let (_, isLRC) = LyricsParser.parse(rawText)
        let entry = SavedLyricsEntry(
            key: target.lyricsKey,
            title: target.title,
            artist: target.artist,
            rawText: rawText,
            isLRC: isLRC,
            updatedAt: Date()
        )
        savedLyrics[target.lyricsKey] = entry
        persistLyrics()
    }

    public func importLyricsFile(from url: URL) throws {
        let raw = try String(contentsOf: url, encoding: .utf8)
        saveLyrics(raw)
    }

    public func injectSyntheticTrack(_ track: TrackInfo) {
        tracksByProvider[track.provider] = track
    }

    public var isPanelVisible: Bool = false

    public func refreshNowPlaying(for provider: MusicProvider? = nil) async {
        let target = provider ?? selectedProvider
        let bundleID = target == .appleMusic ? "com.apple.Music" : "com.spotify.client"
        let isAppRunning = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == bundleID }
        guard isAppRunning else {
            if tracksByProvider[target]?.isPlaying == true {
                tracksByProvider[target]?.isPlaying = false
            }
            return
        }
        let fetched = await Task.detached(priority: .utility) {
            Self.queryDesktopPlayer(provider: target)
        }.value
        if let fetched {
            tracksByProvider[target] = fetched
            lastStatusMessage = nil
        }
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if self.isPanelVisible || self.currentTrack.isPlaying {
                    await self.refreshNowPlaying()
                }
                let interval: Duration = self.isPanelVisible ? .seconds(3) : .seconds(8)
                try? await Task.sleep(for: interval)
            }
        }
    }

    private func runAppleScript(for provider: MusicProvider, action: String) async {
        let appName = provider == .appleMusic ? "Music" : "Spotify"
        let script = """
        if application "\(appName)" is running then
            tell application "\(appName)" to \(action)
        end if
        """
        await Task.detached(priority: .userInitiated) {
            _ = Self.executeOSAScript(script)
        }.value
    }

    private nonisolated static func queryDesktopPlayer(provider: MusicProvider) -> TrackInfo? {
        let appName = provider == .appleMusic ? "Music" : "Spotify"
        let durationExpr = provider == .appleMusic ? "duration of current track" : "(duration of current track) / 1000"
        let script = """
        if application "\(appName)" is running then
            tell application "\(appName)"
                if player state is playing or player state is paused then
                    set tName to name of current track
                    set tArtist to artist of current track
                    set tAlbum to album of current track
                    set tDur to \(durationExpr)
                    set tPos to player position
                    set tPlaying to (player state is playing)
                    return tName & "|||" & tArtist & "|||" & tAlbum & "|||" & (tDur as string) & "|||" & (tPos as string) & "|||" & (tPlaying as string)
                end if
            end tell
        end if
        return ""
        """
        guard let output = executeOSAScript(script), !output.isEmpty else {
            return nil
        }
        let parts = output.components(separatedBy: "|||")
        guard parts.count >= 6 else { return nil }
        return TrackInfo(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            duration: Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 0,
            position: Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0,
            isPlaying: parts[5].lowercased() == "true",
            provider: provider
        )
    }

    private nonisolated static func executeOSAScript(_ source: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]
        let outPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }

    private func loadLyrics() {
        if let list = JSONStore.load([SavedLyricsEntry].self, from: lyricsURL) {
            savedLyrics = Dictionary(uniqueKeysWithValues: list.map { ($0.key, $0) })
        }
    }

    private func persistLyrics() {
        let list = Array(savedLyrics.values).sorted { $0.updatedAt > $1.updatedAt }
        try? JSONStore.save(list, to: lyricsURL)
    }
}
