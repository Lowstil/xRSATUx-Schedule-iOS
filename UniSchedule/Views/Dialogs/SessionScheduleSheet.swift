import SwiftUI

private struct ExamRoomTarget: Identifiable {
    let id = UUID()
    let rawRoom: String
}

private enum SessionFilter: String, CaseIterable, Identifiable {
    case upcoming = "Предстоящие"
    case all = "Все"

    var id: String { rawValue }
}

private enum SessionBannerState: Equatable {
    case success(String)
    case error(String)

    var message: String {
        switch self {
        case .success(let text), .error(let text):
            return text
        }
    }

    var tint: Color {
        switch self {
        case .success: return .uniLiveEmerald
        case .error: return .uniRose
        }
    }

    var icon: String {
        switch self {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }
}

public struct SessionScheduleSheet: View {
    public let targetName: String
    public let isGroup: Bool
    public let onOpenFreeRooms: ((String?) -> Void)?
    public let onDataRefreshed: (() -> Void)?

    @ObservedObject private var repository = ScheduleRepository.shared
    @AppStorage(Constants.prefReducedTransparency) private var reducedTransparency = false
    @AppStorage(Constants.prefGlassPreset) private var savedPresetId = GlassPreset.default.rawValue
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @State private var filter: SessionFilter = .upcoming
    @State private var isRefreshing = false
    @State private var banner: SessionBannerState? = nil
    @State private var selectedRoom: ExamRoomTarget? = nil

    private static let updatedFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "dd.MM.yyyy HH:mm"
        return f
    }()

    public init(
        targetName: String,
        isGroup: Bool,
        onOpenFreeRooms: ((String?) -> Void)? = nil,
        onDataRefreshed: (() -> Void)? = nil
    ) {
        self.targetName = targetName
        self.isGroup = isGroup
        self.onOpenFreeRooms = onOpenFreeRooms
        self.onDataRefreshed = onDataRefreshed
    }

    private var activePreset: GlassPreset {
        GlassPreset.fromId(savedPresetId)
    }

    private var activeAccent: Color {
        activePreset.accentColor(for: colorScheme)
    }

    private var updatedText: String {
        guard let date = repository.examsLastUpdated else {
            return "ещё не обновлялось"
        }
        return "обновлено \(Self.updatedFormatter.string(from: date))"
    }

    private var subtitleText: String {
        let name = targetName.isEmpty ? "Не выбрано" : targetName
        return "\(isGroup ? "Группа " : "")\(name) · \(updatedText)"
    }

    private var allExams: [ExamItem] {
        repository.getExams(for: targetName, isGroup: isGroup)
    }

    private func dayDiff(for exam: ExamItem, today: Date) -> Int? {
        guard let examDate = DateUtils.parseISODate(exam.date) else { return nil }
        return DateUtils.daysBetween(today, examDate)
    }

    private func summaryText(allCount: Int, nearestDays: Int?) -> String {
        if let d = nearestDays {
            if d == 0 { return "Ближайший экзамен: сегодня!" }
            if d == 1 { return "Ближайший экзамен: завтра" }
            return "Ближайший экзамен: через \(d) дн."
        }
        return allCount > 0 ? "Все экзамены сессии уже прошли" : "Экзамены пока не найдены"
    }

