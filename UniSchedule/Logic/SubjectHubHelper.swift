import Foundation

public struct SubjectLink: Identifiable, Codable, Equatable, Hashable {
    public let id: String
    public var title: String
    public var url: String

    public init(id: String = UUID().uuidString, title: String, url: String) {
        let cleanId = id.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = cleanId.isEmpty ? UUID().uuidString : cleanId
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.url = url.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public struct CourseProgress: Equatable {
    public let totalLessons: Int
    public let passedLessons: Int
    public let remainingLessons: Int
    public let progressPercent: Int

    public init(totalLessons: Int, passedLessons: Int) {
        let safeTotal = max(0, totalLessons)
        let safePassed = max(0, min(safeTotal, passedLessons))
        self.totalLessons = safeTotal
        self.passedLessons = safePassed
        self.remainingLessons = max(0, safeTotal - safePassed)
        self.progressPercent = safeTotal > 0
            ? Int((Double(safePassed) * 100.0 / Double(safeTotal)).rounded())
            : 0
    }

    public func formatSummary() -> String {
        if totalLessons <= 0 {
            return "Нет запланированных пар в семестре"
        }
        if remainingLessons == 0 {
            return "Пройдено \(passedLessons) из \(totalLessons) пар · курс завершён"
        }
        return "Пройдено \(passedLessons) из \(totalLessons) пар · осталось \(remainingLessons)"
    }
}

public struct TeacherTypeGroup: Identifiable, Equatable {
    public var id: String { "\(rawTypeCode)#\(lessonTypeLabel)" }
    public let lessonTypeLabel: String
    public let rawTypeCode: String
    public let teachers: [String]

    public init(lessonTypeLabel: String, rawTypeCode: String, teachers: [String]) {
        self.lessonTypeLabel = lessonTypeLabel
        self.rawTypeCode = rawTypeCode
        self.teachers = teachers
    }
}

public enum SubjectHubHelper {
    public static func buildCourseProgress(
        subjectName: String,
        items: [ScheduleItem],
        weekCalculator: WeekCalculator,
        holidayChecker: HolidayChecker = .shared,
        today: Date = Date()
    ) -> CourseProgress {
        let targetSub = subjectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !targetSub.isEmpty else {
            return CourseProgress(totalLessons: 0, passedLessons: 0)
        }

        let matching = items.filter {
            !$0.isCancelled &&
            $0.subjectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == targetSub
        }
        guard !matching.isEmpty else {
            return CourseProgress(totalLessons: 0, passedLessons: 0)
        }

        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: today)
        let nowTime = DateUtils.timeFormatter.string(from: today)

        var total = 0
        var passed = 0

        for week in 1...SemesterManager.totalWeeks {
            guard let monday = weekCalculator.getMondayOfWeek(weekNumber: week) else { continue }
            let weekType = weekCalculator.isEvenWeek(week) ? Constants.weekTypeEven : Constants.weekTypeOdd

            for dow in 1...6 {
                let date = DateUtils.dateForDayInWeek(monday: monday, dayOfWeek: dow)
                if holidayChecker.isDayOff(date: date) { continue }

                let dayLessons = matching.filter {
                    $0.dayOfWeek == dow &&
                    $0.weekType.lowercased() == weekType &&
                    $0.isActiveOnWeek(week)
                }
                guard !dayLessons.isEmpty else { continue }

                var seenSlots = Set<Int>()
                let times = Constants.getLessonTimes(dayOfWeek: dow)
                let dayStart = cal.startOfDay(for: date)

                for item in dayLessons where seenSlots.insert(item.lessonNumber).inserted {
                    total += 1
                    if dayStart < todayStart {
                        passed += 1
                    } else if dayStart == todayStart {
                        if item.lessonNumber >= 1 && item.lessonNumber <= times.count {
                            if times[item.lessonNumber - 1].end <= nowTime {
                                passed += 1
                            }
                        }
                    }
                }
            }
        }

        return CourseProgress(totalLessons: total, passedLessons: passed)
    }

    public static func groupTeachersByType(
        subjectName: String,
        items: [ScheduleItem]
    ) -> [TeacherTypeGroup] {
        let targetSub = subjectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !targetSub.isEmpty else { return [] }

        var byType: [String: (label: String, raw: String, teachers: [String])] = [:]
        let separators = CharacterSet(charactersIn: ",;/")

        for item in items where !shouldSkipItem(item, targetSub: targetSub) {
            let rawCode = item.lessonType.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = humanLessonTypeLabel(rawCode)
            let bucketKey = label.lowercased()

            var entry = byType[bucketKey] ?? (label: label, raw: rawCode, teachers: [])
            let parts = item.teacherName.components(separatedBy: separators)
            for part in parts {
                let t = part.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty, t != "-", t != "—" else { continue }
                if !entry.teachers.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
                    entry.teachers.append(t)
                }
            }
            byType[bucketKey] = entry
        }

        let priority = ["Лекция": 0, "Практика": 1, "Лабораторная": 2, "Экзамен": 3, "Занятие": 4]
        return byType.values
            .filter { !$0.teachers.isEmpty }
            .sorted { a, b in
                let pa = priority[a.label] ?? 9
                let pb = priority[b.label] ?? 9
                if pa != pb { return pa < pb }
                return a.label < b.label
            }
            .map {
                TeacherTypeGroup(
                    lessonTypeLabel: $0.label,
                    rawTypeCode: $0.raw,
                    teachers: $0.teachers.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
                )
            }
    }

    private static func shouldSkipItem(_ item: ScheduleItem, targetSub: String) -> Bool {
        item.isCancelled || item.subjectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() != targetSub
    }

    public static func humanLessonTypeLabel(_ rawCode: String) -> String {
        switch rawCode.trimmingCharacters(in: .whitespacesAndNewlines) {
        case Constants.lessonTypeLecture, Constants.lessonTypeOnlineLecture:
            return "Лекция"
        case Constants.lessonTypePractice, Constants.lessonTypeOnlinePractice:
            return "Практика"
        case Constants.lessonTypeLab:
            return "Лабораторная"
        case Constants.lessonTypeExam:
            return "Экзамен"
        default:
            return "Занятие"
        }
    }

    public static func filterNotesForSubject(_ subjectName: String, notes: [LessonNote]) -> [LessonNote] {
        let targetSub = subjectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !targetSub.isEmpty else { return [] }
        return notes
            .filter { $0.subjectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == targetSub }
            .sorted { a, b in
                if a.isCompleted != b.isCompleted {
                    return !a.isCompleted && b.isCompleted
                }
                if a.dateString != b.dateString {
                    return a.dateString < b.dateString
                }
                return a.lessonNumber < b.lessonNumber
            }
    }

    public static func normalizeUrl(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: { $0.isWhitespace }) else { return nil }

        let low = trimmed.lowercased()
        if low.hasPrefix("javascript:") || low.hasPrefix("file:") || low.hasPrefix("data:") {
            return nil
        }

        let candidate = low.contains("://") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host,
              host.contains(".") else {
            return nil
        }
        return url.absoluteString
    }

    public static func extractHostLabel(_ urlString: String) -> String {
        guard let url = URL(string: urlString), let host = url.host else {
            return urlString
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
