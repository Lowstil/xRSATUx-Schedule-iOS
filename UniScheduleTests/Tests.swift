import XCTest
@testable import UniSchedule

final class UniScheduleTests: XCTestCase {

    func testWeekCalculator() {
        let semesterStart = DateUtils.isoDateFormatter.date(from: "2026-09-01")!
        let calc = WeekCalculator(semesterStartDate: semesterStart)
        
        // 2026-09-01 is week 1 (odd)
        XCTAssertEqual(calc.getWeekNumber(for: semesterStart), 1)
        XCTAssertTrue(calc.isOddWeek(1))
        XCTAssertFalse(calc.isEvenWeek(1))
        
        // 14 days later is week 3
        let twoWeeksLater = Calendar.current.date(byAdding: .day, value: 14, to: semesterStart)!
        XCTAssertEqual(calc.getWeekNumber(for: twoWeeksLater), 3)
        XCTAssertEqual(calc.getWeekType(for: twoWeeksLater), Constants.weekTypeOdd)
        
        // 7 days later is week 2 (even)
        let oneWeekLater = Calendar.current.date(byAdding: .day, value: 7, to: semesterStart)!
        XCTAssertEqual(calc.getWeekNumber(for: oneWeekLater), 2)
        XCTAssertEqual(calc.getWeekType(for: oneWeekLater), Constants.weekTypeEven)
    }

    func testHolidayChecker() {
        let checker = HolidayChecker.shared
        
        // Jan 1 is holiday (New Year)
        let newYear = DateUtils.isoDateFormatter.date(from: "2026-01-01")!
        XCTAssertTrue(checker.isHoliday(date: newYear))
        XCTAssertTrue(checker.isDayOff(date: newYear))
        
        // May 9 is Victory Day
        let victoryDay = DateUtils.isoDateFormatter.date(from: "2026-05-09")!
        XCTAssertTrue(checker.isHoliday(date: victoryDay))
        
        // Sunday is weekend
        // 2026-11-01 is Sunday
        let sunday = DateUtils.isoDateFormatter.date(from: "2026-11-01")!
        XCTAssertTrue(checker.isWeekend(date: sunday))
        XCTAssertTrue(checker.isDayOff(date: sunday))
    }

    func testScheduleItemActiveWeek() {
        var item = ScheduleItem(
            weekType: "odd",
            dayOfWeek: 1,
            lessonNumber: 1,
            groupName: "ИВБ-24",
            teacherName: "Иванов И.И.",
            subjectName: "Физика",
            lessonType: "Л",
            room: "Г-100",
            weekSpec: "1-10,12"
        )
        
        XCTAssertTrue(item.isActiveOnWeek(1))
        XCTAssertTrue(item.isActiveOnWeek(5))
        XCTAssertTrue(item.isActiveOnWeek(10))
        XCTAssertFalse(item.isActiveOnWeek(11))
        XCTAssertTrue(item.isActiveOnWeek(12))
        XCTAssertFalse(item.isActiveOnWeek(13))
        
        // Empty weekSpec means active all weeks
        item.weekSpec = ""
        XCTAssertTrue(item.isActiveOnWeek(15))
    }

    func testScheduleClock() {
        // Test parsing lesson times
        let timesWeekday = Constants.getLessonTimes(dayOfWeek: 1)
        XCTAssertEqual(timesWeekday.count, 7)
        XCTAssertEqual(timesWeekday[0].start, "08:30")
        XCTAssertEqual(timesWeekday[0].end, "10:05")
        
        // Saturday has different bell schedule
        let timesSat = Constants.getLessonTimes(dayOfWeek: 6)
        XCTAssertEqual(timesSat[2].start, "12:00") // 12:00 instead of 12:40
    }

    func testAttendanceFormatSkips() {
        XCTAssertEqual(AttendanceManager.formatSkips(0), "0 Н-ок")
        XCTAssertEqual(AttendanceManager.formatSkips(1), "1 Н-ка")
        XCTAssertEqual(AttendanceManager.formatSkips(2), "2 Н-ки")
        XCTAssertEqual(AttendanceManager.formatSkips(3), "3 Н-ки")
        XCTAssertEqual(AttendanceManager.formatSkips(4), "4 Н-ки")
        XCTAssertEqual(AttendanceManager.formatSkips(5), "5 Н-ок")
        XCTAssertEqual(AttendanceManager.formatSkips(11), "11 Н-ок")
        XCTAssertEqual(AttendanceManager.formatSkips(12), "12 Н-ок")
        XCTAssertEqual(AttendanceManager.formatSkips(21), "21 Н-ка")
        XCTAssertEqual(AttendanceManager.formatSkips(22), "22 Н-ки")
        XCTAssertEqual(AttendanceManager.formatSkips(25), "25 Н-ок")
    }

    func testAttendanceStatusAndWarning() {
        let saNormal = AttendanceManager.SubjectAttendance(subjectName: "Математика", totalPlanned: 10, missedCount: 2, attendedCount: 8, attendancePercent: 80)
        XCTAssertFalse(saNormal.hasWarning)
        
        let saWarning = AttendanceManager.SubjectAttendance(subjectName: "Физика", totalPlanned: 10, missedCount: 3, attendedCount: 7, attendancePercent: 70)
        XCTAssertTrue(saWarning.hasWarning)
        
        let saManySkips = AttendanceManager.SubjectAttendance(subjectName: "Информатика", totalPlanned: 10, missedCount: 5, attendedCount: 5, attendancePercent: 50)
        XCTAssertTrue(saManySkips.hasWarning)
        
        var item = ScheduleItem(
            weekType: "odd",
            dayOfWeek: 1,
            lessonNumber: 1,
            groupName: "ИВБ-24",
            teacherName: "Иванов И.И.",
            subjectName: "Физика",
            lessonType: "Л",
            room: "Г-100"
        )
        XCTAssertEqual(item.attendanceStatus, .none)
        item.isAttended = true
        XCTAssertEqual(item.attendanceStatus, .attended)
        item.isAttended = false
        item.isSkipped = true
        XCTAssertEqual(item.attendanceStatus, .skipped)
    }

    // MARK: - 3.0 Tests

    func testInitialScheduleDate() {
        XCTAssertNil(DateUtils.initialScheduleDate(nil))

        // 2026-11-01 is Sunday -> should advance to Monday 2026-11-02
        let sunday = DateUtils.isoDateFormatter.date(from: "2026-11-01")!
        let monday = DateUtils.isoDateFormatter.date(from: "2026-11-02")!
        let resolvedSunday = DateUtils.initialScheduleDate(sunday)
        XCTAssertNotNil(resolvedSunday)
        XCTAssertEqual(
            DateUtils.isoDateFormatter.string(from: resolvedSunday!),
            DateUtils.isoDateFormatter.string(from: monday)
        )

        // Monday through Saturday stay on the same date
        let wednesday = DateUtils.isoDateFormatter.date(from: "2026-11-04")!
        XCTAssertEqual(DateUtils.initialScheduleDate(wednesday), wednesday)

        let saturday = DateUtils.isoDateFormatter.date(from: "2026-11-07")!
        XCTAssertEqual(DateUtils.initialScheduleDate(saturday), saturday)
    }

