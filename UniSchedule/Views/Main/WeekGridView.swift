import SwiftUI

/// Compact 6-day Liquid Glass week grid overview matching Android v3.4.
public struct WeekGridView: View {
    public let weekSchedule: WeekSchedule
    public let activeSemester: SemesterType
    public let clockState: ScheduleClockState
    public let notesByKey: [String: LessonNote]
    public let onSelectDay: (Int) -> Void
    public let onOpenSubject: (String) -> Void

    @AppStorage(Constants.prefReducedTransparency) private var reducedTransparency = false
    @Environment(\.colorScheme) private var colorScheme

    public init(
        weekSchedule: WeekSchedule,
        activeSemester: SemesterType,
        clockState: ScheduleClockState,
        notesByKey: [String: LessonNote] = [:],
        onSelectDay: @escaping (Int) -> Void,
        onOpenSubject: @escaping (String) -> Void
    ) {
        self.weekSchedule = weekSchedule
        self.activeSemester = activeSemester
        self.clockState = clockState
        self.notesByKey = notesByKey
        self.onSelectDay = onSelectDay
        self.onOpenSubject = onOpenSubject
    }

    private var activeSlotNumbers: [Int] {
        var maxSlot = 5
        for day in weekSchedule.days {
            for lesson in day.lessons {
                if lesson.lessonNumber > maxSlot {
                    maxSlot = min(lesson.lessonNumber, 7)
                }
            }
        }
        return Array(1...maxSlot)
    }

    private var totalLessonsCount: Int {
        weekSchedule.days.reduce(0) { sum, day in
            guard !day.isDayOff else { return sum }
            return sum + day.lessons.filter { !$0.isCancelled && !$0.isExcluded }.count
        }
    }

    private var activeDaysCount: Int {
        weekSchedule.days.filter { !$0.isDayOff && $0.lessons.contains(where: { !$0.isCancelled && !$0.isExcluded }) }.count
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Summary Strip
                HStack {
                    Label("\(activeSemester.shortName) · Неделя \(weekSchedule.weekNumber)", systemImage: "calendar.badge.clock")
                        .font(.caption.bold())
                        .foregroundColor(.primary)

                    Spacer()

                    Text("Учебных дней: \(activeDaysCount) · Пар: \(totalLessonsCount)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .liquidGlassCard(cornerRadius: 16, reducedTransparency: reducedTransparency)
                .padding(.horizontal)

                // Grid Container
                VStack(spacing: 6) {
                    // Column headers (Slot + ПН..СБ)
                    HStack(spacing: 5) {
                        Text("№")
                            .font(.caption2.bold())
                            .foregroundColor(.secondary)
                            .frame(width: 24)

                        ForEach(weekSchedule.days) { day in
                            let isToday = Calendar.current.isDateInToday(day.date)
                            Button(action: {
                                HapticsService.shared.selection()
                                onSelectDay(day.dayOfWeek)
                            }) {
                                VStack(spacing: 2) {
                                    Text(day.dayNameShort)
                                        .font(.caption2.bold())
                                        .foregroundColor(isToday ? .uniNextSky : .primary)
                                    Text(DateUtils.formatDisplayDateShort(day.date))
                                        .font(.system(size: 9).monospacedDigit())
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isToday ? Color.uniNextSky.opacity(0.16) : Color.secondary.opacity(0.08))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Rows per lesson slot (1...5/7)
                    ForEach(activeSlotNumbers, id: \.self) { slot in
                        HStack(alignment: .top, spacing: 5) {
                            Text("\(slot)")
                                .font(.caption2.bold().monospacedDigit())
                                .foregroundColor(.secondary)
                                .frame(width: 24, height: 56)

                            ForEach(weekSchedule.days) { day in
                                gridCell(day: day, slot: slot)
                            }
                        }
                    }
                }
                .padding(10)
                .liquidGlassCard(cornerRadius: 20, reducedTransparency: reducedTransparency)
                .padding(.horizontal)
            }
            .padding(.top, 4)
            .padding(.bottom, 96)
        }
    }

    @ViewBuilder
    private func gridCell(day: DaySchedule, slot: Int) -> some View {
        let isToday = Calendar.current.isDateInToday(day.date)
        let matching = day.isDayOff ? [] : day.lessons.filter { $0.lessonNumber == slot && !$0.isCancelled }
        let primary = matching.first(where: { !$0.isExcluded && !$0.isSkipped }) ?? matching.first

        if let item = primary {
            let isLive = isToday && clockState.currentLessonNumber == slot && !item.isExcluded && !item.isSkipped
            let accent = item.isCustom ? Color.uniCustomPurple : lessonTypeColor(for: item.lessonType)
            let isoDate = DateUtils.isoDateFormatter.string(from: day.date)
            let hasNote = notesByKey["\(isoDate)#\(item.lessonNumber)#\(item.subjectName)"] != nil

            Button(action: {
                HapticsService.shared.selection()
                onOpenSubject(item.subjectName)
            }) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(accent)
                            .frame(width: 3, height: 10)

                        Text(item.lessonType.isEmpty ? "ЛС" : item.lessonType)
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(accent)
                            .lineLimit(1)

                        Spacer(minLength: 1)

                        if isLive {
                            Circle()
                                .fill(Color.uniLiveEmerald)
                                .frame(width: 5, height: 5)
                        } else if hasNote {
                            Circle()
                                .fill(Color.uniNextSky)
                                .frame(width: 4.5, height: 4.5)
                        }
                    }

                    Text(item.subjectName)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(item.isSkipped || item.isExcluded ? .secondary : .primary)
                        .strikethrough(item.isSkipped || item.isExcluded)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: 0)

                    if !item.room.isEmpty {
                        Text(item.room)
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(5)
                .frame(maxWidth: .infinity, minHeight: 56, maxHeight: 56, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            isLive
                                ? Color.uniLiveEmerald.opacity(colorScheme == .dark ? 0.24 : 0.16)
                                : accent.opacity(colorScheme == .dark ? 0.14 : 0.10)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            isLive ? Color.uniLiveEmerald.opacity(0.75) : accent.opacity(0.25),
                            lineWidth: isLive ? 1.2 : 0.7
                        )
                )
            }
            .buttonStyle(.plain)
        } else {
            Button(action: {
                HapticsService.shared.selection()
                onSelectDay(day.dayOfWeek)
            }) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        day.isDayOff
                            ? Color.uniWindowAmber.opacity(0.06)
                            : Color.secondary.opacity(0.05)
                    )
                    .frame(maxWidth: .infinity, minHeight: 56, maxHeight: 56)
                    .overlay(
                        day.isDayOff
                            ? Image(systemName: "sun.max")
                                .font(.system(size: 10))
                                .foregroundColor(.uniWindowAmber.opacity(0.6))
                            : nil
                    )
            }
            .buttonStyle(.plain)
        }
    }
}
