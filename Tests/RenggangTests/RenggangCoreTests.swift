import XCTest
@testable import RenggangCore

@MainActor
final class RenggangCoreTests: XCTestCase {
    private var tempDir: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var settings: AppSettings!

    override func setUp() async throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("RenggangTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        suiteName = "com.renggang.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        settings = AppSettings(defaults: defaults)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testPanelPresentationAndGeometry() {
        let panel = PanelStateController()
        XCTAssertEqual(panel.presentation, .compact)
        panel.expand(to: .focus)
        XCTAssertEqual(panel.presentation, .expanded)
        XCTAssertEqual(panel.selectedTab, .focus)
        panel.togglePinned()
        panel.collapseIfNotPinned()
        XCTAssertEqual(panel.presentation, .pinned)

        let geom = NotchGeometry(
            screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            hasPhysicalNotch: false,
            notchWidth: 200,
            notchHeight: 28,
            topSafeInset: 0
        )
        let frame = geom.panelFrame(for: .expanded)
        XCTAssertEqual(frame.maxY, 900)
        XCTAssertEqual(frame.midX, 720)
    }

    func testMeetingLinkValidation() {
        let meet = MeetingLinkValidator.extractValidatedHTTPSMeetingURL(from: ["https://meet.google.com/xyz-abcd-efg"])
        XCTAssertEqual(meet?.host, "meet.google.com")
        let bad = MeetingLinkValidator.extractValidatedHTTPSMeetingURL(from: ["http://meet.google.com/xyz", "https://example.com/nope"])
        XCTAssertNil(bad)
    }

    func testFocusDeadlineRecovery() {
        let focus = FocusService(settings: settings, baseDirectory: tempDir, autoStartTicker: false)
        let now = Date()
        focus.start(now: now)
        focus.reconcile(now: now.addingTimeInterval(25 * 60 + 5))
        XCTAssertEqual(focus.phase, .shortBreak)
        XCTAssertEqual(focus.completedSessions, 1)
    }

    func testLyricsLRCAndSync() {
        let music = MusicService(baseDirectory: tempDir, autoPoll: false)
        let track = TrackInfo(title: "Test Song", artist: "Artist", duration: 120, position: 25, isPlaying: true, provider: .appleMusic)
        music.injectSyntheticTrack(track)
        music.saveLyrics("[00:10.00] Line 1\n[00:20.00] Line 2\n[00:40.00] Line 3", for: track)
        XCTAssertTrue(music.currentLyricsIsSynced)
        XCTAssertEqual(music.activeLyricLineIndex, 1)
    }

    func testTrayStagingCopyCollisionHandling() throws {
        let tray = TrayService(baseDirectory: tempDir)
        let src = tempDir.appendingPathComponent("doc.txt")
        try "hello".write(to: src, atomically: true, encoding: .utf8)

        let r1 = TrayService.copyWithStaging(sourceURL: src, destinationDir: tray.activeDestination.url)
        let r2 = TrayService.copyWithStaging(sourceURL: src, destinationDir: tray.activeDestination.url)

        guard case .success(let u1) = r1, case .success(let u2) = r2 else {
            return XCTFail("Expected both staged copies to succeed")
        }
        XCTAssertNotEqual(u1.lastPathComponent, u2.lastPathComponent)
        XCTAssertTrue(FileManager.default.fileExists(atPath: src.path))
    }

    func testNotesAutosaveAndMarkdownExport() throws {
        let notes = NotesService(baseDirectory: tempDir)
        let note = notes.createNote(title: "Catatan Uji", body: "Isi catatan")
        let exportURL = tempDir.appendingPathComponent("out.md")
        try notes.exportMarkdown(for: note.id, to: exportURL)
        let content = try String(contentsOf: exportURL, encoding: .utf8)
        XCTAssertTrue(content.hasPrefix("# Catatan Uji"))
    }

    func testRecordingAndMulticaDraftFlow() throws {
        let recording = RecordingService(baseDirectory: tempDir)
        let session = recording.createSyntheticSession(title: "Sesi Rapat", mode: .meeting, transcript: "Aksi 1: rilis")
        let wavOut = tempDir.appendingPathComponent("out.wav")
        try recording.exportMixedWAV(for: session.id, to: wavOut)
        XCTAssertTrue(FileManager.default.fileExists(atPath: wavOut.path))

        let multica = MulticaService(settings: settings, baseDirectory: tempDir)
        let draft = multica.createDraft(from: session, title: session.title, text: session.transcript)
        XCTAssertEqual(draft.issueStatus, .draft)
        XCTAssertEqual(draft.agentRunStatus, .idle)
    }
}
