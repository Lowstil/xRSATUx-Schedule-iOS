import Foundation

public final class ExamParser {
    public static let shared = ExamParser()

    private let teacherRegex = try! NSRegularExpression(
        pattern: "([А-ЯЁA-Z][а-яёa-z]+(?:-[А-ЯЁA-Z][а-яёa-z]+)?\\s+[А-ЯЁA-Z]\\.(?:\\s*[А-ЯЁA-Z]\\.)?)",
        options: []
    )
    private let initialsSpaceRegex = try! NSRegularExpression(
        pattern: "([А-ЯЁA-Z]\\.)\\s+([А-ЯЁA-Z]\\.)",
        options: []
    )
    private let examTypeRegex = try! NSRegularExpression(
        pattern: "(?:^|\\s)(Диф\\.\\s*зач[её]т|Экзамен|Зач[её]т|Защита|Консультация)$",
        options: [.caseInsensitive]
    )
    private let groupTokenRegex = try! NSRegularExpression(
        pattern: "^[A-Za-zА-Яа-яЁё][A-Za-zА-Яа-яЁё0-9()]*-\\d+[A-Za-zА-Яа-яЁё0-9().-]*$",
        options: []
    )
    private let whitespaceRegex = try! NSRegularExpression(pattern: "\\s+", options: [])
    private let firstIntRegex = try! NSRegularExpression(pattern: "\\d+", options: [])
    private let isoDateRegex = try! NSRegularExpression(pattern: "^(\\d{4})-(\\d{2})-(\\d{2})$", options: [])
    private let ruDateRegex = try! NSRegularExpression(pattern: "(\\d{1,2})\\.(\\d{1,2})\\.(\\d{4})", options: [])

    private init() {}

    public func parse(xlsxURL: URL, studyForm: String = ExamItem.studyFormFulltime) throws -> [ExamItem] {
        let rawItems = try parseRaw(xlsxURL: xlsxURL, studyForm: studyForm)
        return deduplicateAndMerge(rawItems)
    }

    public func parseAndMerge(fulltimeURL: URL?, parttimeURL: URL?) throws -> [ExamItem] {
        var combined: [ExamItem] = []
        if let fulltimeURL {
            combined.append(contentsOf: try parseRaw(xlsxURL: fulltimeURL, studyForm: ExamItem.studyFormFulltime))
        }
        if let parttimeURL {
            combined.append(contentsOf: try parseRaw(xlsxURL: parttimeURL, studyForm: ExamItem.studyFormParttime))
        }
        return deduplicateAndMerge(combined)
    }

