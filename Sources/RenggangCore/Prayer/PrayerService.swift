import Foundation
import Observation

public struct IndonesianCity: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let timeZoneID: String
    public let timeZoneLabel: String

    public init(name: String, timeZoneID: String, timeZoneLabel: String) {
        self.name = name
        self.timeZoneID = timeZoneID
        self.timeZoneLabel = timeZoneLabel
    }

    public static let presets: [IndonesianCity] = [
        IndonesianCity(name: "Jakarta", timeZoneID: "Asia/Jakarta", timeZoneLabel: "WIB"),
        IndonesianCity(name: "Bandung", timeZoneID: "Asia/Jakarta", timeZoneLabel: "WIB"),
        IndonesianCity(name: "Surabaya", timeZoneID: "Asia/Jakarta", timeZoneLabel: "WIB"),
        IndonesianCity(name: "Yogyakarta", timeZoneID: "Asia/Jakarta", timeZoneLabel: "WIB"),
        IndonesianCity(name: "Semarang", timeZoneID: "Asia/Jakarta", timeZoneLabel: "WIB"),
        IndonesianCity(name: "Medan", timeZoneID: "Asia/Jakarta", timeZoneLabel: "WIB"),
        IndonesianCity(name: "Palembang", timeZoneID: "Asia/Jakarta", timeZoneLabel: "WIB"),
        IndonesianCity(name: "Makassar", timeZoneID: "Asia/Makassar", timeZoneLabel: "WITA"),
        IndonesianCity(name: "Denpasar", timeZoneID: "Asia/Makassar", timeZoneLabel: "WITA"),
        IndonesianCity(name: "Balikpapan", timeZoneID: "Asia/Makassar", timeZoneLabel: "WITA"),
        IndonesianCity(name: "Jayapura", timeZoneID: "Asia/Jayapura", timeZoneLabel: "WIT")
    ]
}

public struct PrayerTimeEntry: Codable, Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let timeString: String // "HH:mm"

    public init(name: String, timeString: String) {
        self.name = name
        self.timeString = timeString
    }
}

public struct DailyPrayerSchedule: Codable, Equatable, Sendable {
    public let city: String
    public let dateKey: String // "yyyy-MM-dd"
    public let timeZoneID: String
    public let entries: [PrayerTimeEntry]

    public init(city: String, dateKey: String, timeZoneID: String, entries: [PrayerTimeEntry]) {
        self.city = city
        self.dateKey = dateKey
        self.timeZoneID = timeZoneID
        self.entries = entries
    }
}

@MainActor
@Observable
public final class PrayerService {
    public private(set) var schedule: DailyPrayerSchedule?
    public private(set) var isLoading: Bool = false
    public private(set) var lastError: String?
    public var activeReminderMessage: String?

    private let settings: AppSettings
    private let defaults: UserDefaults
    private var notifiedKeys: Set<String> = []
    private var reminderTask: Task<Void, Never>?

    private let cacheKey = "renggang.prayer.cachedSchedule"

    public var selectedCityInfo: IndonesianCity {
        IndonesianCity.presets.first(where: { $0.name == settings.prayerCity }) ?? IndonesianCity.presets[0]
    }

    public init(settings: AppSettings, defaults: UserDefaults = .standard, autoFetch: Bool = true) {
        self.settings = settings
        self.defaults = defaults
        loadCachedSchedule()
        if autoFetch {
            Task { await refreshSchedule() }
            startReminderMonitor()
        }
    }

    public func selectCity(_ city: String) {
        settings.prayerCity = city
        Task { await refreshSchedule(force: true) }
    }

    public func refreshSchedule(force: Bool = false) async {
        let city = selectedCityInfo
        let dateKey = Self.todayKey(timeZoneID: city.timeZoneID)
        if !force, let cached = schedule, cached.city == city.name, cached.dateKey == dateKey {
            return
        }

        isLoading = true
        lastError = nil
        defer { isLoading = false }

        do {
            let fetched = try await fetchFromAladhan(city: city, dateKey: dateKey)
            schedule = fetched
            saveCachedSchedule(fetched)
        } catch {
            lastError = "Menggunakan jadwal lokal (offline)."
            if schedule == nil || schedule?.city != city.name {
                schedule = Self.fallbackSchedule(for: city, dateKey: dateKey)
            }
        }
    }

    public func nextPrayer(from now: Date = Date()) -> (entry: PrayerTimeEntry, minutesRemaining: Int)? {
        guard let schedule else { return nil }
        let tz = TimeZone(identifier: schedule.timeZoneID) ?? .current
        var cal = Calendar.current
        cal.timeZone = tz
        let comps = cal.dateComponents([.hour, .minute], from: now)
        let nowMinutes = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)