    func testScheduleFilterSortingGapsAndEntries() {
        let filter = ScheduleFilter(holidayChecker: .shared)
        let l3 = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 3,
            groupName: "ИВБ-24", teacherName: "Иванов И.И.",
            subjectName: "Математика", lessonType: "Л", room: "1-201"
        )
        let l1 = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 1,
            groupName: "ИВБ-24", teacherName: "Петров П.П.",
            subjectName: "Физика", lessonType: "П", room: "Г-105"
        )
        let l2Cancelled = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 2,
            groupName: "ИВБ-24", teacherName: "Сидоров С.С.",
            subjectName: "Химия", lessonType: "ЛР", room: "2-301",
            isCancelled: true
        )
        let l4Excluded = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 4,
            groupName: "ИВБ-24", teacherName: "Сидоров С.С.",
            subjectName: "История", lessonType: "П", room: "1-101",
            isExcluded: true
        )
        let l5Skipped = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 5,
            groupName: "ИВБ-24", teacherName: "Сидоров С.С.",
            subjectName: "Английский", lessonType: "П", room: "1-102",
            isSkipped: true
        )
        let l6Active = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 6,
            groupName: "ИВБ-24", teacherName: "Кузнецов К.К.",
            subjectName: "Программирование", lessonType: "ЛР", room: "Г-302"
        )

        // Ascending sort in filterLessonsForDay
        let sorted = filter.filterLessonsForDay(
            allItems: [l3, l1],
            dayOfWeek: 1,
            weekType: "odd",
            weekNumber: 1
        )
        XCTAssertEqual(sorted.map(\.lessonNumber), [1, 3])

        // Weekday gaps: between 1 (ends 10:05) and 3 (starts 12:40) -> 155 min ("2 ч 35 мин"), ignoring cancelled #2;
        // between 3 (ends 14:15) and 6 (starts 18:00) -> 225 min ("3 ч 45 мин"), ignoring excluded #4 and skipped #5.
        let weekdayGaps = ScheduleFilter.computeGaps(
            for: [l6Active, l2Cancelled, l3, l5Skipped, l1, l4Excluded],
            dayOfWeek: 1
        )
        XCTAssertEqual(weekdayGaps.count, 2)
        XCTAssertEqual(weekdayGaps[0].afterLessonNumber, 1)
        XCTAssertEqual(weekdayGaps[0].beforeLessonNumber, 3)
        XCTAssertEqual(weekdayGaps[0].startTime, "10:05")
        XCTAssertEqual(weekdayGaps[0].endTime, "12:40")
        XCTAssertEqual(weekdayGaps[0].durationMinutes, 155)
        XCTAssertEqual(weekdayGaps[0].formattedDuration, "2 ч 35 мин")

        XCTAssertEqual(weekdayGaps[1].afterLessonNumber, 3)
        XCTAssertEqual(weekdayGaps[1].beforeLessonNumber, 6)
        XCTAssertEqual(weekdayGaps[1].startTime, "14:15")
        XCTAssertEqual(weekdayGaps[1].endTime, "18:00")
        XCTAssertEqual(weekdayGaps[1].durationMinutes, 225)
        XCTAssertEqual(weekdayGaps[1].formattedDuration, "3 ч 45 мин")

        // Saturday uses weekend bell schedule (lesson 3 starts 12:00, not 12:40 -> 115 min = "1 ч 55 мин")
        let satGaps = ScheduleFilter.computeGaps(for: [l1, l3], dayOfWeek: 6)
        XCTAssertEqual(satGaps.count, 1)
        XCTAssertEqual(satGaps[0].startTime, "10:05")
        XCTAssertEqual(satGaps[0].endTime, "12:00")
        XCTAssertEqual(satGaps[0].durationMinutes, 115)
        XCTAssertEqual(satGaps[0].formattedDuration, "1 ч 55 мин")

        // buildDayScheduleEntries interleaves gaps right before target lessons
        let entries = ScheduleFilter.buildDayScheduleEntries(for: [l3, l1], dayOfWeek: 1)
        XCTAssertEqual(entries.count, 3)
        if case .lesson(let first) = entries[0] {
            XCTAssertEqual(first.lessonNumber, 1)
        } else {
            XCTFail("Expected lesson 1 first")
        }
        if case .gap(let gap) = entries[1] {
            XCTAssertEqual(gap.afterLessonNumber, 1)
            XCTAssertEqual(gap.beforeLessonNumber, 3)
        } else {
            XCTFail("Expected gap between 1 and 3")
        }
        if case .lesson(let second) = entries[2] {
            XCTAssertEqual(second.lessonNumber, 3)
        } else {
            XCTFail("Expected lesson 3 last")
        }
    }

    func testAttendance30BudgetAndFormatting() {
        XCTAssertEqual(AttendanceManager.formatLessonsCount(0), "0 пар")
        XCTAssertEqual(AttendanceManager.formatLessonsCount(1), "1 пара")
        XCTAssertEqual(AttendanceManager.formatLessonsCount(2), "2 пары")
        XCTAssertEqual(AttendanceManager.formatLessonsCount(4), "4 пары")
        XCTAssertEqual(AttendanceManager.formatLessonsCount(5), "5 пар")
        XCTAssertEqual(AttendanceManager.formatLessonsCount(11), "11 пар")
        XCTAssertEqual(AttendanceManager.formatLessonsCount(21), "21 пара")

        XCTAssertEqual(AttendanceManager.computeSkipPercent(missed: 0, planned: 0), 0)
        XCTAssertEqual(AttendanceManager.computeSkipPercent(missed: 3, planned: 10), 30)
        XCTAssertEqual(AttendanceManager.computeMaxAllowedSkips(planned: 10, limitPct: 30), 3)
        XCTAssertEqual(AttendanceManager.computeMaxAllowedSkips(planned: 10, limitPct: 25), 2)
        XCTAssertEqual(AttendanceManager.computeRemainingSkipBudget(missed: 1, planned: 10, limitPct: 30), 2)
        XCTAssertEqual(AttendanceManager.computeRemainingSkipBudget(missed: 4, planned: 10, limitPct: 30), -1)

        XCTAssertEqual(AttendanceManager.evaluateBudgetHealth(missed: 0, planned: 0, limitPct: 30), .safe)
        XCTAssertEqual(AttendanceManager.evaluateBudgetHealth(missed: 1, planned: 10, limitPct: 30), .safe)
        XCTAssertEqual(AttendanceManager.evaluateBudgetHealth(missed: 2, planned: 10, limitPct: 30), .warning)
        XCTAssertEqual(AttendanceManager.evaluateBudgetHealth(missed: 3, planned: 10, limitPct: 30), .warning)
        XCTAssertEqual(AttendanceManager.evaluateBudgetHealth(missed: 4, planned: 10, limitPct: 30), .exceeded)

        XCTAssertEqual(AttendanceManager.formatBudgetStatus(missed: 0, planned: 0, limitPct: 30), "Нет проведённых пар")
        XCTAssertEqual(AttendanceManager.formatBudgetStatus(missed: 0, planned: 3, limitPct: 20), "Пропусков нет · запас 0 пар")
        XCTAssertEqual(AttendanceManager.formatBudgetStatus(missed: 1, planned: 10, limitPct: 30), "Можно пропустить ещё 2 пары")
        XCTAssertEqual(AttendanceManager.formatBudgetStatus(missed: 2, planned: 10, limitPct: 30), "Последний запас: 1 пара")
        XCTAssertEqual(AttendanceManager.formatBudgetStatus(missed: 3, planned: 10, limitPct: 30), "Запас исчерпан (30%)")
        XCTAssertEqual(AttendanceManager.formatBudgetStatus(missed: 4, planned: 10, limitPct: 30), "Лимит превышен! (40%)")

        // skipLimitPercent validation with isolated UserDefaults suite
        let suiteName = "UniScheduleTests.Attendance.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = AttendanceManager(userDefaults: defaults)
        XCTAssertEqual(manager.skipLimitPercent, 30)
        manager.skipLimitPercent = 20
        XCTAssertEqual(manager.skipLimitPercent, 20)
        manager.skipLimitPercent = 25
        XCTAssertEqual(manager.skipLimitPercent, 25)
        manager.skipLimitPercent = 99
        XCTAssertEqual(manager.skipLimitPercent, 30)
    }

    func testScheduleDiffComputer() {
        let base1 = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 1,
            groupName: "ИВБ-24", teacherName: "Иванов И.И.",
            subjectName: "Физика", lessonType: "Л", room: "Г-100"
        )
        let base2 = ScheduleItem(
            weekType: "odd", dayOfWeek: 2, lessonNumber: 2,
            groupName: "ИВБ-24", teacherName: "Петров П.П.",
            subjectName: "Математика", lessonType: "П", room: "1-201"
        )
        let base3 = ScheduleItem(
            weekType: "even", dayOfWeek: 3, lessonNumber: 1,
            groupName: "ИВБ-24", teacherName: "Сидоров С.С.",
            subjectName: "Химия", lessonType: "ЛР", room: "2-105"
        )

        // Identical lists produce empty diff
        let emptyDiff = ScheduleDiffComputer.computeDiff(
            oldItems: [base1, base2],
            newItems: [base2, base1],
            targetName: "ИВБ-24",
            isGroup: true
        )
        XCTAssertTrue(emptyDiff.isEmpty)

        // Room changed, teacher changed, removed, and added
        var base1RoomChanged = base1
        base1RoomChanged.room = "Г-205"
        var base2TeacherChanged = base2
        base2TeacherChanged.teacherName = "Смирнов А.А."
        let addedItem = ScheduleItem(
            weekType: "odd", dayOfWeek: 4, lessonNumber: 3,
            groupName: "ИВБ-24", teacherName: "Кузнецов К.К.",
            subjectName: "Информатика", lessonType: "ЛР", room: "Г-302"
        )

        let diff = ScheduleDiffComputer.computeDiff(
            oldItems: [base1, base2, base3],
            newItems: [base1RoomChanged, base2TeacherChanged, addedItem],
            targetName: "ИВБ-24",
            isGroup: true
        )
        XCTAssertFalse(diff.isEmpty)
        XCTAssertEqual(diff.changes.count, 4)

        let kinds = Set(diff.changes.map(\.kind))
        XCTAssertTrue(kinds.contains(.roomChanged))
        XCTAssertTrue(kinds.contains(.teacherChanged))
        XCTAssertTrue(kinds.contains(.removed))
        XCTAssertTrue(kinds.contains(.added))

        let roomChange = diff.changes.first { $0.kind == .roomChanged }
        XCTAssertEqual(roomChange?.oldValue, "Г-100")
        XCTAssertEqual(roomChange?.newValue, "Г-205")

        let teacherChange = diff.changes.first { $0.kind == .teacherChanged }
        XCTAssertEqual(teacherChange?.oldValue, "Петров П.П.")
        XCTAssertEqual(teacherChange?.newValue, "Смирнов А.А.")
    }

    func testScheduleExporterFormatDayAsText() {
        let monday = DateUtils.isoDateFormatter.date(from: "2026-11-02")!
        let activeLesson = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 1,
            groupName: "ИВБ-24", teacherName: "Иванов И.И.",
            subjectName: "Физика", lessonType: "Л", room: "Г-100"
        )
        let cancelledLesson = ScheduleItem(
            weekType: "odd", dayOfWeek: 1, lessonNumber: 2,
            groupName: "ИВБ-24", teacherName: "Петров П.П.",
            subjectName: "Отменённый предмет", lessonType: "П", room: "1-202",
            isCancelled: true
        )
        let day = DaySchedule(
            dayOfWeek: 1,
            date: monday,
            lessons: [cancelledLesson, activeLesson],
            isDayOff: false
        )

        let exported = ScheduleExporter.formatDayAsText(day: day, targetName: "ИВБ-24", isGroup: true)
        XCTAssertTrue(exported.contains("Расписание · ИВБ-24"))
        XCTAssertTrue(exported.contains("Понедельник, 02.11.2026"))
        XCTAssertTrue(exported.contains("1 пара"))
        XCTAssertTrue(exported.contains("Физика"))
        XCTAssertTrue(exported.contains("ауд. Г-100"))
        XCTAssertTrue(exported.contains("Иванов И.И."))
        XCTAssertFalse(exported.contains("Отменённый предмет"))
    }

    // MARK: - 3.1 – 3.3.1 Tests

    func testSemesterManagerWindowAndDefaults() {
        let jan29 = DateUtils.isoDateFormatter.date(from: "2026-01-29")!
        let jan30 = DateUtils.isoDateFormatter.date(from: "2026-01-30")!
        let aug24 = DateUtils.isoDateFormatter.date(from: "2026-08-24")!
        let aug25 = DateUtils.isoDateFormatter.date(from: "2026-08-25")!

        XCTAssertEqual(SemesterManager.getCurrentWindowSemester(today: jan29), .fall)
        XCTAssertEqual(SemesterManager.getCurrentWindowSemester(today: jan30), .spring)
        XCTAssertEqual(SemesterManager.getCurrentWindowSemester(today: aug24), .spring)
        XCTAssertEqual(SemesterManager.getCurrentWindowSemester(today: aug25), .fall)

        // Monday normalization for getDefaultStart(for:refDate:)
        let nov16 = DateUtils.isoDateFormatter.date(from: "2026-11-16")!
        let fallStart = SemesterManager.getDefaultStart(for: .fall, refDate: nov16)
        XCTAssertEqual(DateUtils.isoDateFormatter.string(from: fallStart), "2026-08-31")
        XCTAssertEqual(DateUtils.toScheduleDayOfWeek(date: fallStart), 1)

        let springStart2027 = SemesterManager.getDefaultStart(for: .spring, refDate: nov16)
        XCTAssertEqual(DateUtils.isoDateFormatter.string(from: springStart2027), "2027-02-01")
        XCTAssertEqual(DateUtils.toScheduleDayOfWeek(date: springStart2027), 1)

        // 2026-02-01 is Sunday -> normalized Monday is 2026-01-26
        let feb15 = DateUtils.isoDateFormatter.date(from: "2026-02-15")!
        let springStart2026 = SemesterManager.getDefaultStart(for: .spring, refDate: feb15)
        XCTAssertEqual(DateUtils.isoDateFormatter.string(from: springStart2026), "2026-01-26")
        XCTAssertEqual(DateUtils.toScheduleDayOfWeek(date: springStart2026), 1)

        XCTAssertEqual(
            SemesterManager.describeSemester(.fall, startDate: fallStart),
            "Осенний семестр 2026/2027 уч.г., начался 31.08.2026"
        )
        XCTAssertEqual(
            SemesterManager.describeSemester(.spring, startDate: springStart2027),
            "Весенний семестр 2026/2027 уч.г., начался 01.02.2027"
        )
    }

    func testCustomEventMatchingAndWeekScheduleMerge() {
        let wedOdd = DateUtils.isoDateFormatter.date(from: "2026-09-02")!
        let monOdd = DateUtils.isoDateFormatter.date(from: "2026-08-31")!
        let monEven = DateUtils.isoDateFormatter.date(from: "2026-09-07")!

        // 1. Specific date event
        let oneTime = CustomEvent(
            targetName: "ИВБ-24",
            isGroup: true,
            dateIso: "2026-09-02",
            dayOfWeek: 3,
            weekType: CustomEventWeekFilter.both.rawValue,
            lessonNumber: 2,
            subjectName: "Консультация",
            room: "Г-417",
            note: "Перед зачётом"
        )
        XCTAssertFalse(oneTime.isRecurring)
        XCTAssertTrue(oneTime.matchesDate(wedOdd, dayOfWeek: 3, weekType: Constants.weekTypeOdd))
        XCTAssertFalse(oneTime.matchesDate(monOdd, dayOfWeek: 1, weekType: Constants.weekTypeOdd))

        // 2. Recurring event (odd / both)
        let recurringOdd = CustomEvent(
            targetName: "ИВБ-24",
            isGroup: true,
            dateIso: nil,
            dayOfWeek: 1,
            weekType: CustomEventWeekFilter.odd.rawValue,
            lessonNumber: 4,
            subjectName: "Проектная работа"
        )
        XCTAssertTrue(recurringOdd.isRecurring)
        XCTAssertTrue(recurringOdd.matchesDate(monOdd, dayOfWeek: 1, weekType: Constants.weekTypeOdd))
        XCTAssertFalse(recurringOdd.matchesDate(monEven, dayOfWeek: 1, weekType: Constants.weekTypeEven))

        let recurringBoth = CustomEvent(
            targetName: "ИВБ-24",
            isGroup: true,
            dateIso: "",
            dayOfWeek: 1,
            weekType: CustomEventWeekFilter.both.rawValue,
            lessonNumber: 1,
            subjectName: "Кураторский час"
        )
        XCTAssertTrue(recurringBoth.isRecurring)
        XCTAssertTrue(recurringBoth.matchesDate(monOdd, dayOfWeek: 1, weekType: Constants.weekTypeOdd))
        XCTAssertTrue(recurringBoth.matchesDate(monEven, dayOfWeek: 1, weekType: Constants.weekTypeEven))

        // toScheduleItem conversion
        let customItem = oneTime.toScheduleItem(dayOfWeek: 3, isGroup: true)
        XCTAssertTrue(customItem.isCustom)
        XCTAssertEqual(customItem.customEventId, oneTime.id)
        XCTAssertEqual(customItem.groupName, "ИВБ-24")
        XCTAssertEqual(customItem.transferNote, "Перед зачётом")

        let teacherEvent = CustomEvent(
            targetName: "Иванов И.И.",
            isGroup: false,
            dateIso: nil,
            dayOfWeek: 2,
            weekType: "both",
            lessonNumber: 3,
            subjectName: "Методический семинар"
        )
        let teacherItem = teacherEvent.toScheduleItem(dayOfWeek: 2, isGroup: false)
        XCTAssertEqual(teacherItem.teacherName, "Иванов И.И.")

        // Merging into ScheduleFilter.buildWeekSchedule
        let otherGroupEvent = CustomEvent(
            targetName: "АВБ-24",
            isGroup: true,
            dateIso: nil,
            dayOfWeek: 1,
            weekType: "both",
            lessonNumber: 2,
            subjectName: "Чужое событие"
        )
        let baseLesson = ScheduleItem(
            weekType: Constants.weekTypeOdd,
            dayOfWeek: 1,
            lessonNumber: 2,
            groupName: "ИВБ-24",
            teacherName: "Петров П.П.",
            subjectName: "Алгоритмы",
            lessonType: "Л",
            room: "1-108"
        )
        let filter = ScheduleFilter(holidayChecker: .shared)
        let week1 = filter.buildWeekSchedule(
            allItems: [baseLesson],
            weekNumber: 1,
            weekType: Constants.weekTypeOdd,
            mondayOfWeek: monOdd,
            customEvents: [recurringOdd, recurringBoth, otherGroupEvent],
            targetName: "ИВБ-24",
            isGroup: true
        )
        let mondayLessons = week1.days.first { $0.dayOfWeek == 1 }?.lessons ?? []
        XCTAssertEqual(mondayLessons.map(\.lessonNumber), [1, 2, 4])
        XCTAssertTrue(mondayLessons[0].isCustom)
        XCTAssertFalse(mondayLessons[1].isCustom)
        XCTAssertTrue(mondayLessons[2].isCustom)

        // Recurring events are excluded outside semester weeks 1...18
        let outOfRangeWeek = filter.buildWeekSchedule(
            allItems: [],
            weekNumber: 19,
            weekType: Constants.weekTypeOdd,
            mondayOfWeek: monOdd,
            customEvents: [recurringOdd, oneTime],
            targetName: "ИВБ-24",
            isGroup: true
        )
        XCTAssertTrue((outOfRangeWeek.days.first { $0.dayOfWeek == 1 }?.lessons ?? []).isEmpty)
        XCTAssertEqual(outOfRangeWeek.days.first { $0.dayOfWeek == 3 }?.lessons.count, 1)
    }

    func testRoomFormatterBuildingMeta() {
        let g = RoomFormatter.resolveBuildingMeta(from: "Г-417")
        XCTAssertEqual(g.title, "Главный корпус")
        XCTAssertEqual(g.buildingFilter, "Г")
        XCTAssertTrue(g.hasPhysicalRooms)
        XCTAssertTrue(g.address.contains("Пушкина"))

        let b1 = RoomFormatter.resolveBuildingMeta(from: "1-108")
        XCTAssertEqual(b1.title, "Первый корпус")
        XCTAssertEqual(b1.buildingFilter, "1")
        XCTAssertTrue(b1.hasPhysicalRooms)
        XCTAssertTrue(b1.address.contains("Плеханова, д. 2"))

        let b2 = RoomFormatter.resolveBuildingMeta(from: "2-214")
        XCTAssertEqual(b2.title, "Второй корпус")
        XCTAssertEqual(b2.buildingFilter, "2")
        XCTAssertTrue(b2.hasPhysicalRooms)
        XCTAssertTrue(b2.address.contains("Луначарского"))

        let b3 = RoomFormatter.resolveBuildingMeta(from: "3-105")
        XCTAssertEqual(b3.title, "Третий корпус")
        XCTAssertEqual(b3.buildingFilter, "3")
        XCTAssertTrue(b3.hasPhysicalRooms)
        XCTAssertTrue(b3.address.contains("Плеханова, д. 4"))

        let online = RoomFormatter.resolveBuildingMeta(from: "Онлайн")
        XCTAssertEqual(online.title, "Онлайн")
        XCTAssertNil(online.buildingFilter)
        XCTAssertFalse(online.hasPhysicalRooms)

        let gym = RoomFormatter.resolveBuildingMeta(from: "Большой спортзал")
        XCTAssertEqual(gym.title, "Большой спортзал")
        XCTAssertNil(gym.buildingFilter)
        XCTAssertFalse(gym.hasPhysicalRooms)

        let boiling = RoomFormatter.resolveBuildingMeta(from: "Точка кипения")
        XCTAssertEqual(boiling.title, "Точка кипения")
        XCTAssertNil(boiling.buildingFilter)
        XCTAssertFalse(boiling.hasPhysicalRooms)
    }

    func testScheduleFilterBuildDayComparison() {
        let mon = DateUtils.isoDateFormatter.date(from: "2026-08-31")!
        let g1L1 = ScheduleItem(weekType: "odd", dayOfWeek: 1, lessonNumber: 1, groupName: "ИВБ-24", teacherName: "А", subjectName: "Физика", lessonType: "Л", room: "Г-100")
        let g1L2 = ScheduleItem(weekType: "odd", dayOfWeek: 1, lessonNumber: 2, groupName: "ИВБ-24", teacherName: "Б", subjectName: "Математика", lessonType: "П", room: "1-201")
        let g2L2 = ScheduleItem(weekType: "odd", dayOfWeek: 1, lessonNumber: 2, groupName: "АВБ-24", teacherName: "В", subjectName: "Химия", lessonType: "ЛР", room: "2-104")
        let g2L3 = ScheduleItem(weekType: "odd", dayOfWeek: 1, lessonNumber: 3, groupName: "АВБ-24", teacherName: "Г", subjectName: "История", lessonType: "П", room: "3-105")
        let g2L4Cancelled = ScheduleItem(weekType: "odd", dayOfWeek: 1, lessonNumber: 4, groupName: "АВБ-24", teacherName: "Д", subjectName: "Отмена", lessonType: "Л", room: "Г-101", isCancelled: true)
        let g2L5Excluded = ScheduleItem(weekType: "odd", dayOfWeek: 1, lessonNumber: 5, groupName: "АВБ-24", teacherName: "Е", subjectName: "Перезачёт", lessonType: "П", room: "Г-102", isExcluded: true)

        let w1 = WeekSchedule(weekNumber: 1, isEven: false, days: [DaySchedule(dayOfWeek: 1, date: mon, lessons: [g1L1, g1L2])])
        let w2 = WeekSchedule(weekNumber: 1, isEven: false, days: [DaySchedule(dayOfWeek: 1, date: mon, lessons: [g2L2, g2L3, g2L4Cancelled, g2L5Excluded])])

        let result = ScheduleFilter.buildDayComparison(
            group1: "ИВБ-24",
            group2: "АВБ-24",
            week1: w1,
            week2: w2,
            semester: .fall,
            weekNumber: 1,
            dayOfWeek: 1
        )

        XCTAssertEqual(result.slots.count, 7)
        XCTAssertEqual(result.slots[0].kind, .oneBusy)
        XCTAssertEqual(result.slots[1].kind, .bothBusy)
        XCTAssertEqual(result.slots[2].kind, .oneBusy)
        XCTAssertEqual(result.slots[3].kind, .commonWindow)
        XCTAssertEqual(result.slots[4].kind, .commonWindow)
        XCTAssertEqual(result.slots[5].kind, .commonWindow)
        XCTAssertEqual(result.slots[6].kind, .commonWindow)
        XCTAssertEqual(result.commonWindowsCount, 4)
        XCTAssertEqual(result.bothBusyCount, 1)
        XCTAssertEqual(result.oneBusyCount, 2)
        XCTAssertEqual(result.summaryText, "ПН · общих окон: 4 · заняты оба: 1 · одна группа: 2")
    }

    func testLessonNoteAndWidgetPayloadCodableCompatibility() throws {
        let note = LessonNote(
            dateString: "2026-11-16",
            lessonNumber: 2,
            subjectName: "Базы данных",
            noteText: "Подготовить ER-диаграмму",
            imagePath: "note_photos/sample.jpg",
            isCompleted: true
        )
        let encodedNote = try JSONEncoder().encode(note)
        let decodedNote = try JSONDecoder().decode(LessonNote.self, from: encodedNote)
        XCTAssertEqual(decodedNote.imagePath, "note_photos/sample.jpg")
        XCTAssertEqual(decodedNote.isCompleted, true)
        XCTAssertEqual(decodedNote.subjectName, "Базы данных")

        // Backward compatibility when decoding legacy JSON without imagePath
        let legacyNoteJSON = """
        {"dateString":"2026-11-16","lessonNumber":1,"subjectName":"Физика","noteText":"ДЗ 1"}
        """.data(using: .utf8)!
        let decodedLegacyNote = try JSONDecoder().decode(LessonNote.self, from: legacyNoteJSON)
        XCTAssertNil(decodedLegacyNote.imagePath)
        XCTAssertFalse(decodedLegacyNote.isCompleted)
        XCTAssertEqual(decodedLegacyNote.lessonNumber, 1)

        // WidgetSchedulePayload preview Codable round-trip & legacy fallback
        let payload = WidgetSchedulePayload(
            targetName: "ИВБ-24",
            isGroup: true,
            dateString: "2026-11-17",
            isDayOff: false,
            holidayName: nil,
            lessons: [
                WidgetLessonData(
                    lessonNumber: 1,
                    timeLabel: "08:30–10:05",
                    subjectName: "Математика",
                    room: "Г-417",
                    lessonType: "Л",
                    teacherOrGroup: "Иванов И.И."
                )
            ],
            isPreview: true,
            previewLabel: "Завтра · ВТ",
            semesterId: "spring"
        )
        let encodedPayload = try JSONEncoder().encode(payload)
        let decodedPayload = try JSONDecoder().decode(WidgetSchedulePayload.self, from: encodedPayload)
        XCTAssertTrue(decodedPayload.isPreview)
        XCTAssertEqual(decodedPayload.previewLabel, "Завтра · ВТ")
        XCTAssertEqual(decodedPayload.semesterId, "spring")
        XCTAssertEqual(decodedPayload.lessons.count, 1)

        let legacyPayloadJSON = """
        {"targetName":"ИВБ-24","isGroup":true,"dateString":"2026-11-16","isDayOff":false,"lessons":[]}
        """.data(using: .utf8)!
        let decodedLegacyPayload = try JSONDecoder().decode(WidgetSchedulePayload.self, from: legacyPayloadJSON)
        XCTAssertFalse(decodedLegacyPayload.isPreview)
        XCTAssertNil(decodedLegacyPayload.previewLabel)
        XCTAssertEqual(decodedLegacyPayload.semesterId, "fall")
    }

    // MARK: - 3.5 – 3.6 Updates, Presets, Subject Hub, Backup & Session Tests

    func testVersionConstantIs36() {
        XCTAssertEqual(Constants.aboutVersion, "3.6")
    }

    func testRepositoryIndexedLookups() {
        let repo = ScheduleRepository.shared
        repo.loadFromCacheOrBundle()

        let allFall = repo.items(for: .fall)
        XCTAssertTrue(repo.isSemesterPublished(.fall))
        XCTAssertFalse(allFall.isEmpty)

        // 1. O(1) group schedule lookup (trimmed + case-insensitive)
        let targetGroup = "ИВБ-24"
        let expectedGroupItems = allFall.filter {
            $0.groupName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == targetGroup.lowercased()
        }
        let indexedSchedule = repo.getSchedule(for: "  ивб-24 ", isGroup: true, semester: .fall)
        XCTAssertFalse(indexedSchedule.isEmpty)
        XCTAssertEqual(indexedSchedule.count, expectedGroupItems.count)
        XCTAssertTrue(repo.getSchedule(for: "NONEXISTENT_GROUP_999", isGroup: true, semester: .fall).isEmpty)

        // 2. O(1) subjects lookup for group
        let subjects = repo.getAllSubjects(for: targetGroup)
        XCTAssertFalse(subjects.isEmpty)
        XCTAssertEqual(subjects, subjects.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
        let allSemGroupItems = SemesterType.allCases.flatMap { repo.items(for: $0) }.filter {
            $0.groupName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == targetGroup.lowercased()
        }
        let expectedSubjectsLower = Set(
            allSemGroupItems
                .map { $0.subjectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
        )
        XCTAssertEqual(Set(subjects.map { $0.lowercased() }), expectedSubjectsLower)
        XCTAssertTrue(repo.getAllSubjects(for: "").isEmpty)

        // 3. O(1) teacher lessons lookup
        let separators = CharacterSet(charactersIn: ",;/")
        if let sampleItem = allFall.first(where: {
            !$0.isCancelled &&
            !$0.teacherName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            $0.teacherName != "-" &&
            $0.teacherName != "—"
        }) {
            let teacherToken = sampleItem.teacherName
                .components(separatedBy: separators)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty && $0 != "-" && $0 != "—" } ?? sampleItem.teacherName
            let teacherLessons = repo.getLessonsForTeacher(
                teacherToken,
                weekType: sampleItem.weekType,
                dayOfWeek: sampleItem.dayOfWeek,
                semester: .fall
            )
            XCTAssertFalse(teacherLessons.isEmpty)
            XCTAssertTrue(teacherLessons.contains { $0.subjectName == sampleItem.subjectName })
            let lessonNums = teacherLessons.map(\.lessonNumber)
            XCTAssertEqual(lessonNums, lessonNums.sorted())
        } else {
            XCTFail("Expected at least one active teacher lesson in bundled sample schedule")
        }
        XCTAssertTrue(repo.getLessonsForTeacher("", weekType: "odd", dayOfWeek: 1, semester: .fall).isEmpty)

        // 4. O(1) distinct rooms & free rooms lookup
        let allRooms = repo.getAllDistinctRooms(buildingFilter: nil, semester: .fall)
        XCTAssertFalse(allRooms.isEmpty)

        let mainBuildingRooms = repo.getAllDistinctRooms(buildingFilter: "Г", semester: .fall)
        XCTAssertFalse(mainBuildingRooms.isEmpty)
        XCTAssertTrue(mainBuildingRooms.allSatisfy { $0.uppercased().hasPrefix("Г") })

        let freeRooms = repo.getFreeRooms(
            weekType: "odd",
            dayOfWeek: 1,
            lessonNumber: 1,
            buildingFilter: nil,
            semester: .fall
        )
        let occupiedLower = Set(
            allFall
                .filter { !$0.isCancelled && $0.weekType.lowercased() == "odd" && $0.dayOfWeek == 1 && $0.lessonNumber == 1 }
                .map { $0.room.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
        )
        let expectedFreeLower = Set(allRooms.map { $0.lowercased() }).subtracting(occupiedLower)
        XCTAssertEqual(Set(freeRooms.map { $0.lowercased() }), expectedFreeLower)
    }

    func testGlassPresetsAndPalettes() {
        XCTAssertEqual(GlassPreset.allCases.count, 5)
        XCTAssertEqual(GlassPreset.fromId(nil), .default)
        XCTAssertEqual(GlassPreset.fromId("unknown"), .default)
        XCTAssertEqual(GlassPreset.fromId("  EMERALD "), .emerald)
        XCTAssertEqual(GlassPreset.fromId("neon"), .neon)
        XCTAssertEqual(GlassPreset.fromId("sunset"), .sunset)
        XCTAssertEqual(GlassPreset.fromId("monochrome"), .monochrome)

        for preset in GlassPreset.allCases {
            XCTAssertFalse(preset.displayName.isEmpty)
            XCTAssertNotEqual(preset.lightPalette, preset.darkPalette)
        }
    }

    func testSubjectHubHelperCourseProgressTeachersAndUrls() {
        XCTAssertEqual(SubjectHubHelper.normalizeUrl("sdo.rsatu.ru/course/1"), "https://sdo.rsatu.ru/course/1")
        XCTAssertEqual(SubjectHubHelper.normalizeUrl("https://www.t.me/group_chat"), "https://www.t.me/group_chat")
        XCTAssertNil(SubjectHubHelper.normalizeUrl("javascript:alert(1)"))
        XCTAssertNil(SubjectHubHelper.normalizeUrl("   "))
        XCTAssertEqual(SubjectHubHelper.extractHostLabel("https://www.rsatu.ru/students"), "rsatu.ru")

        let semStart = DateUtils.isoDateFormatter.date(from: "2026-08-31")!
        let calc = WeekCalculator(semesterStartDate: semStart)
        let l1 = ScheduleItem(weekType: "odd", dayOfWeek: 1, lessonNumber: 1, groupName: "ИВБ-24", teacherName: "Иванов И.И.", subjectName: "Базы данных", lessonType: "Л", room: "Г-401")
        let l2 = ScheduleItem(weekType: "even", dayOfWeek: 2, lessonNumber: 2, groupName: "ИВБ-24", teacherName: "Петров П.П.", subjectName: "Базы данных", lessonType: "ЛР", room: "Г-417")
        let l3Cancelled = ScheduleItem(weekType: "odd", dayOfWeek: 3, lessonNumber: 3, groupName: "ИВБ-24", teacherName: "Сидоров С.С.", subjectName: "Базы данных", lessonType: "П", room: "Г-402", isCancelled: true)

        let refMid = DateUtils.isoDateFormatter.date(from: "2026-10-15")!
        let progress = SubjectHubHelper.buildCourseProgress(
            subjectName: "Базы данных",
            items: [l1, l2, l3Cancelled],
            weekCalculator: calc,
            today: refMid
        )
        XCTAssertGreaterThan(progress.totalLessons, 0)
        XCTAssertGreaterThan(progress.passedLessons, 0)
        XCTAssertLessThan(progress.passedLessons, progress.totalLessons)

        let teachers = SubjectHubHelper.groupTeachersByType(subjectName: "Базы данных", items: [l1, l2, l3Cancelled])
        XCTAssertEqual(teachers.count, 2)
        XCTAssertEqual(teachers[0].lessonTypeLabel, "Лекция")
        XCTAssertEqual(teachers[0].teachers, ["Иванов И.И."])
        XCTAssertEqual(teachers[1].lessonTypeLabel, "Лабораторная")
        XCTAssertEqual(teachers[1].teachers, ["Петров П.П."])
    }

    func testAppUpdateSemverComparisonAndBackupRoundTrip() throws {
        XCTAssertTrue(AppUpdateManager.isNewerVersion(remote: "v3.6", local: "3.5"))
        XCTAssertTrue(AppUpdateManager.isNewerVersion(remote: "v3.5.1", local: "3.5"))
        XCTAssertFalse(AppUpdateManager.isNewerVersion(remote: "v3.5", local: "3.5"))
        XCTAssertFalse(AppUpdateManager.isNewerVersion(remote: "v3.4.2", local: "3.5"))

        let backup = UniScheduleBackup(
            favorites: [GroupOrTeacher(name: "ИВБ-24", type: .group, isFavorite: true)],
            notes: [LessonNote(dateString: "2026-11-29", lessonNumber: 1, subjectName: "Физика", noteText: "Лаба 3")],
            subjectLinks: ["fall|ивб-24|физика": [SubjectLink(title: "СДО", url: "https://sdo.rsatu.ru")]],
            settings: BackupSettings(glassPreset: "neon", autoSyncEnabled: true, skipLimitPercent: 25)
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(backup)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(UniScheduleBackup.self, from: data)
        XCTAssertEqual(decoded.settings.glassPreset, "neon")
        XCTAssertEqual(decoded.settings.skipLimitPercent, 25)
        XCTAssertEqual(decoded.notes.first?.noteText, "Лаба 3")
        XCTAssertEqual(decoded.subjectLinks["fall|ивб-24|физика"]?.first?.title, "СДО")
    }

    // MARK: - 3.6 Session Exams & Parity Tests

    func testExamTimeRangeAndSlotLabels() {
        XCTAssertEqual(Constants.getExamTimeRange(lessonStart: 1, lessonEnd: 1), "09:00–10:05")
        XCTAssertEqual(Constants.getExamTimeRange(lessonStart: 1, lessonEnd: 3), "09:00–13:35")
        XCTAssertEqual(Constants.getExamTimeRange(lessonStart: 2, lessonEnd: 4), "10:15–15:20")
        XCTAssertEqual(Constants.getExamTimeRange(lessonStart: 0, lessonEnd: 0), "")

        let single = ExamItem(date: "2027-01-11", lessonStart: 1, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Физика", examType: ExamItem.typeExam)
        XCTAssertEqual(single.slotLabel, "1 пара")
        XCTAssertEqual(single.timeRange, "09:00–10:05")
        XCTAssertEqual(single.shortTypeBadge, "Экз")

        let merged = ExamItem(date: "2027-01-11", lessonStart: 1, lessonEnd: 3, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Физика", examType: ExamItem.typeCredit)
        XCTAssertEqual(merged.slotLabel, "1–3 пара")
        XCTAssertEqual(merged.timeRange, "09:00–13:35")
        XCTAssertEqual(merged.shortTypeBadge, "Зач")

        let defense = ExamItem(date: "2027-01-12", lessonStart: 2, groupName: "ИПБ-25", teacherName: "Петров П.П.", subjectName: "Курсовая", examType: ExamItem.typeDefense)
        XCTAssertEqual(defense.shortTypeBadge, "Защ")

        let consultation = ExamItem(date: "2027-01-10", lessonStart: 2, groupName: "ИПБ-25", teacherName: "Петров П.П.", subjectName: "Физика", examType: ExamItem.typeConsultation)
        XCTAssertEqual(consultation.shortTypeBadge, "Конс")
    }

    func testExamParentGroupExtraction() {
        XCTAssertEqual(ExamItem.extractParentGroup("ИПБ-25-1"), "ИПБ-25")
        XCTAssertEqual(ExamItem.extractParentGroup("ИВБ-24-2"), "ИВБ-24")
        XCTAssertNil(ExamItem.extractParentGroup("ИПБ-25"))
        XCTAssertNil(ExamItem.extractParentGroup("ИПБ-25-а"))
        XCTAssertNil(ExamItem.extractParentGroup(""))
    }

    func testExamParserRightToLeftAndEdgeCases() {
        let parser = ExamParser.shared

        // Standard group exam with multi-word subject + teacher + room
        let standard = parser.parseCell(
            raw: "Высшая математика и статистика Экзамен Петров П. П. 1-204",
            isoDate: "2027-01-15",
            lessonNumber: 2,
            colName: "ИВБ-24",
            source: ExamItem.sourceGroup,
            studyForm: ExamItem.studyFormFulltime
        )
        XCTAssertEqual(standard?.subjectName, "Высшая математика и статистика")
        XCTAssertEqual(standard?.examType, ExamItem.typeExam)
        XCTAssertEqual(standard?.teacherName, "Петров П.П.")
        XCTAssertEqual(standard?.room, "1-204")
        XCTAssertEqual(standard?.groupName, "ИВБ-24")

        // False-positive "защита" inside subject name
        let defenseInSubject = parser.parseCell(
            raw: "ИПБ-25 Тепловая защита и системы охлаждения ГТД Экзамен Иванов И. И. Г-516",
            isoDate: "2027-01-16",
            lessonNumber: 1,
            colName: "ИПБ-25",
            source: ExamItem.sourceGroup,
            studyForm: ExamItem.studyFormFulltime
        )
        XCTAssertEqual(defenseInSubject?.subjectName, "Тепловая защита и системы охлаждения ГТД")
        XCTAssertEqual(defenseInSubject?.examType, ExamItem.typeExam)
        XCTAssertEqual(defenseInSubject?.teacherName, "Иванов И.И.")
        XCTAssertEqual(defenseInSubject?.room, "Г-516")

        // Exam type normalization
        let diffCredit = parser.parseCell(
            raw: "Практика Диф. зачёт Сидоров С.С. Г-101",
            isoDate: "2027-01-17",
            lessonNumber: 1,
            colName: "ИПБ-25",
            source: ExamItem.sourceGroup,
            studyForm: ExamItem.studyFormFulltime
        )
        XCTAssertEqual(diffCredit?.examType, ExamItem.typeCredit)

        let credit = parser.parseCell(
            raw: "Философия Зачет Смирнов А.А. 2-105",
            isoDate: "2027-01-18",
            lessonNumber: 1,
            colName: "ИПБ-25",
            source: ExamItem.sourceGroup,
            studyForm: ExamItem.studyFormFulltime
        )
        XCTAssertEqual(credit?.examType, ExamItem.typeCredit)

        let defense = parser.parseCell(
            raw: "Курсовой проект Защита Орлов О.О. Г-301",
            isoDate: "2027-01-19",
            lessonNumber: 1,
            colName: "ИПБ-25",
            source: ExamItem.sourceGroup,
            studyForm: ExamItem.studyFormFulltime
        )
        XCTAssertEqual(defense?.examType, ExamItem.typeDefense)

        let consultation = parser.parseCell(
            raw: "Физика Консультация Иванов И.И. Г-202",
            isoDate: "2027-01-20",
            lessonNumber: 3,
            colName: "ИПБ-25",
            source: ExamItem.sourceGroup,
            studyForm: ExamItem.studyFormFulltime
        )
        XCTAssertEqual(consultation?.examType, ExamItem.typeConsultation)

        // Teacher sheet group extraction including trailing "К" token
        let teacherCell = parser.parseCell(
            raw: "ИПБ-25-1 ИПБ-25-2 К Физика Экзамен Иванов И.И. 1-204",
            isoDate: "2027-01-21",
            lessonNumber: 2,
            colName: "Иванов И.И.",
            source: ExamItem.sourceTeacher,
            studyForm: ExamItem.studyFormFulltime
        )
        XCTAssertEqual(teacherCell?.groupName, "ИПБ-25-1")
        XCTAssertEqual(teacherCell?.teacherName, "Иванов И.И.")
        XCTAssertEqual(teacherCell?.subjectName, "Физика")
        XCTAssertEqual(teacherCell?.examType, ExamItem.typeExam)
        XCTAssertEqual(teacherCell?.room, "1-204")

        // Consecutive slot merging & gap split
        let slot1 = ExamItem(date: "2027-01-22", lessonStart: 1, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Физика", examType: ExamItem.typeExam, room: "Г-100")
        let slot2 = ExamItem(date: "2027-01-22", lessonStart: 2, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Физика", examType: ExamItem.typeExam, room: "Г-100")
        let slot3 = ExamItem(date: "2027-01-22", lessonStart: 3, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Физика", examType: ExamItem.typeExam, room: "Г-100")
        let mergedConsecutive = parser.deduplicateAndMerge([slot3, slot1, slot2])
        XCTAssertEqual(mergedConsecutive.count, 1)
        XCTAssertEqual(mergedConsecutive[0].lessonStart, 1)
        XCTAssertEqual(mergedConsecutive[0].lessonEnd, 3)

        let slot4 = ExamItem(date: "2027-01-22", lessonStart: 4, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Физика", examType: ExamItem.typeExam, room: "Г-100")
        let splitGap = parser.deduplicateAndMerge([slot1, slot2, slot4])
        XCTAssertEqual(splitGap.count, 2)
        XCTAssertEqual(splitGap[0].lessonStart, 1)
        XCTAssertEqual(splitGap[0].lessonEnd, 2)
        XCTAssertEqual(splitGap[1].lessonStart, 4)
        XCTAssertEqual(splitGap[1].lessonEnd, 4)

        // Fulltime / parttime deduplication keeps fulltime regardless of input order
        let parttime = ExamItem(date: "2027-01-23", lessonStart: 1, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Математика", examType: ExamItem.typeExam, room: "Г-200", studyForm: ExamItem.studyFormParttime)
        let fulltime = ExamItem(date: "2027-01-23", lessonStart: 1, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Математика", examType: ExamItem.typeExam, room: "Г-200", studyForm: ExamItem.studyFormFulltime)
        let deduped = parser.deduplicateAndMerge([parttime, fulltime])
        XCTAssertEqual(deduped.count, 1)
        XCTAssertEqual(deduped[0].studyForm, ExamItem.studyFormFulltime)

        // Excel serial date conversion (1900 & 1904 systems)
        XCTAssertEqual(XLSXReader.excelSerialToISODate(46398, date1904: false), "2027-01-11")
        XCTAssertEqual(XLSXReader.excelSerialToISODate(44936, date1904: true), "2027-01-11")
    }

    func testExamURLDiscoveryFromHTML() {
        let html = """
        <html><body>
          <a href="/upload/iblock/fzo/Raspisanie-FZO-2026.xlsx">ФЗО</a>
          <a href="/upload/iblock/full/Raspisanie-osenney-sessii-2026.xlsx">Очная</a>
        </body></html>
        """
        let urls = NetworkService.shared.extractExamURLs(from: html)
        XCTAssertEqual(urls.fulltime?.absoluteString, "https://www.rsatu.ru/upload/iblock/full/Raspisanie-osenney-sessii-2026.xlsx")
        XCTAssertEqual(urls.parttime?.absoluteString, "https://www.rsatu.ru/upload/iblock/fzo/Raspisanie-FZO-2026.xlsx")

        let fallbackHtml = """
        <html><body>
          <a href="/upload/iblock/other/schedule_2026.xlsx">Другой файл</a>
          <a href="/upload/iblock/z/zaoch-2026.xlsx">Заочное</a>
        </body></html>
        """
        let fallbackURLs = NetworkService.shared.extractExamURLs(from: fallbackHtml)
        XCTAssertEqual(fallbackURLs.fulltime?.absoluteString, "https://www.rsatu.ru/upload/iblock/other/schedule_2026.xlsx")
        XCTAssertEqual(fallbackURLs.parttime?.absoluteString, "https://www.rsatu.ru/upload/iblock/z/zaoch-2026.xlsx")
    }

    func testExamDiffComputerAndNotificationFormatting() {
        let unchanged = ExamItem(date: "2027-01-11", lessonStart: 1, groupName: "ИПБ-25", teacherName: "Иванов И.И.", subjectName: "Матан", examType: ExamItem.typeExam, room: "Г-101")
        let oldModified = ExamItem(date: "2027-01-13", lessonStart: 2, groupName: "ИПБ-25", teacherName: "Петров П.П.", subjectName: "Физика", examType: ExamItem.typeExam, room: "1-201")
        let newModified = ExamItem(date: "2027-01-14", lessonStart: 3, groupName: "ИПБ-25", teacherName: "Петров П.П.", subjectName: "Физика", examType: ExamItem.typeExam, room: "1-305")
        let removed = ExamItem(date: "2027-01-15", lessonStart: 1, groupName: "ИПБ-25", teacherName: "Сидоров С.С.", subjectName: "История", examType: ExamItem.typeCredit, room: "2-102")
        let added = ExamItem(date: "2027-01-18", lessonStart: 2, groupName: "ИПБ-25", teacherName: "Кузнецов К.К.", subjectName: "Алгоритмы", examType: ExamItem.typeExam, room: "Г-404")

        let changes = ExamDiffComputer.findExamChanges(
            oldExams: [unchanged, oldModified, removed],
            newExams: [unchanged, newModified, added]
        )
        XCTAssertEqual(changes.count, 3)
        XCTAssertTrue(changes.contains { $0.type == .modified && $0.newExam?.subjectName == "Физика" })
        XCTAssertTrue(changes.contains { $0.type == .removed && $0.oldExam?.subjectName == "История" })
        XCTAssertTrue(changes.contains { $0.type == .added && $0.newExam?.subjectName == "Алгоритмы" })
        XCTAssertFalse(changes.contains { $0.oldExam?.subjectName == "Матан" || $0.newExam?.subjectName == "Матан" })

        let modLine = ExamDiffComputer.formatExamChangeEntry(ExamChange(type: .modified, oldExam: oldModified, newExam: newModified))
        XCTAssertEqual(modLine, "⇄ Сессия: Физика (Экзамен) — 13.01, 2 пара · ауд. 1-201 → 14.01, 3 пара · ауд. 1-305")

        let addLine = ExamDiffComputer.formatExamChangeEntry(ExamChange(type: .added, newExam: added))
        XCTAssertEqual(addLine, "+ Сессия: 18.01, 2 пара: Алгоритмы (Экзамен · ауд. Г-404)")

        let remLine = ExamDiffComputer.formatExamChangeEntry(ExamChange(type: .removed, oldExam: removed))
        XCTAssertEqual(remLine, "− Сессия: 15.01, 1 пара: История (Зачет · ауд. 2-102) (отменён)")

        let notif = ExamDiffComputer.formatNotificationBody(selectionName: "ИПБ-25", scheduleDiff: nil, examChanges: changes)
        XCTAssertEqual(notif?.title, "Изменения в сессии · ИПБ-25")
        XCTAssertTrue(notif?.body.contains("⇄ Сессия:") == true)
        XCTAssertTrue(notif?.body.contains("+ Сессия:") == true)
        XCTAssertTrue(notif?.body.contains("− Сессия:") == true)
    }

    func testExamUpcomingCountdownAndRepositorySubgroupFallback() {
        let today = DateUtils.isoDateFormatter.date(from: "2027-01-11")!
        let past = ExamItem(date: "2027-01-05", lessonStart: 1, groupName: "ИПБ-25", teacherName: "А", subjectName: "Прошлый")
        let examToday = ExamItem(date: "2027-01-11", lessonStart: 1, groupName: "ИПБ-25-1", teacherName: "Б", subjectName: "Сегодняшний")
        let examTomorrow = ExamItem(date: "2027-01-12", lessonStart: 2, groupName: "ИПБ-25", teacherName: "В", subjectName: "Завтрашний")
        let examInFour = ExamItem(date: "2027-01-15", lessonStart: 3, groupName: "ИПБ-25", teacherName: "Г", subjectName: "Через 4 дня")

        XCTAssertEqual(ExamItem.countUpcomingExams([past, examToday, examTomorrow], today: today), 2)
        XCTAssertEqual(ExamItem.formatUpcomingPillText([past, examToday, examTomorrow], today: today), "🎓 Сессия · сегодня")
        XCTAssertEqual(ExamItem.formatUpcomingPillText([past, examTomorrow, examInFour], today: today), "🎓 Сессия · завтра")
        XCTAssertEqual(ExamItem.formatUpcomingPillText([past, examInFour], today: today), "🎓 Сессия · через 4 дн.")
        XCTAssertNil(ExamItem.formatUpcomingPillText([past], today: today))

        // Repository subgroup -> parent group fallback + deduplication
        let repo = ScheduleRepository.shared
        let prevExams = repo.exams
        defer { repo.replaceExams(prevExams) }

        let duplicateParent = ExamItem(date: "2027-01-11", lessonStart: 1, groupName: "ИПБ-25", teacherName: "Б", subjectName: "Сегодняшний")
        let otherGroup = ExamItem(date: "2027-01-11", lessonStart: 1, groupName: "АВБ-24", teacherName: "Д", subjectName: "Чужой")
        repo.replaceExams([examToday, duplicateParent, examTomorrow, otherGroup])

        let fetched = repo.getExams(forGroup: "ИПБ-25-1")
        XCTAssertEqual(fetched.count, 2)
        XCTAssertEqual(fetched.map(\.subjectName), ["Сегодняшний", "Завтрашний"])
    }
}
