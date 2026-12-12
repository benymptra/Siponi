import SwiftUI
import AppKit
import RenggangCore

struct HomeView: View {
    let container: AppContainer
    @State private var selectedWeekDate: Date = Date()

    var body: some View {
        HStack(spacing: 14) {
            musicColumn
                .frame(width: 222)

            verticalHairline

            focusDialColumn
                .frame(width: 230)

            verticalHairline

            metricsStackColumn
                .frame(width: 152)

            verticalHairline

            calendarColumn
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var verticalHairline: some View {
        Rectangle()
            .fill(NotchPalette.divider)
            .frame(width: 1)
            .padding(.vertical, 6)
    }

    // MARK: - Column 1: Music / Spotify
    private var musicColumn: some View {
        let track = container.music.currentTrack
        let isSpotify = container.music.selectedProvider == .spotify

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(isSpotify ? NotchPalette.spotifyGreen : .pink)
                        .frame(width: 14, height: 14)
                        .overlay(
                            Image(systemName: isSpotify ? "dot.radiowaves.left.and.right" : "music.note")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.black)
                        )
                    Text(container.music.selectedProvider.displayName)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.white)
                }
                Spacer()
                Button {
                    container.selectTab(.music)
                } label: {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 24, height: 24)
                        .background(Color.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isSpotify
                                ? [Color(red: 0.25, green: 0.48, blue: 0.65), Color(red: 0.85, green: 0.65, blue: 0.45)]
                                : [Color.pink.opacity(0.8), Color.purple.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 54, height: 54)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.isEmpty ? "Tidak ada lagu" : track.title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(track.isEmpty ? "Buka \(container.music.selectedProvider.displayName)" : track.artist)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        transportButton("backward.fill") { container.music.previousTrack() }
                        transportButton(track.isPlaying ? "pause.fill" : "play.fill") { container.music.playPause() }
                        transportButton("forward.fill") { container.music.nextTrack() }
                    }
                    .padding(.top, 2)
                }
            }

            Spacer(minLength: 2)

            // Progress bar with timestamps
            HStack(spacing: 8) {
                Text(Self.formatTime(track.position))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))

                GeometryReader { geo in
                    let ratio = track.duration > 0 ? min(1, max(0, track.position / track.duration)) : 0
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                            .frame(height: 4)
                        Capsule()
                            .fill(Color.white)
                            .frame(width: max(6, geo.size.width * ratio), height: 4)
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 10)

                Text(Self.formatTime(track.duration))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(.vertical, 4)
    }

    private func transportButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Color.white.opacity(0.11), in: Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Column 2: Fokus / Jeda with Interactive Ruler Dial
    private var focusDialColumn: some View {
        let isFocus = container.focus.phase == .focus
        let activeMinutes = isFocus ? container.settings.focusDurationMinutes : container.settings.breakDurationMinutes

        return VStack(spacing: 8) {
            HStack(alignment: .center) {
                HStack(spacing: 4) {
                    phasePill("Fokus", isSelected: isFocus) {
                        container.focus.selectPhase(.focus)
                    }
                    phasePill("Jeda", isSelected: !isFocus) {
                        container.focus.selectPhase(.shortBreak)
                    }
                }
                Spacer()
                Text(container.focus.formattedRemaining)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isFocus ? NotchPalette.amber : NotchPalette.mint)
            }

            // Interactive tick ruler dial
            FocusRulerDial(
                minutes: activeMinutes,
                accentColor: isFocus ? NotchPalette.amber : NotchPalette.mint,
                onChangeMinutes: { newMin in
                    container.focus.setCurrentPhaseDuration(minutes: newMin)
                }
            )
            .frame(height: 46)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Button {
                    container.focus.toggleStartPause()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: container.focus.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text(container.focus.isRunning ? "Jeda" : "Mulai")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(Color(red: 0.12, green: 0.09, blue: 0.04))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(isFocus ? NotchPalette.amber : NotchPalette.mint, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    container.focus.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Reset Timer")

                Button {
                    container.settings.focusAutoStartNextPhase.toggle()
                } label: {
                    Image(systemName: "repeat")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(container.settings.focusAutoStartNextPhase ? Color(red: 0.12, green: 0.09, blue: 0.04) : .white.opacity(0.7))
                        .frame(width: 30, height: 30)
                        .background(
                            container.settings.focusAutoStartNextPhase
                                ? NotchPalette.amber
                                : Color.white.opacity(0.1),
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .help("Mulai fase berikutnya otomatis")

                Spacer()
            }
        }
        .padding(.vertical, 4)
    }

    private func phasePill(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isSelected ? NotchPalette.amber : .white.opacity(0.65))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(isSelected ? NotchPalette.amber.opacity(0.18) : Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Column 3: Stacked Metric Cards (Audio, Baterai, Codex)
    private var metricsStackColumn: some View {
        VStack(spacing: 6) {
            // Audio Card (interactive)
            VStack(spacing: 5) {
                HStack {
                    Image(systemName: container.systemMetrics.isAudioMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.75))
                    Text("Audio")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text("\(container.systemMetrics.audioVolumePercent)%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                }
                InteractiveMetricBar(
                    fraction: Double(container.systemMetrics.audioVolumePercent) / 100.0,
                    fillColor: .white,
                    onScrub: { newFrac in
                        container.systemMetrics.setAudioVolume(Int(round(newFrac * 100)))
                    }
                )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Baterai Card
            VStack(spacing: 5) {
                HStack {
                    Image(systemName: container.systemMetrics.battery.isCharging ? "battery.100.bolt" : "battery.100")
                        .font(.system(size: 10))
                        .foregroundStyle(NotchPalette.mint)
                    Text("Baterai")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text(container.systemMetrics.battery.isAvailable ? "\(container.systemMetrics.battery.percentage)%" : "—")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                }
                InteractiveMetricBar(
                    fraction: container.systemMetrics.battery.isAvailable
                        ? Double(container.systemMetrics.battery.percentage) / 100.0
                        : 0,
                    fillColor: NotchPalette.mint,
                    onScrub: nil
                )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Codex Card
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: "clock")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.75))
                    Text("Codex")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    if let pct = container.systemMetrics.codexQuota.remainingPercent {
                        Text("\(pct)% sisa")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                    } else {
                        Text("Tanpa data")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
                InteractiveMetricBar(
                    fraction: Double(container.systemMetrics.codexQuota.remainingPercent ?? 0) / 100.0,
                    fillColor: .white.opacity(0.85),
                    onScrub: nil
                )
                Text(container.systemMetrics.codexQuota.isAvailable ? container.systemMetrics.codexQuota.windowDescription : "5 jam · CLI tidak aktif")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.45))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(.vertical, 2)
    }

    // MARK: - Column 4: Week Strip + Active Event Card
    private var calendarColumn: some View {
        let weekDates = Self.currentWeekDates(around: selectedWeekDate)
        let dayEvents = container.agenda.events(on: selectedWeekDate)
        let featuredEvent = dayEvents.first ?? container.agenda.upcomingEvents(limit: 1).first

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 4) {
                Text(Self.monthAbbrev(selectedWeekDate))
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.top, 12)
                    .padding(.trailing, 2)

                ForEach(weekDates, id: \.self) { day in
                    let isSelected = Calendar.current.isDate(day, inSameDayAs: selectedWeekDate)
                    let hasEv = container.agenda.hasEvents(on: day)
                    Button {
                        selectedWeekDate = day
                        container.agenda.selectedDate = day
                    } label: {
                        VStack(spacing: 3) {
                            Text(Self.shortWeekday(day))
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(isSelected ? NotchPalette.sky : .white.opacity(0.55))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                            Text("\(Calendar.current.component(.day, from: day))")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(isSelected ? NotchPalette.sky : .white.opacity(0.9))
                            Circle()
                                .fill(hasEv || isSelected ? NotchPalette.sky : Color.clear)
                                .frame(width: 3.5, height: 3.5)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? NotchPalette.sky.opacity(0.2) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Event card with blue left accent & video join button
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(NotchPalette.sky)
                    .frame(width: 3.5, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    if let ev = featuredEvent {
                        Text(ev.title)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(Self.dotTimeRange(ev))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.55))
                    } else {
                        Text(container.agenda.isAuthorized ? "Tidak ada acara" : "Hubungkan Kalender")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Text("Klik untuk buka Kalender")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }

                Spacer()

                Button {
                    if let url = featuredEvent?.meetingURL {
                        NSWorkspace.shared.open(url)
                    } else {
                        container.selectTab(.calendar)
                    }
                } label: {
                    Image(systemName: "video")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
                .help(featuredEvent?.meetingURL != nil ? "Gabung Rapat" : "Buka Kalender")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(NotchPalette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(NotchPalette.cardBorder, lineWidth: 0.75)
            )
            .onTapGesture {
                container.selectTab(.calendar)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Helpers
    private static func formatTime(_ secs: TimeInterval) -> String {
        let total = max(0, Int(secs))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private static func monthAbbrev(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "MMM"
        return f.string(from: date)
    }

    private static func shortWeekday(_ date: Date) -> String {
        let idx = Calendar.current.component(.weekday, from: date)
        let names = ["", "Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
        return names.indices.contains(idx) ? names[idx] : ""
    }

    private static func currentWeekDates(around date: Date) -> [Date] {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday
        guard let weekStart = cal.dateInterval(of: .weekOfYear, for: date)?.start else {
            return [date]
        }
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: weekStart) }
    }

    private static func dotTimeRange(_ event: AgendaEvent) -> String {
        if event.isAllDay { return "Sepanjang hari" }
        let f = DateFormatter()
        f.dateFormat = "HH.mm"
        return "\(f.string(from: event.startDate))–\(f.string(from: event.endDate))"
    }
}

// MARK: - Interactive Focus Tick Ruler Dial
private struct FocusRulerDial: View {
    let minutes: Int
    let accentColor: Color
    let onChangeMinutes: (Int) -> Void

    @State private var dragStartMinutes: Int?

    var body: some View {
        let tickRange = -12...12 // 25 ticks around center
        VStack(spacing: 4) {
            // Labels row (-10, -5, 0, +5, +10)
            HStack {
                ForEach([-10, -5, 0, 5, 10], id: \.self) { offset in
                    let val = minutes + offset
                    Button {
                        if val >= 5 && val <= 90 {
                            onChangeMinutes(val)
                        }
                    } label: {
                        Text(val >= 1 ? "\(val)" : "")
                            .font(.system(size: offset == 0 ? 11 : 10, weight: offset == 0 ? .bold : .medium, design: .monospaced))
                            .foregroundStyle(offset == 0 ? .white : .white.opacity(0.45))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Tick marks row
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(tickRange, id: \.self) { offset in
                    let isCenter = offset == 0
                    let isMajor = offset % 5 == 0
                    let isLeftOfCenter = offset < 0
                    Spacer(minLength: 0)
                    Capsule()
                        .fill(
                            isCenter
                                ? Color.white
                                : (isLeftOfCenter ? accentColor.opacity(isMajor ? 0.9 : 0.45) : Color.white.opacity(isMajor ? 0.4 : 0.18))
                        )
                        .frame(width: isCenter ? 2 : 1.3, height: isCenter ? 16 : (isMajor ? 11 : 7))
                    Spacer(minLength: 0)
                }
            }

            // Tiny amber center pointer triangle
            Image(systemName: "arrowtriangle.up.fill")
                .font(.system(size: 6))
                .foregroundStyle(accentColor)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    if dragStartMinutes == nil {
                        dragStartMinutes = minutes
                    }
                    let deltaMin = Int(round(-value.translation.width / 8.0))
                    let target = (dragStartMinutes ?? minutes) + deltaMin
                    onChangeMinutes(target)
                }
                .onEnded { _ in
                    dragStartMinutes = nil
                }
        )
    }
}

// MARK: - Slim Metric Progress Bar
private struct InteractiveMetricBar: View {
    let fraction: Double
    let fillColor: Color
    let onScrub: ((Double) -> Void)?

    var body: some View {
        GeometryReader { geo in
            let clamped = min(1, max(0, fraction))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.14))
                    .frame(height: 3.5)
                Capsule()
                    .fill(fillColor)
                    .frame(width: max(3, geo.size.width * clamped), height: 3.5)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard let onScrub, geo.size.width > 0 else { return }
                        let newFraction = min(1, max(0, value.location.x / geo.size.width))
                        onScrub(newFraction)
                    }
            )
        }
        .frame(height: 8)
    }
}