        for entry in schedule.entries {
            if let entryMinutes = Self.parseMinutes(entry.timeString), entryMinutes >= nowMinutes {
                return (entry, entryMinutes - nowMinutes)
            }
        }
        return nil
    }

    public func checkReminder(now: Date = Date()) -> String? {
        guard settings.prayerReminderEnabled,
              let next = nextPrayer(from: now) else {
            return nil
        }
        let lead = settings.prayerReminderLeadTime.rawValue
        let key = "\(schedule?.dateKey ?? "")-\(next.entry.name)-\(lead)"
        if next.minutesRemaining == lead && !notifiedKeys.contains(key) {
            notifiedKeys.insert(key)
            let msg = lead == 0
                ? "Waktu Shalat \(next.entry.name) (\(next.entry.timeString))"
                : "\(lead) menit lagi waktu Shalat \(next.entry.name) (\(next.entry.timeString))"
            activeReminderMessage = msg
            return msg
        }
        return nil
    }

    private func startReminderMonitor() {
        reminderTask?.cancel()
        reminderTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard let self else { return }
                _ = self.checkReminder()
            }
        }
    }

    private func fetchFromAladhan(city: IndonesianCity, dateKey: String) async throws -> DailyPrayerSchedule {
        var components = URLComponents(string: "https://api.aladhan.com/v1/timingsByCity")!
        components.queryItems = [
            URLQueryItem(name: "city", value: city.name),
            URLQueryItem(name: "country", value: "Indonesia"),
            URLQueryItem(name: "method", value: "20"), // Kemenag RI
            URLQueryItem(name: "timezonestring", value: city.timeZoneID)
        ]
        guard let url = components.url else {
            throw URLError(.badURL)
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(AladhanResponse.self, from: data)
        let t = decoded.data.timings
        let entries = [
            PrayerTimeEntry(name: "Subuh", timeString: Self.cleanTime(t.Fajr)),
            PrayerTimeEntry(name: "Zuhur", timeString: Self.cleanTime(t.Dhuhr)),
            PrayerTimeEntry(name: "Asar", timeString: Self.cleanTime(t.Asr)),
            PrayerTimeEntry(name: "Magrib", timeString: Self.cleanTime(t.Maghrib)),
            PrayerTimeEntry(name: "Isya", timeString: Self.cleanTime(t.Isha))
        ]
        return DailyPrayerSchedule(city: city.name, dateKey: dateKey, timeZoneID: city.timeZoneID, entries: entries)
    }

    private func loadCachedSchedule() {
        guard let data = defaults.data(forKey: cacheKey),
              let saved = try? JSONDecoder().decode(DailyPrayerSchedule.self, from: data) else {
            let city = selectedCityInfo
            schedule = Self.fallbackSchedule(for: city, dateKey: Self.todayKey(timeZoneID: city.timeZoneID))
            return
        }
        schedule = saved
    }

    private func saveCachedSchedule(_ schedule: DailyPrayerSchedule) {
        if let data = try? JSONEncoder().encode(schedule) {
            defaults.set(data, forKey: cacheKey)
        }
    }

    private static func cleanTime(_ raw: String) -> String {
        String(raw.prefix(5))
    }

    private static func parseMinutes(_ hhmm: String) -> Int? {
        let parts = hhmm.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
        return h * 60 + m
    }

    private static func todayKey(timeZoneID: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: timeZoneID) ?? .current
        return formatter.string(from: Date())
    }

    public static func fallbackSchedule(for city: IndonesianCity, dateKey: String) -> DailyPrayerSchedule {
        DailyPrayerSchedule(
            city: city.name,
            dateKey: dateKey,
            timeZoneID: city.timeZoneID,
            entries: [
                PrayerTimeEntry(name: "Subuh", timeString: "04:32"),
                PrayerTimeEntry(name: "Zuhur", timeString: "11:55"),
                PrayerTimeEntry(name: "Asar", timeString: "15:16"),
                PrayerTimeEntry(name: "Magrib", timeString: "17:58"),
                PrayerTimeEntry(name: "Isya", timeString: "19:11")
            ]
        )
    }
}

private struct AladhanResponse: Decodable {
    let data: AladhanData
}

private struct AladhanData: Decodable {
    let timings: AladhanTimings
}

private struct AladhanTimings: Decodable {
    let Fajr: String
    let Dhuhr: String
    let Asr: String
    let Maghrib: String
    let Isha: String
}
