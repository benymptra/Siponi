import Foundation
import RenggangCore

@main
@MainActor
struct RenggangTestRunner {
    static func main() async {
        var passed = 0
        var failed = 0

        func check(_ name: String, _ condition: Bool) {
            if condition {
                print("PASS: \(name)")
                passed += 1
            } else {
                print("FAIL: \(name)")
                failed += 1
            }
        }

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("RenggangTestRunner-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let suiteName = "com.renggang.testrunner.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        // 1. Panel state & geometry
        let panel = PanelStateController()
        panel.expand(to: .music)
        check("Panel expands to music", panel.presentation == .expanded && panel.selectedTab == .music)
        panel.togglePinned()
        panel.collapseIfNotPinned()
        check("Panel stays open when pinned", panel.presentation == .pinned)

        let geom = NotchGeometry(
            screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            hasPhysicalNotch: true,
            notchWidth: 210,
            notchHeight: 34,
            topSafeInset: 34
        )
        let expandedFrame = geom.panelFrame(for: .expanded)
        check("Notch geometry anchors top-center", expandedFrame.maxY == 982 && abs(expandedFrame.midX - 756) <= 1)

        // 2. Agenda HTTPS meeting link validation
        let validMeet = MeetingLinkValidator.extractValidatedHTTPSMeetingURL(from: ["Join at https://meet.google.com/abc-defg-hij"])
        let invalidHTTP = MeetingLinkValidator.extractValidatedHTTPSMeetingURL(from: ["http://meet.google.com/insecure"])
        check("Meeting link validates HTTPS Google Meet", validMeet?.host == "meet.google.com" && invalidHTTP == nil)

        // 3. Focus absolute deadline recovery
        let focus = FocusService(settings: settings, baseDirectory: tempDir, autoStartTicker: false)
        let startNow = Date()
        focus.start(now: startNow)
        focus.reconcile(now: startNow.addingTimeInterval(26 * 60))
        check("Focus transitions to shortBreak after deadline", focus.phase == .shortBreak && focus.completedSessions == 1)

        // 4. Notes autosave, search, Markdown export
        let notes = NotesService(baseDirectory: tempDir)
        let created = notes.createNote(title: "Rapat M1", body: "Catatan notch widget")
        notes.searchQuery = "notch"
        check("Notes search matches body", notes.filteredNotes.contains(where: { $0.id == created.id }))
        let mdURL = tempDir.appendingPathComponent("export.md")
        try? notes.exportMarkdown(for: created.id, to: mdURL)
        let mdContent = (try? String(contentsOf: mdURL, encoding: .utf8)) ?? ""
        check("Notes Markdown export writes heading", mdContent.contains("# Rapat M1"))

        // 5. Music LRC lyrics parsing & sync
        let music = MusicService(baseDirectory: tempDir, autoPoll: false)
        let track = TrackInfo(title: "Senja", artist: "Renggang Band", duration: 180, position: 15, isPlaying: true, provider: .appleMusic)
        music.injectSyntheticTrack(track)
        music.saveLyrics("[00:05.00] Baris pertama\n[00:12.50] Baris kedua\n[00:30.00] Baris ketiga", for: track)
        check("Music LRC synced active line at 15s", music.currentLyricsIsSynced && music.activeLyricLineIndex == 1)

        // 6. Tray staging copy + text clips
        let tray = TrayService(baseDirectory: tempDir)
        let srcFile = tempDir.appendingPathComponent("sample.txt")
        try? "Halo Renggang".write(to: srcFile, atomically: true, encoding: .utf8)
        let copyResult = TrayService.copyWithStaging(sourceURL: srcFile, destinationDir: tray.activeDestination.url)
        if case .success(let copiedURL) = copyResult {
            check("Tray staging copy preserves source and writes target",
                  FileManager.default.fileExists(atPath: srcFile.path) && FileManager.default.fileExists(atPath: copiedURL.path))
        } else {
            check("Tray staging copy preserves source and writes target", false)
        }
        tray.addTextClip("Potongan teks")
        check("Tray text clip stores item", tray.textClips.first?.text == "Potongan teks")

        // 7. Prompter speed clamping & mic conflict guard
        let prompter = PrompterService(baseDirectory: tempDir)
        prompter.setSpeed(5.0)
        check("Prompter clamps speed to 3.0x", prompter.speedMultiplier == 3.0)
        prompter.mode = .voice
        prompter.play(isRecorderUsingMic: true)
        check("Prompter falls back to scroll when recorder uses mic", prompter.mode == .scroll)
        prompter.pause()

        // 8. Prayer fallback & reminder
        let prayer = PrayerService(settings: settings, defaults: defaults, autoFetch: false)
        check("Prayer has 5 daily entries", prayer.schedule?.entries.count == 5)

        // 9. Recording & Transcription manifest
        let recording = RecordingService(baseDirectory: tempDir)
        let session = recording.createSyntheticSession(title: "Memo Uji", transcript: "Transkrip awal")
        let wavExport = tempDir.appendingPathComponent("mixed.wav")
        try? recording.exportMixedWAV(for: session.id, to: wavExport)
        check("Recording exports WAV and stores transcript", FileManager.default.fileExists(atPath: wavExport.path) && session.transcript == "Transkrip awal")

        // 10. Multica draft persistence
        let multica = MulticaService(settings: settings, baseDirectory: tempDir)
        let draft = multica.createDraft(from: session, title: "Follow-up Rapat", text: session.transcript)
        check("Multica creates draft with local reference", draft.issueStatus == .draft && !draft.localReferenceID.isEmpty)

        print("\nRenggangTestRunner Summary: \(passed) passed, \(failed) failed")
        if failed > 0 {
            exit(1)
        }
    }
}