    public func parseCell(
        raw: String,
        isoDate: String,
        lessonNumber: Int,
        colName: String,
        source: String,
        studyForm: String
    ) -> ExamItem? {
        let collapsed = collapseWhitespace(raw)
        guard !collapsed.isEmpty else { return nil }

        let nsCollapsed = collapsed as NSString
        let teacherMatches = teacherRegex.matches(
            in: collapsed,
            range: NSRange(location: 0, length: nsCollapsed.length)
        )

        let normalizedTeacher: String
        let head: String
        let room: String
        if let lastMatch = teacherMatches.last {
            let matchedTeacher = nsCollapsed.substring(with: lastMatch.range(at: 1))
            normalizedTeacher = normalizeTeacherInitials(matchedTeacher)
            head = nsCollapsed.substring(to: lastMatch.range.location)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            room = nsCollapsed.substring(from: lastMatch.range.location + lastMatch.range.length)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            normalizedTeacher = ""
            head = collapsed
            room = ""
        }

        var examType = ExamItem.typeExam
        var beforeType = head
        let nsHead = head as NSString
        if let typeMatch = examTypeRegex.firstMatch(
            in: head,
            range: NSRange(location: 0, length: nsHead.length)
        ) {
            let matchedType = nsHead.substring(with: typeMatch.range(at: 1))
            examType = normalizeExamType(matchedType)
            beforeType = nsHead.substring(to: typeMatch.range.location)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let tokens = beforeType.split(separator: " ").map(String.init)
        var idx = 0
        var extractedGroup = ""
        while idx < tokens.count && matchesGroupToken(tokens[idx]) {
            if extractedGroup.isEmpty {
                extractedGroup = tokens[idx]
            }
            idx += 1
            if idx < tokens.count && tokens[idx] == "К" {
                idx += 1
            }
        }

        var subject = tokens[idx...].joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if subject.isEmpty {
            subject = beforeType
        }
        guard !subject.isEmpty else { return nil }

        let trimmedCol = colName.trimmingCharacters(in: .whitespacesAndNewlines)
        let groupName = (source == ExamItem.sourceGroup) ? trimmedCol : extractedGroup
        let teacherName = (source == ExamItem.sourceGroup) ? normalizedTeacher : trimmedCol

        return ExamItem(
            date: isoDate,
            lessonStart: lessonNumber,
            lessonEnd: lessonNumber,
            groupName: groupName,
            teacherName: teacherName,
            subjectName: subject,
            examType: examType,
            room: room,
            source: source,
            studyForm: studyForm
        )
    }

    public func deduplicateAndMerge(_ rawItems: [ExamItem]) -> [ExamItem] {
        var buckets: [String: [Int: ExamItem]] = [:]
        var bucketOrder: [String] = []

        for item in rawItems {
            let key = "\(item.source)|\(item.groupName)|\(item.teacherName)|\(item.date)|\(item.subjectName.lowercased())|\(item.examType.lowercased())|\(item.room.lowercased())"
            if buckets[key] == nil {
                buckets[key] = [:]
                bucketOrder.append(key)
            }
            let endSlot = max(item.lessonStart, item.lessonEnd)
            for slot in item.lessonStart...endSlot {
                let existing = buckets[key]?[slot]
                if existing == nil || (existing?.studyForm != ExamItem.studyFormFulltime && item.studyForm == ExamItem.studyFormFulltime) {
                    buckets[key]?[slot] = ExamItem(
                        date: item.date,
                        lessonStart: slot,
                        lessonEnd: slot,
                        groupName: item.groupName,
                        teacherName: item.teacherName,
                        subjectName: item.subjectName,
                        examType: item.examType,
                        room: item.room,
                        source: item.source,
                        studyForm: item.studyForm
                    )
                }
            }
        }

        var merged: [ExamItem] = []
        for key in bucketOrder {
            guard let slotMap = buckets[key] else { continue }
            let sortedSlots = slotMap.keys.sorted()
            var current: ExamItem? = nil

            for slot in sortedSlots {
                guard let slotItem = slotMap[slot] else { continue }
                if var active = current, slot == active.lessonEnd + 1 {
                    active.lessonEnd = slot
                    active.id = ExamItem.makeId(
                        source: active.source,
                        groupName: active.groupName,
                        teacherName: active.teacherName,
                        date: active.date,
                        lessonStart: active.lessonStart,
                        lessonEnd: active.lessonEnd,
                        subjectName: active.subjectName,
                        examType: active.examType,
                        room: active.room
                    )
                    current = active
                } else {
                    if let active = current {
                        merged.append(active)
                    }
                    current = slotItem
                }
            }
            if let active = current {
                merged.append(active)
            }
        }

        return merged.sorted { a, b in
            if a.date != b.date { return a.date < b.date }
            if a.lessonStart != b.lessonStart { return a.lessonStart < b.lessonStart }
            if a.lessonEnd != b.lessonEnd { return a.lessonEnd < b.lessonEnd }
            if a.source != b.source { return a.source < b.source }
            if a.groupName != b.groupName { return a.groupName < b.groupName }
            if a.teacherName != b.teacherName { return a.teacherName < b.teacherName }
            return a.subjectName < b.subjectName
        }
    }

    private func parseRaw(xlsxURL: URL, studyForm: String) throws -> [ExamItem] {
        guard let archive = ZIPArchive(url: xlsxURL) else {
            throw NSError(
                domain: "ExamParser",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Не удалось открыть XLSX файл сессии"]
            )
        }

        let reader = XLSXReader.shared
        let sharedStrings = reader.parseSharedStrings(archive: archive)
        let date1904 = reader.isDate1904(archive: archive)
        let sheets = reader.resolveOrderedSheets(archive: archive)

        let groupSheet = sheets.first { sheet in
            let lower = sheet.name.lowercased()
            return lower.contains("групп") && !lower.contains("преподават") && !lower.contains("помещен")
        } ?? (sheets.indices.contains(0) ? sheets[0] : nil)

        let teacherSheet = sheets.first { sheet in
            sheet.name.lowercased().contains("преподават")
        } ?? (sheets.indices.contains(1) ? sheets[1] : nil)

        var items: [ExamItem] = []

        if let gSheet = groupSheet,
           let gData = archive.extract(filename: gSheet.path),
           let gXml = String(data: gData, encoding: .utf8) {
            items.append(contentsOf: parseSheet(
                xml: gXml,
                sharedStrings: sharedStrings,
                date1904: date1904,
                source: ExamItem.sourceGroup,
                studyForm: studyForm
            ))
        }

        if let tSheet = teacherSheet,
           tSheet.path != groupSheet?.path,
           let tData = archive.extract(filename: tSheet.path),
           let tXml = String(data: tData, encoding: .utf8) {
            items.append(contentsOf: parseSheet(
                xml: tXml,
                sharedStrings: sharedStrings,
                date1904: date1904,
                source: ExamItem.sourceTeacher,
                studyForm: studyForm
            ))
        }

        return items
    }

    private func parseSheet(
        xml: String,
        sharedStrings: [String],
        date1904: Bool,
        source: String,
        studyForm: String
    ) -> [ExamItem] {
        let rows = XLSXReader.shared.parseRawWorksheetRows(xml: xml, sharedStrings: sharedStrings)
        guard !rows.isEmpty else { return [] }

        let searchLimit = min(rows.count, 6)
        var headerIndex: Int? = nil
        for i in 0..<searchLimit {
            let c0 = rows[i].cells[0]?.displayString.lowercased() ?? ""
            let c1 = rows[i].cells[1]?.displayString.lowercased() ?? ""
            if c0.contains("дат") || c1.contains("групп") || c1.contains("преподават") {
                headerIndex = i
                break
            }
        }
        guard let hIdx = headerIndex else { return [] }

        var entityCols: [(col: Int, name: String)] = []
        for (colIdx, value) in rows[hIdx].cells where colIdx >= 2 {
            let name = value.displayString.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                entityCols.append((colIdx, name))
            }
        }
        entityCols.sort { $0.col < $1.col }

        var items: [ExamItem] = []
        var currentISODate: String? = nil

        for i in (hIdx + 1)..<rows.count {
            let row = rows[i]

            if let dateCell = row.cells[0], let parsedDate = parseDateCell(dateCell, date1904: date1904) {
                currentISODate = parsedDate
            }

            guard let isoDate = currentISODate,
                  let slotCell = row.cells[1],
                  let lessonNum = parseLessonSlot(slotCell.displayString) else {
                continue
            }

            for (colIdx, colName) in entityCols {
                guard let cellText = row.cells[colIdx]?.displayString else { continue }
                for line in cellText.components(separatedBy: .newlines) {
                    if let exam = parseCell(
                        raw: line,
                        isoDate: isoDate,
                        lessonNumber: lessonNum,
                        colName: colName,
                        source: source,
                        studyForm: studyForm
                    ) {
                        items.append(exam)
                    }
                }
            }
        }

        return items
    }

