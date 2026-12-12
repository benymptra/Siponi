import SwiftUI
import RenggangCore

struct PrayerView: View {
    @Bindable var prayer: PrayerService
    @Bindable var settings: AppSettings

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Menu {
                    ForEach(IndonesianCity.presets) { city in
                        Button("\(city.name) (\(city.timeZoneLabel))") {
                            prayer.selectCity(city.name)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 10))
                            .foregroundStyle(NotchPalette.mint)
                        Text("\(prayer.selectedCityInfo.name) (\(prayer.selectedCityInfo.timeZoneLabel))")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(NotchPalette.cardFillStrong, in: Capsule())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                NotchSegmentControl(
                    options: PrayerReminderLeadTime.allCases,
                    selection: $settings.prayerReminderLeadTime,
                    label: \.label,
                    accent: NotchPalette.mint
                )

                Spacer()

                if let next = prayer.nextPrayer() {
                    HStack(spacing: 5) {
                        Image(systemName: "moon.stars.fill")
                            .font(.system(size: 10.5))
                            .foregroundStyle(NotchPalette.mint)
                        Text("\(next.entry.name) dalam \(next.minutesRemaining) mnt")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(NotchPalette.mint)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(NotchPalette.mint.opacity(0.15), in: Capsule())
                }

                NotchCircleButton(icon: "arrow.clockwise", size: 26, helpText: "Segarkan Jadwal") {
                    Task { await prayer.refreshSchedule(force: true) }
                }
            }

            if let schedule = prayer.schedule {
                HStack(spacing: 10) {
                    let nextName = prayer.nextPrayer()?.entry.name
                    ForEach(schedule.entries) { entry in
                        let isNext = entry.name == nextName
                        VStack(spacing: 6) {
                            Text(entry.name)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(isNext ? NotchPalette.mint : .white.opacity(0.6))
                            Text(entry.timeString)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(isNext ? .white : .white.opacity(0.88))
                            if isNext {
                                Text("Berikutnya")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(NotchPalette.darkText)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(NotchPalette.mint, in: Capsule())
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isNext ? NotchPalette.mint.opacity(0.16) : NotchPalette.cardFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isNext ? NotchPalette.mint.opacity(0.55) : NotchPalette.cardBorder, lineWidth: 0.8)
                        )
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
