import Foundation
import EventKit
import Observation

public struct AgendaEvent: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let calendarID: String
    public let calendarTitle: String
    public let location: String?
    public let notes: String?
    public let meetingURL: URL?

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false,
        calendarID: String = "",
        calendarTitle: String = "Kalender",
        location: String? = nil,
        notes: String? = nil,
        meetingURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarID = calendarID
        self.calendarTitle = calendarTitle
        self.location = location
        self.notes = notes
        self.meetingURL = meetingURL
    }
}

public struct CalendarSourceInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

public enum MeetingLinkValidator {
    private static let allowedHosts = [
        "meet.google.com",
        "zoom.us",
        "teams.microsoft.com",
        "webex.com",
        "whereby.com",
        "meet.jit.si",
        "discord.gg",
        "cal.com"
    ]

    public static func extractValidatedHTTPSMeetingURL(from texts: [String?]) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        for case let text? in texts where !text.isEmpty {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            let matches = detector.matches(in: text, options: [], range: range)
            for match in matches {
                guard let url = match.url, isValidMeetingURL(url) else { continue }
                return url
            }
        }
        return nil
    }

    public static func isValidMeetingURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased() else {
            return false
        }
        return allowedHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
    }
}

@MainActor
@Observable
public final class AgendaService {
    public private(set) var authorizationStatus: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .event)
    public private(set) var calendars: [CalendarSourceInfo] = []
    public var selectedCalendarIDs: Set<String> = []
    public var selectedDate: Date = Date()
    public private(set) var monthEvents: [AgendaEvent] = []
    private var eventDayKeys: Set<String> = []
    public var integrationEnabled: Bool = false

    private let eventStore = EKEventStore()
    private let defaults: UserDefaults
    private let selectedKey = "renggang.agenda.selectedCalendars"
    private let enabledKey = "renggang.agenda.enabled"

    public var isAuthorized: Bool {
        authorizationStatus == .fullAccess
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.integrationEnabled = defaults.bool(forKey: enabledKey)
        if let savedIDs = defaults.array(forKey: selectedKey) as? [String] {
            self.selectedCalendarIDs = Set(savedIDs)
        }
        if integrationEnabled && isAuthorized {
            reloadCalendarsAndEvents()
        }
    }

    public func enableAndRequestAccess() async {
        integrationEnabled = true
        defaults.set(true, forKey: enabledKey)
        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            authorizationStatus = EKEventStore.authorizationStatus(for: .event)
            if granted {
                reloadCalendarsAndEvents()
            }
        } catch {
            authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        }
    }

    public func toggleCalendarSelection(_ calendarID: String) {
        if selectedCalendarIDs.contains(calendarID) {
            selectedCalendarIDs.remove(calendarID)
        } else {
            selectedCalendarIDs.insert(calendarID)
        }
        defaults.set(Array(selectedCalendarIDs), forKey: selectedKey)
        reloadEvents(for: selectedDate)
    }

    public func reloadCalendarsAndEvents() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        guard isAuthorized else { return }
        let ekCalendars = eventStore.calendars(for: .event)
        calendars = ekCalendars.map { CalendarSourceInfo(id: $0.calendarIdentifier, title: $0.title) }
        if selectedCalendarIDs.isEmpty {
            selectedCalendarIDs = Set(calendars.map(\.id))
            defaults.set(Array(selectedCalendarIDs), forKey: selectedKey)
        }
        reloadEvents(for: selectedDate)
    }

    public func reloadEvents(for referenceDate: Date) {
        selectedDate = referenceDate
        guard isAuthorized else {
            monthEvents = []
            return
        }
        let cal = Calendar.current
        guard let monthInterval = cal.dateInterval(of: .month, for: referenceDate) else { return }
        let start = cal.date(byAdding: .day, value: -7, to: monthInterval.start) ?? monthInterval.start
        let end = cal.date(byAdding: .day, value: 14, to: monthInterval.end) ?? monthInterval.end

        let chosenCalendars = eventStore.calendars(for: .event).filter {
            selectedCalendarIDs.isEmpty || selectedCalendarIDs.contains($0.calendarIdentifier)
        }
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: chosenCalendars)
        let ekEvents = eventStore.events(matching: predicate).sorted { $0.startDate < $1.startDate }

        monthEvents = ekEvents.map { ev in
            let meetingURL = MeetingLinkValidator.extractValidatedHTTPSMeetingURL(from: [
                ev.url?.absoluteString,
                ev.location,
                ev.notes
            ])
            return AgendaEvent(
                id: ev.eventIdentifier ?? UUID().uuidString,
                title: ev.title ?? "Tanpa Judul",
                startDate: ev.startDate,
                endDate: ev.endDate,
                isAllDay: ev.isAllDay,
                calendarID: ev.calendar.calendarIdentifier,
                calendarTitle: ev.calendar.title,
                location: ev.location,
                notes: ev.notes,
                meetingURL: meetingURL
            )
        }
        rebuildDayIndex()
    }

    public func events(on date: Date) -> [AgendaEvent] {
        let cal = Calendar.current
        return monthEvents.filter { cal.isDate($0.startDate, inSameDayAs: date) }
    }

    public func upcomingEvents(from now: Date = Date(), limit: Int = 5) -> [AgendaEvent] {
        Array(monthEvents.filter { $0.endDate >= now }.prefix(limit))
    }

    public func hasEvents(on date: Date) -> Bool {
        eventDayKeys.contains(Self.dayKey(for: date))
    }

    /// Used for synthetic fixtures and unit tests.
    public func injectSyntheticEvents(_ events: [AgendaEvent]) {
        self.monthEvents = events.sorted { $0.startDate < $1.startDate }
        rebuildDayIndex()
    }

    private func rebuildDayIndex() {
        eventDayKeys = Set(monthEvents.map { Self.dayKey(for: $0.startDate) })
    }

    private static func dayKey(for date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(comps.year ?? 0)-\(comps.month ?? 0)-\(comps.day ?? 0)"
    }
}