    public var body: some View {
        let today = DateUtils.today
        let exams = allExams
        let upcomingCount = ExamItem.countUpcomingExams(exams, today: today)
        let nearestDays = ExamItem.nearestUpcomingDays(exams, today: today)
        let displayedExams = filter == .all
            ? exams
            : exams.filter { exam in
                guard let diff = dayDiff(for: exam, today: today) else { return true }
                return diff >= 0
            }

        return NavigationStack {
            ZStack {
                AmbientBackdropView(reducedTransparency: reducedTransparency)
                    .ignoresSafeArea()

                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(subtitleText)
                            .font(.caption.weight(.medium))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .padding(.horizontal, 2)

                        summaryCard(
                            text: summaryText(allCount: exams.count, nearestDays: nearestDays),
                            upcomingCount: upcomingCount,
                            totalCount: exams.count,
                            isImminent: nearestDays == 0 || nearestDays == 1
                        )

                        GlassSegmentedControl(
                            options: SessionFilter.allCases,
                            selection: $filter,
                            reducedTransparency: reducedTransparency
                        ) { $0.rawValue }

                        if let banner {
                            HStack(spacing: 8) {
                                Image(systemName: banner.icon)
                                    .font(.caption.bold())
                                Text(banner.message)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(2)
                                Spacer(minLength: 4)
                            }
                            .foregroundColor(banner.tint)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .liquidGlassCapsule(tint: banner.tint, reducedTransparency: reducedTransparency)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)

                    ScrollView {
                        LazyVStack(spacing: 10) {
                            if displayedExams.isEmpty {
                                emptyStateCard(totalCount: exams.count)
                            } else {
                                ForEach(displayedExams) { exam in
                                    ExamCardView(
                                        exam: exam,
                                        dayDiff: dayDiff(for: exam, today: today),
                                        isGroupView: isGroup,
                                        accentColor: activeAccent,
                                        reducedTransparency: reducedTransparency,
                                        onTapRoom: { rawRoom in
                                            selectedRoom = ExamRoomTarget(rawRoom: rawRoom)
                                        }
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 2)
                        .padding(.bottom, 16)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomRefreshBar
            }
            .navigationTitle("Сессия и экзамены")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .sheet(item: $selectedRoom) { target in
                BuildingInfoSheet(
                    rawRoom: target.rawRoom,
                    onOpenFreeRooms: { buildingFilter in
                        dismiss()
                        onOpenFreeRooms?(buildingFilter)
                    }
                )
            }
        }
    }

    private func summaryCard(
        text: String,
        upcomingCount: Int,
        totalCount: Int,
        isImminent: Bool
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isImminent ? "calendar.badge.exclamationmark" : "graduationcap.fill")
                .font(.title3)
                .foregroundColor(isImminent ? .uniWindowAmber : activeAccent)

            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 6)

            if totalCount > 0 {
                Text("\(upcomingCount) / \(totalCount)")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundColor(activeAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .liquidGlassCapsule(tint: activeAccent, reducedTransparency: reducedTransparency)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(
            cornerRadius: 18,
            state: isImminent ? .next : .normal,
            reducedTransparency: reducedTransparency
        )
    }

    private func emptyStateCard(totalCount: Int) -> some View {
        let hasPastOnly = totalCount > 0 && filter == .upcoming
        let title = hasPastOnly
            ? "Предстоящих экзаменов нет"
            : "Расписание сессии не найдено для выбранной группы/преподавателя или ещё не опубликовано"
        let subtitle = hasPastOnly
            ? "Переключите фильтр на «Все», чтобы посмотреть прошедшие экзамены (\(totalCount))"
            : "Нажмите «Обновить с сайта», чтобы загрузить актуальные файлы сессии с rsatu.ru"

        return VStack(spacing: 10) {
            Image(systemName: hasPastOnly ? "checkmark.seal" : "doc.text.magnifyingglass")
                .font(.system(size: 36))
                .foregroundColor(hasPastOnly ? .uniLiveEmerald : .secondary)

            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 18)
        .liquidGlassCard(cornerRadius: 18, state: .normal, reducedTransparency: reducedTransparency)
    }

    private var bottomRefreshBar: some View {
        VStack(spacing: 0) {
            Button(action: {
                Task { await refreshExams() }
            }) {
                HStack(spacing: 8) {
                    if isRefreshing {
                        ProgressView()
                            .tint(activePreset.primaryInkColor(for: colorScheme))
                        Text("Обновление...")
                            .font(.subheadline.bold())
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.subheadline.bold())
                        Text("Обновить с сайта")
                            .font(.subheadline.bold())
                    }
                }
            }
            .buttonStyle(
                GlassButtonStyle(
                    variant: .primary,
                    fullWidth: true,
                    reducedTransparency: reducedTransparency
                )
            )
            .disabled(isRefreshing)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
    }

    @MainActor
    private func refreshExams() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        withAnimation(.easeOut(duration: 0.2)) {
            banner = nil
        }

        do {
            try await repository.refreshExams()
            HapticsService.shared.notification(.success)
            onDataRefreshed?()
            withAnimation(.easeOut(duration: 0.2)) {
                banner = .success("Расписание сессии обновлено")
            }
        } catch {
            HapticsService.shared.notification(.error)
            withAnimation(.easeOut(duration: 0.2)) {
                banner = .error(error.localizedDescription)
            }
        }
        isRefreshing = false
    }
}

private struct ExamCardView: View {
    let exam: ExamItem
    let dayDiff: Int?
    let isGroupView: Bool
    let accentColor: Color
    let reducedTransparency: Bool
    let onTapRoom: (String) -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var isPast: Bool {
        guard let dayDiff else { return false }
        return dayDiff < 0
    }

    private var isImminent: Bool {
        dayDiff == 0 || dayDiff == 1
    }

    private var statusBadge: (text: String, color: Color)? {
        guard let dayDiff else { return nil }
        if dayDiff < 0 { return ("Прошёл", .secondary) }
        if dayDiff == 0 { return ("Сегодня", .uniLiveEmerald) }
        if dayDiff == 1 { return ("Завтра", .uniWindowAmber) }
        return ("Через \(dayDiff) дн.", .uniNextSky)
    }

    private var typeColor: Color {
        let normalized = exam.examType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalized == ExamItem.typeExam.lowercased() || normalized.contains("экзамен") {
            return .uniRose
        }
        if normalized == ExamItem.typeCredit.lowercased() || normalized.contains("зач") {
            return .uniLiveEmerald
        }
        if normalized == ExamItem.typeDefense.lowercased() || normalized.contains("защит") {
            return .uniWindowAmber
        }
        if normalized == ExamItem.typeConsultation.lowercased() || normalized.contains("консульт") {
            return .uniNextSky
        }
        return .secondary
    }

    private var timeLine: String {
        [exam.timeRange, exam.slotLabel]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private var personText: String {
        (isGroupView ? exam.teacherName : exam.groupName)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func roomTint(for meta: BuildingMeta) -> Color {
        switch meta.buildingFilter {
        case "Г": return .uniNextSky
        case "1": return .uniLiveEmerald
        case "2": return .uniWindowAmber
        case "3": return .uniPurple
        default:
            return meta.title == "Онлайн" ? .uniNextSky : .secondary
        }
    }

    var body: some View {
        let dateHeader = ExamItem.formatDateHeader(isoDate: exam.date)
        let badgeLabel = exam.shortTypeBadge.isEmpty ? exam.examType : exam.shortTypeBadge
        let room = exam.room.trimmingCharacters(in: .whitespacesAndNewlines)
        let roomMeta = room.isEmpty ? nil : RoomFormatter.resolveBuildingMeta(from: room)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(dateHeader.isEmpty ? exam.date : dateHeader)
                    .font(.caption.bold().monospacedDigit())
                    .foregroundColor(.primary)
                    .lineLimit(1)

                if let statusBadge {
                    Text(statusBadge.text)
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundColor(statusBadge.color)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .liquidGlassCapsule(tint: statusBadge.color, reducedTransparency: reducedTransparency)
                        .fixedSize()
                }

                Spacer(minLength: 4)

                if !badgeLabel.isEmpty {
                    Text(badgeLabel)
                        .font(.caption2.bold())
                        .foregroundColor(typeColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .liquidGlassCapsule(tint: typeColor, reducedTransparency: reducedTransparency)
                        .fixedSize()
                }
            }

            Text(exam.subjectName)
                .font(.headline.bold())
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if !timeLine.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.caption.weight(.semibold))
                    Text(timeLine)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                }
                .foregroundColor(accentColor)
            }

            HStack(spacing: 8) {
                if !personText.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: isGroupView ? "person.fill" : "person.2.fill")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(personText)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }

                Spacer(minLength: 6)

                if let roomMeta {
                    let isDark = colorScheme == .dark
                    let tint = roomTint(for: roomMeta)
                    Button(action: {
                        HapticsService.shared.selection()
                        onTapRoom(room)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: roomMeta.title == "Онлайн" ? "video.fill" : "door.left.hand.open")
                                .font(.caption2.weight(.semibold))
                            Text(room)
                                .font(.caption.bold())
                                .lineLimit(1)
                        }
                        .foregroundColor(tint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(tint.opacity(isDark ? 0.16 : 0.12))
                        )
                        .overlay(
                            Capsule().strokeBorder(tint.opacity(isDark ? 0.42 : 0.32), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(
            cornerRadius: 18,
            state: isImminent ? .next : .normal,
            reducedTransparency: reducedTransparency
        )
        .opacity(isPast ? 0.65 : 1.0)
    }
}
