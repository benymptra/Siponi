import SwiftUI
import AppKit
import RenggangCore

struct CalendarView: View {
    @Bindable var agenda: AgendaService
    @State private var showCalendarPicker = false

    private let weekdaySymbols = ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"]

    var body: some View {
        if !agenda.isAuthorized {
            HStack(spacing: 16) {
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 32))
                    .foregroundStyle(NotchPalette.sky)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Integrasi Kalender macOS")
                        .font(.system(size: 14, weight: .bold))
                    Text("Berikan akses kalender untuk menampilkan jadwal harian, titik penanda tanggal, dan tombol Gabung rapat HTTPS.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: 420, alignment: .leading)
                }
                Spacer()
                NotchPillButton(title: "Aktifkan Kalender", icon: "checkmark.circle.fill", tint: NotchPalette.sky, isProminent: true) {
                    Task { await agenda.enableAndRequestAccess() }
                }
            }
            .padding(18)
            .notchCard()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: 16) {
                monthGridColumn
                    .frame(width: 280)

                NotchVerticalHairline()

                agendaListColumn
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var monthGridColumn: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Text(monthTitle(for: agenda.selectedDate))
                    .font(.system(size: 12.5, weight: .bold))
                Spacer()
                NotchCircleButton(icon: "chevron.left", size: 22) { shiftMonth(-1) }
                NotchPillButton(title: "Hari Ini") { agenda.reloadEvents(for: Date()) }
                NotchCircleButton(icon: "chevron.right", size: 22) { shiftMonth(1) }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
                ForEach(weekdaySymbols, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.45))
                }
                ForEach(daysInMonth(for: agenda.selectedDate), id: \.self) { date in
                    let isSelected = Calendar.current.isDate(date, inSameDayAs: agenda.selectedDate)
                    let isToday = Calendar.current.isDateInToday(date)
                    let hasEv = agenda.hasEvents(on: date)
                    Button {
                        agenda.selectedDate = date
                    } label: {
                        VStack(spacing: 1) {
                            Text("\(Calendar.current.component(.day, from: date))")
                                .font(.system(size: 11, weight: isSelected || isToday ? .bold : .regular))
                                .foregroundStyle(isSelected ? NotchPalette.sky : (isToday ? NotchPalette.amber : .white.opacity(0.85)))
                            Circle()
                                .fill(hasEv ? NotchPalette.sky : Color.clear)
                                .frame(width: 3, height: 3)
                        }
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? NotchPalette.sky.opacity(0.22) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }

    private var agendaListColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Agenda & Mendatang")
                    .font(.system(size: 12.5, weight: .bold))
                Spacer()
                NotchPillButton(title: "Kalender (\(agenda.selectedCalendarIDs.count))", icon: "line.3.horizontal.decrease") {
                    showCalendarPicker.toggle()
                }
                .popover(isPresented: $showCalendarPicker) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Pilih Kalender")
                            .font(.system(size: 12, weight: .bold))
                        ForEach(agenda.calendars) { cal in
                            NotchToggleRow(
                                title: cal.title,
                                isOn: Binding(
                                    get: { agenda.selectedCalendarIDs.contains(cal.id) },
                                    set: { _ in agenda.toggleCalendarSelection(cal.id) }
                                ),
                                accent: NotchPalette.sky
                            )
                        }
                    }
                    .padding(12)
                    .frame(width: 220)
                    .preferredColorScheme(.dark)
                }
            }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 6) {
                    let dayEvents = agenda.events(on: agenda.selectedDate)
                    if dayEvents.isEmpty {
                        Text("Tidak ada acara pada tanggal terpilih.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.5))
                            .padding(.vertical, 4)
                    } else {
                        ForEach(dayEvents) { event in
                            eventRow(event)
                        }
                    }

                    let upcoming = agenda.upcomingEvents(limit: 4)
                    if !upcoming.isEmpty {
                        Text("Mendatang")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.5))
                            .padding(.top, 4)
                        ForEach(upcoming) { event in
                            eventRow(event)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func eventRow(_ event: AgendaEvent) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(NotchPalette.sky)
                .frame(width: 3, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text("\(event.calendarTitle) · \(timeText(event))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
            if let url = event.meetingURL {
                NotchPillButton(title: "Gabung", icon: "video.fill", tint: NotchPalette.sky, isProminent: true) {
                    NSWorkspace.shared.open(url)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func shiftMonth(_ delta: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: delta, to: agenda.selectedDate) {
            agenda.reloadEvents(for: next)
        }
    }

    private func monthTitle(for date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "MMMM yyyy"
        return f.string(from: date)
    }

    private func timeText(_ event: AgendaEvent) -> String {
        if event.isAllDay { return "Sepanjang hari" }
        let f = DateFormatter()
        f.dateFormat = "HH.mm"
        return "\(f.string(from: event.startDate))–\(f.string(from: event.endDate))"
    }

    private func daysInMonth(for date: Date) -> [Date] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: date),
              let firstOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: date)) else {
            return []
        }
        return range.compactMap { day in
            cal.date(byAdding: .day, value: day - 1, to: firstOfMonth)
        }
    }
}
