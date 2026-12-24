import Foundation

public struct ExamItem: Identifiable, Codable, Equatable, Hashable {
    public static let typeExam = "Экзамен"
    public static let typeCredit = "Зачет"
    public static let typeDefense = "Защита"
    public static let typeConsultation = "Консультация"

    public static let sourceGroup = "group"
    public static let sourceTeacher = "teacher"

    public static let studyFormFulltime = "fulltime"
    public static let studyFormParttime = "parttime"

    public var id: String
    public let date: String
    public var lessonStart: Int
    public var lessonEnd: Int
    public let groupName: String
    public let teacherName: String
    public let subjectName: String
    public let examType: String
    public let room: String
    public let source: String
    public let studyForm: String

    public init(
        id: String? = nil,
        date: String,
        lessonStart: Int,
        lessonEnd: Int? = nil,
        groupName: String,
        teacherName: String,
        subjectName: String,
        examType: String = ExamItem.typeExam,
        room: String = "",
        source: String = ExamItem.sourceGroup,
        studyForm: String = ExamItem.studyFormFulltime
    ) {
        let resolvedEnd = lessonEnd ?? lessonStart
        self.date = date
        self.lessonStart = lessonStart
        self.lessonEnd = resolvedEnd
        self.groupName = groupName
        self.teacherName = teacherName
        self.subjectName = subjectName
        self.examType = examType
        self.room = room
        self.source = source
        self.studyForm = studyForm
        self.id = id ?? Self.makeId(
            source: source,
            groupName: groupName,
            teacherName: teacherName,
            date: date,
            lessonStart: lessonStart,
            lessonEnd: resolvedEnd,
            subjectName: subjectName,
            examType: examType,
            room: room
        )
    }

    internal static func makeId(
        source: String,
        groupName: String,
        teacherName: String,
        date: String,
        lessonStart: Int,
        lessonEnd: Int,
        subjectName: String,
        examType: String,
        room: String
    ) -> String {
        "\(source)|\(groupName)|\(teacherName)|\(date)|\(lessonStart)-\(lessonEnd)|\(subjectName)|\(examType)|\(room)"
    }

    public var timeRange: String {
        Constants.getExamTimeRange(lessonStart: lessonStart, lessonEnd: lessonEnd)
    }

    public var slotLabel: String {
        guard lessonStart >= 1 else { return "" }
        return lessonEnd > lessonStart ? "\(lessonStart)–\(lessonEnd) пара" : "\(lessonStart) пара"
    }

    public var shortTypeBadge: String {
        switch examType {
        case Self.typeExam:
            return "Экз"
        case Self.typeCredit:
            return "Зач"
        case Self.typeDefense:
            return "Защ"
        case Self.typeConsultation:
            return "Конс"
        default:
            let trimmed = examType.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Экз" : String(trimmed.prefix(4))
        }
    }

    public static func extractParentGroup(_ groupName: String) -> String? {
        let trimmed = groupName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastDash = trimmed.lastIndex(of: "-") else { return nil }
        let suffix = trimmed[trimmed.index(after: lastDash)...]
        guard !suffix.isEmpty, suffix.allSatisfy({ $0 >= "0" && $0 <= "9" }) else { return nil }
        let prefix = trimmed[..<lastDash]
        guard prefix.contains("-") else { return nil }
        return String(prefix)
    }

    public static func countUpcomingExams(_ exams: [ExamItem], today: Date = DateUtils.today) -> Int {
        let startOfToday = Calendar.current.startOfDay(for: today)
        return exams.filter { exam in
            guard let parsed = DateUtils.parseISODate(exam.date) else { return true }
            return Calendar.current.startOfDay(for: parsed) >= startOfToday
        }.count
    }

    public static func nearestUpcomingDays(_ exams: [ExamItem], today: Date = DateUtils.today) -> Int? {
        let startOfToday = Calendar.current.startOfDay(for: today)
        var best: Int? = nil
        for exam in exams {
            guard let parsed = DateUtils.parseISODate(exam.date) else { continue }
            let diff = DateUtils.daysBetween(startOfToday, parsed)
            if diff >= 0 {
                best = best.map { min($0, diff) } ?? diff
            }
        }
        return best
    }