    private func parseDateCell(_ cell: XLSXCellValue, date1904: Bool) -> String? {
        switch cell {
        case .number(let value):
            guard value >= 20000 && value <= 100000 else { return nil }
            return XLSXReader.excelSerialToISODate(value, date1904: date1904)
        case .string(let raw):
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if let numeric = Double(trimmed), numeric >= 20000 && numeric <= 100000 {
                return XLSXReader.excelSerialToISODate(numeric, date1904: date1904)
            }
            let ns = trimmed as NSString
            let fullRange = NSRange(location: 0, length: ns.length)
            if let isoMatch = isoDateRegex.firstMatch(in: trimmed, range: fullRange) {
                guard let year = Int(ns.substring(with: isoMatch.range(at: 1))),
                      let month = Int(ns.substring(with: isoMatch.range(at: 2))),
                      let day = Int(ns.substring(with: isoMatch.range(at: 3))),
                      (1...12).contains(month), (1...31).contains(day) else {
                    return nil
                }
                return String(format: "%04d-%02d-%02d", year, month, day)
            }
            if let ruMatch = ruDateRegex.firstMatch(in: trimmed, range: fullRange) {
                guard let day = Int(ns.substring(with: ruMatch.range(at: 1))),
                      let month = Int(ns.substring(with: ruMatch.range(at: 2))),
                      let year = Int(ns.substring(with: ruMatch.range(at: 3))),
                      (1...12).contains(month), (1...31).contains(day) else {
                    return nil
                }
                return String(format: "%04d-%02d-%02d", year, month, day)
            }
            return nil
        }
    }

    private func parseLessonSlot(_ raw: String) -> Int? {
        let ns = raw as NSString
        guard let match = firstIntRegex.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)),
              let number = Int(ns.substring(with: match.range)),
              (1...7).contains(number) else {
            return nil
        }
        return number
    }

    private func collapseWhitespace(_ text: String) -> String {
        let ns = text as NSString
        let replaced = whitespaceRegex.stringByReplacingMatches(
            in: text,
            range: NSRange(location: 0, length: ns.length),
            withTemplate: " "
        )
        return replaced.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func normalizeTeacherInitials(_ raw: String) -> String {
        let ns = raw as NSString
        return initialsSpaceRegex.stringByReplacingMatches(
            in: raw,
            range: NSRange(location: 0, length: ns.length),
            withTemplate: "$1$2"
        )
    }

    private func normalizeExamType(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("диф") || (lower.contains("зач") && !lower.contains("защит")) {
            return ExamItem.typeCredit
        }
        if lower.contains("защит") {
            return ExamItem.typeDefense
        }
        if lower.contains("консультац") {
            return ExamItem.typeConsultation
        }
        return ExamItem.typeExam
    }

    private func matchesGroupToken(_ token: String) -> Bool {
        let ns = token as NSString
        return groupTokenRegex.firstMatch(in: token, range: NSRange(location: 0, length: ns.length)) != nil
    }
}
