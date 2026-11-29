import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Single-subject dossier ("Досье предмета") matching Android v3.5 SubjectHubDialog:
/// semester course progress, attendance ring & budget, teachers by type, board photos, notes & useful links.
public struct SubjectHubSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage(Constants.prefReducedTransparency) private var reducedTransparency = false

    @ObservedObject private var repository = ScheduleRepository.shared

    public let subjectName: String
    public let targetName: String
    public let isGroup: Bool
    public let semester: SemesterType
    public let weekCalculator: WeekCalculator
    public let onSelectTeacher: (String) -> Void
    public let onNavigateToDate: (Date) -> Void

    @State private var links: [SubjectLink] = []
    @State private var showAddLinkForm = false
    @State private var newLinkTitle = ""
    @State private var newLinkUrl = ""
    @State private var linkError: String? = nil
    @State private var fullscreenPhotoURL: URL? = nil

    public init(
        subjectName: String,
        targetName: String,
        isGroup: Bool,
        semester: SemesterType,
        weekCalculator: WeekCalculator,
        onSelectTeacher: @escaping (String) -> Void = { _ in },
        onNavigateToDate: @escaping (Date) -> Void = { _ in }
    ) {
        self.subjectName = subjectName
        self.targetName = targetName
        self.isGroup = isGroup
        self.semester = semester
        self.weekCalculator = weekCalculator
        self.onSelectTeacher = onSelectTeacher
        self.onNavigateToDate = onNavigateToDate
    }

    private var targetItems: [ScheduleItem] {
        repository.getSchedule(for: targetName, isGroup: isGroup, semester: semester)
    }

    private var progress: CourseProgress {
        SubjectHubHelper.buildCourseProgress(
            subjectName: subjectName,
            items: targetItems,
            weekCalculator: weekCalculator
        )
    }

    private var teacherGroups: [TeacherTypeGroup] {
        SubjectHubHelper.groupTeachersByType(subjectName: subjectName, items: targetItems)
    }

    private var subjectAttendance: AttendanceManager.SubjectAttendance? {
        guard isGroup else { return nil }
        let report = AttendanceManager.shared.calculateReport(
            groupName: targetName,
            semester: semester,
            repository: repository,
            weekCalculator: weekCalculator
        )
        return report.subjects.first {
            $0.subjectName.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(subjectName.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
        }
    }

    private var subjectNotes: [LessonNote] {
        SubjectHubHelper.filterNotesForSubject(subjectName, notes: repository.notes)
    }

    private var photoURLs: [URL] {
        subjectNotes.compactMap { repository.loadNotePhotoURL(path: $0.imagePath) }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdropView(reducedTransparency: reducedTransparency)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        heroCard
                        if let sa = subjectAttendance {
                            attendanceCard(sa)
                        }
                        if !teacherGroups.isEmpty {
                            teachersCard
                        }
                        if !photoURLs.isEmpty {
                            photosCard
                        }
                        notesCard
                        linksCard
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Досье предмета")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
            .onAppear {
                reloadLinks()
            }
            .sheet(isPresented: Binding(
                get: { fullscreenPhotoURL != nil },
                set: { if !$0 { fullscreenPhotoURL = nil } }
            )) {
                if let photoURL = fullscreenPhotoURL {
                    FullscreenSubjectPhotoSheet(photoURL: photoURL)
                }
            }
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(subjectName)
                        .font(.title3.bold())
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("\(targetName) · \(semester.displayName)")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.secondary)
                }

                Spacer()

                if progress.totalLessons > 0 {
                    Text("\(progress.progressPercent)%")
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundColor(.uniNextSky)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .liquidGlassCapsule(tint: .uniNextSky, reducedTransparency: reducedTransparency)
                }
            }

            if progress.totalLessons > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.secondary.opacity(0.18))
                        Capsule()
                            .fill(Color.uniNextSky)
                            .frame(width: max(6, geo.size.width * CGFloat(progress.progressPercent) / 100.0))
                    }
                }
                .frame(height: 7)
            }

            Text(progress.formatSummary())
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, state: .normal, reducedTransparency: reducedTransparency)
    }

    private func attendanceCard(_ sa: AttendanceManager.SubjectAttendance) -> some View {
        let color = budgetColor(sa.budgetHealth)
        let limitPct = AttendanceManager.shared.skipLimitPercent

        return HStack(spacing: 14) {
            CircularProgressRingView(
                progress: Double(sa.attendancePercent) / 100.0,
                color: color,
                lineWidth: 6,
                size: 58,
                centerText: "\(sa.attendancePercent)%",
                font: .system(size: 13, weight: .bold)
            )

            VStack(alignment: .leading, spacing: 4) {
                Text("Посещаемость")
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)

                Text("Посещено: \(sa.attendedCount) из \(sa.totalPlanned) · \(AttendanceManager.formatSkips(sa.missedCount))")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(AttendanceManager.formatBudgetStatus(missed: sa.missedCount, planned: sa.totalPlanned, limitPct: limitPct))
                    .font(.caption.bold())
                    .foregroundColor(color)
            }

            Spacer()
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)
    }

    private var teachersCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Преподаватели")
                .font(.subheadline.bold())
                .foregroundColor(.primary)

            ForEach(teacherGroups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.lessonTypeLabel)
                        .font(.caption.bold())
                        .foregroundColor(lessonTypeColor(for: group.rawTypeCode))

                    ForEach(group.teachers, id: \.self) { teacher in
                        Button(action: {
                            HapticsService.shared.selection()
                            dismiss()
                            onSelectTeacher(teacher)
                        }) {
                            HStack {
                                Image(systemName: "person.fill")
                                    .font(.caption)
                                    .foregroundColor(.uniNextSky)
                                Text(teacher)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if group.id != teacherGroups.last?.id {
                    Divider().opacity(0.25)
                }
            }
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)
    }

    private var photosCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Фотографии с доски (\(photoURLs.count))")
                .font(.subheadline.bold())
                .foregroundColor(.primary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(photoURLs, id: \.path) { url in
                        Button(action: { fullscreenPhotoURL = url }) {
                            #if canImport(UIKit)
                            if let uiImage = UIImage(contentsOfFile: url.path) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 96, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            #endif
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Заметки и домашки (\(subjectNotes.count))")
                .font(.subheadline.bold())
                .foregroundColor(.primary)

            if subjectNotes.isEmpty {
                Text("Пока нет заметок по этому предмету. Нажмите на пару в расписании, чтобы добавить задание или фото.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(subjectNotes) { note in
                    Button(action: {
                        if let date = note.date {
                            HapticsService.shared.selection()
                            dismiss()
                            onNavigateToDate(date)
                        }
                    }) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: note.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.subheadline)
                                .foregroundColor(note.isCompleted ? .uniLiveEmerald : .uniNextSky)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(note.formattedDate) · \(note.lessonNumber) пара")
                                    .font(.caption2.bold())
                                    .foregroundColor(.secondary)

                                Text(note.noteText.isEmpty ? "Фотография" : note.noteText)
                                    .font(.subheadline)
                                    .foregroundColor(note.isCompleted ? .secondary : .primary)
                                    .strikethrough(note.isCompleted)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)
    }

    private var linksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Полезные ссылки")
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)

                Spacer()

                Button(action: {
                    HapticsService.shared.selection()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showAddLinkForm.toggle()
                        linkError = nil
                    }
                }) {
                    Label(showAddLinkForm ? "Скрыть" : "Добавить", systemImage: showAddLinkForm ? "xmark" : "plus")
                        .font(.caption.bold())
                        .foregroundColor(.uniNextSky)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .liquidGlassCapsule(tint: .uniNextSky, reducedTransparency: reducedTransparency)
                }
                .buttonStyle(.plain)
            }

            if showAddLinkForm {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Название (например: СДО / Чат)", text: $newLinkTitle)
                        .textFieldStyle(.roundedBorder)

                    TextField("https://...", text: $newLinkUrl)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)

                    if let linkError {
                        Text(linkError)
                            .font(.caption)
                            .foregroundColor(.uniRose)
                    }

                    Button(action: saveNewLink) {
                        Text("Сохранить ссылку")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Color.accentColor)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }

            if links.isEmpty && !showAddLinkForm {
                Text("Добавьте ссылки на СДО, Telegram-чат или материалы курса.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(links) { link in
                    HStack(spacing: 10) {
                        Button(action: {
                            if let url = URL(string: link.url) {
                                openURL(url)
                            }
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "link.circle.fill")
                                    .foregroundColor(.uniNextSky)
                                    .font(.title3)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(link.title)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                    Text(SubjectHubHelper.extractHostLabel(link.url))
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)

                        Button(role: .destructive, action: {
                            repository.deleteSubjectLink(
                                semester: semester,
                                profile: targetName,
                                subject: subjectName,
                                id: link.id
                            )
                            reloadLinks()
                            HapticsService.shared.notification(.warning)
                        }) {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundColor(.uniRose)
                                .padding(6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(15)
        .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)
    }

    private func reloadLinks() {
        links = repository.getSubjectLinks(semester: semester, profile: targetName, subject: subjectName)
    }

    private func saveNewLink() {
        guard SubjectHubHelper.normalizeUrl(newLinkUrl) != nil else {
            linkError = "Введите корректную ссылку (https://...)"
            return
        }
        repository.addSubjectLink(
            semester: semester,
            profile: targetName,
            subject: subjectName,
            title: newLinkTitle,
            rawUrl: newLinkUrl
        )
        newLinkTitle = ""
        newLinkUrl = ""
        linkError = nil
        showAddLinkForm = false
        reloadLinks()
        HapticsService.shared.notification(.success)
    }

    private func budgetColor(_ health: BudgetHealth) -> Color {
        switch health {
        case .safe: return .uniLiveEmerald
        case .warning: return .uniWindowAmber
        case .exceeded: return .uniRose
        }
    }
}

private struct FullscreenSubjectPhotoSheet: View {
    @Environment(\.dismiss) private var dismiss
    let photoURL: URL

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                #if canImport(UIKit)
                if let uiImage = UIImage(contentsOfFile: photoURL.path) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .padding()
                }
                #endif
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundColor(.white)
                }
            }
        }
    }
}