    public static func formatUpcomingPillText(_ exams: [ExamItem], today: Date = DateUtils.today) -> String? {
        guard let days = nearestUpcomingDays(exams, today: today) else { return nil }
        if days == 0 { return "🎓 Сессия · сегодня" }
        if days == 1 { return "🎓 Сессия · завтра" }
        return "🎓 Сессия · через \(days) дн."
    }

    private static let shortMonthsRu = ["янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"]
    private static let shortWeekdaysRu = ["ВС", "ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ"]

    public static func formatDateHeader(isoDate: String) -> String {
        let trimmed = isoDate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "—" }
        guard let date = DateUtils.parseISODate(trimmed) else { return trimmed }
        let cal = Calendar.current
        let day = cal.component(.day, from: date)
        let month = cal.component(.month, from: date)
        let weekday = cal.component(.weekday, from: date)
        let monthLabel = (1...12).contains(month) ? shortMonthsRu[month - 1] : ""
        let weekdayLabel = (1...7).contains(weekday) ? shortWeekdaysRu[weekday - 1] : ""
        return "\(day) \(monthLabel) · \(weekdayLabel)"
    }
}

public struct ExamChange: Equatable, Codable {
    public enum ChangeType: String, Codable {
        case added
        case removed
        case modified
    }

    public let type: ChangeType
    public let oldExam: ExamItem?
    public let newExam: ExamItem?

    public init(type: ChangeType, oldExam: ExamItem? = nil, newExam: ExamItem? = nil) {
        self.type = type
        self.oldExam = oldExam
        self.newExam = newExam
    }
}

public enum ExamDiffComputer {
    public static func findExamChanges(oldExams: [ExamItem], newExams: [ExamItem]) -> [ExamChange] {
        var newCounts: [String: Int] = [:]
        for exam in newExams {
            newCounts[examSignature(exam), default: 0] += 1
        }
        var oldOnly: [ExamItem] = []
        for exam in oldExams {
            let sig = examSignature(exam)
            if let remaining = newCounts[sig], remaining > 0 {
                newCounts[sig] = remaining - 1
            } else {
                oldOnly.append(exam)
            }
        }

        var oldCounts: [String: Int] = [:]
        for exam in oldExams {
            oldCounts[examSignature(exam), default: 0] += 1
        }
        var newOnly: [ExamItem] = []
        for exam in newExams {
            let sig = examSignature(exam)
            if let remaining = oldCounts[sig], remaining > 0 {
                oldCounts[sig] = remaining - 1
            } else {
                newOnly.append(exam)
            }
        }

        var newKeyIndices: [String: [Int]] = [:]
        for (idx, exam) in newOnly.enumerated() {
            newKeyIndices[examLogicalKey(exam), default: []].append(idx)
        }
        var newCursor: [String: Int] = [:]
        var usedNew = Array(repeating: false, count: newOnly.count)
        var changes: [ExamChange] = []

        for oldExam in oldOnly {
            let key = examLogicalKey(oldExam)
            let cursor = newCursor[key, default: 0]
            if let indices = newKeyIndices[key], cursor < indices.count {
                let matchedIdx = indices[cursor]
                newCursor[key] = cursor + 1
                usedNew[matchedIdx] = true
                changes.append(ExamChange(type: .modified, oldExam: oldExam, newExam: newOnly[matchedIdx]))
            } else {
                changes.append(ExamChange(type: .removed, oldExam: oldExam, newExam: nil))
            }
        }

        for (idx, newExam) in newOnly.enumerated() where !usedNew[idx] {
            changes.append(ExamChange(type: .added, oldExam: nil, newExam: newExam))
        }

        return changes
    }

    public static func formatExamChangeEntry(_ change: ExamChange) -> String {
        switch change.type {
        case .added:
            guard let newExam = change.newExam else { return "" }
            return "+ Сессия: \(formatSummary(newExam))"
        case .removed:
            guard let oldExam = change.oldExam else { return "" }
            return "− Сессия: \(formatSummary(oldExam)) (отменён)"
        case .modified:
            guard let oldExam = change.oldExam, let newExam = change.newExam else { return "" }
            let type = newExam.examType.trimmingCharacters(in: .whitespacesAndNewlines)
            let typePart = type.isEmpty ? "" : " (\(type))"
            return "⇄ Сессия: \(newExam.subjectName)\(typePart) — \(formatWhenWhere(oldExam)) → \(formatWhenWhere(newExam))"
        }
    }

    public static func formatNotificationBody(
        selectionName: String,
        scheduleDiff: ScheduleDiffResult?,
        examChanges: [ExamChange]
    ) -> (title: String, body: String)? {
        let hasSchedule = scheduleDiff.map { !$0.isEmpty } ?? false
        let hasExams = !examChanges.isEmpty
        guard hasSchedule || hasExams else { return nil }

        let title: String
        if hasSchedule && hasExams {
            title = "Изменения в расписании и сессии · \(selectionName)"
        } else if hasSchedule {
            title = "Обновление расписания · \(selectionName)"
        } else {
            title = "Изменения в сессии · \(selectionName)"
        }

        var lines: [String] = []
        if hasSchedule, let diff = scheduleDiff {
            lines.append(diff.summaryText)
        }
        if hasExams {
            let maxEntries = 4
            for change in examChanges.prefix(maxEntries) {
                let entry = formatExamChangeEntry(change)
                if !entry.isEmpty {
                    lines.append(entry)
                }
            }
            if examChanges.count > maxEntries {
                lines.append("…и ещё \(examChanges.count - maxEntries)")
            }
        }

        return (title, lines.joined(separator: "\n"))
    }

    private static func examSignature(_ exam: ExamItem) -> String {
        "\(exam.date)|\(exam.lessonStart)-\(exam.lessonEnd)|\(exam.subjectName.lowercased())|\(exam.examType.lowercased())|\(exam.teacherName.lowercased())|\(exam.room.lowercased())|\(exam.groupName.lowercased())"
    }

    private static func examLogicalKey(_ exam: ExamItem) -> String {
        "\(exam.subjectName.lowercased())|\(exam.examType.lowercased())"
    }

    private static func shortDateLabel(_ isoDate: String) -> String {
        guard let parsed = DateUtils.parseISODate(isoDate) else { return isoDate }
        return DateUtils.formatDisplayDateShort(parsed)
    }

    private static func formatSummary(_ exam: ExamItem) -> String {
        let dateLabel = shortDateLabel(exam.date)
        let slot = exam.slotLabel
        let prefix = [dateLabel, slot].filter { !$0.isEmpty }.joined(separator: ", ")

        var metaParts: [String] = []
        let type = exam.examType.trimmingCharacters(in: .whitespacesAndNewlines)
        if !type.isEmpty { metaParts.append(type) }
        let room = exam.room.trimmingCharacters(in: .whitespacesAndNewlines)
        if !room.isEmpty { metaParts.append("ауд. \(room)") }
        let meta = metaParts.isEmpty ? "" : " (\(metaParts.joined(separator: " · ")))"
        let subject = exam.subjectName.trimmingCharacters(in: .whitespacesAndNewlines)

        return prefix.isEmpty ? "\(subject)\(meta)" : "\(prefix): \(subject)\(meta)"
    }

    private static func formatWhenWhere(_ exam: ExamItem) -> String {
        let dateLabel = shortDateLabel(exam.date)
        let slot = exam.slotLabel
        let base = [dateLabel, slot].filter { !$0.isEmpty }.joined(separator: ", ")
        let room = exam.room.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !room.isEmpty else { return base }
        return base.isEmpty ? "ауд. \(room)" : "\(base) · ауд. \(room)"
    }
}
