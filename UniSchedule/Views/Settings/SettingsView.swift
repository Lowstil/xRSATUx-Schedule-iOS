import SwiftUI
import UniformTypeIdentifiers

private struct SettingsExportTarget: Identifiable {
    let id = UUID()
    let day: DaySchedule?
    let week: WeekSchedule?
    let targetName: String
    let isGroup: Bool
}

public struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @StateObject private var viewModel = SettingsViewModel()
    @ObservedObject private var repository = ScheduleRepository.shared

    @State private var showingSelectionSheet = false
    @State private var showingFinderSheet = false
    @State private var showingDiffSheet = false
    @State private var showingBellSheet = false
    @State private var showingSessionSheet = false
    @State private var showingExcludedSheet = false
    @State private var exportTarget: SettingsExportTarget? = nil
    @State private var showingClearDataDialog = false

    @State private var backupDocument = BackupDocument()
    @State private var showingBackupExporter = false
    @State private var showingBackupImporter = false
    @State private var backupStatusTitle = ""
    @State private var backupStatusMessage = ""
    @State private var showingBackupAlert = false
    @State private var updateReleaseInfo: AppReleaseInfo? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdropView(reducedTransparency: viewModel.reducedTransparency)
                    .animation(.easeInOut(duration: 0.25), value: viewModel.reducedTransparency)

                ScrollView {
                    VStack(spacing: 16) {
                        // 1. Текущий выбор (cardSelection)
                        glassSection(title: "Текущий выбор") {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(Color.accentColor.opacity(0.16))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: viewModel.currentSelectionIsGroup ? "person.2.fill" : "person.fill")
                                        .font(.subheadline.bold())
                                        .foregroundColor(.accentColor)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(viewModel.currentSelectionName.isEmpty ? "Не выбрано" : viewModel.currentSelectionName)
                                        .font(.headline.bold())
                                        .foregroundColor(.primary)
                                        .lineLimit(1)

                                    Text(viewModel.currentSelectionIsGroup ? "Учебная группа" : "Преподаватель")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer(minLength: 8)

                                Button("Сменить") {
                                    HapticsService.shared.selection()
                                    showingSelectionSheet = true
                                }
                                .font(.subheadline.weight(.semibold))
                                .buttonStyle(GlassButtonStyle(variant: .secondary, reducedTransparency: viewModel.reducedTransparency))
                            }
                        }

                        // 2. Инструменты (cardTools)
                        glassSection(title: "Инструменты") {
                            VStack(spacing: 12) {
                                Button(action: {
                                    HapticsService.shared.selection()
                                    showingFinderSheet = true
                                }) {
                                    HStack(spacing: 10) {
                                        Image(systemName: "magnifyingglass.circle.fill")
                                            .foregroundColor(.uniNextSky)
                                            .font(.title3)
                                        Text("Свободные аудитории / Преподаватели")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.primary)
                                            .multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)

                                Divider().opacity(0.25)

                                Button(action: {
                                    HapticsService.shared.selection()
                                    showingBellSheet = true
                                }) {
                                    HStack(spacing: 10) {
                                        Image(systemName: "bell.circle.fill")
                                            .foregroundColor(.uniWindowAmber)
                                            .font(.title3)
                                        Text("Расписание звонков")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.primary)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)

                                Divider().opacity(0.25)

                                Button(action: {
                                    HapticsService.shared.selection()
                                    showingSessionSheet = true
                                }) {
                                    HStack(spacing: 10) {
                                        Image(systemName: "graduationcap.circle.fill")
                                            .foregroundColor(.uniPurple)
                                            .font(.title3)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Сессия и экзамены")
                                                .font(.subheadline.weight(.medium))
                                                .foregroundColor(.primary)
                                            Text(viewModel.examsLastUpdatedFormatted)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)

                                Divider().opacity(0.25)

                                Button(action: {
                                    HapticsService.shared.selection()
                                    showingDiffSheet = true
                                }) {
                                    HStack(spacing: 10) {
                                        Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                            .foregroundColor(viewModel.hasScheduleDiff ? .uniLiveEmerald : .secondary)
                                            .font(.title3)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Что изменилось в расписании")
                                                .font(.subheadline.weight(.medium))
                                                .foregroundColor(viewModel.hasScheduleDiff ? .primary : .secondary)
                                            if !viewModel.hasScheduleDiff {
                                                Text("Пока нет зафиксированных изменений")
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                            }
                                        }
                                        Spacer()
                                        if viewModel.hasScheduleDiff {
                                            Image(systemName: "chevron.right")
                                                .font(.caption.bold())
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(!viewModel.hasScheduleDiff || repository.lastScheduleDiff == nil)
                            }
                        }

                        // 3. Поделиться расписанием (cardShare)
                        glassSection(title: "Поделиться расписанием") {
                            Button(action: {
                                HapticsService.shared.selection()
                                let data = viewModel.buildCurrentExportData()
                                exportTarget = SettingsExportTarget(
                                    day: data.day,
                                    week: data.week,
                                    targetName: data.targetName,
                                    isGroup: data.isGroup
                                )
                            }) {
                                HStack(spacing: 10) {
                                    Image(systemName: "square.and.arrow.up.circle.fill")
                                        .foregroundColor(.accentColor)
                                        .font(.title3)
                                    Text("День / Неделя — картинка или текст")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(.primary)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.bold())
                                        .foregroundColor(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        // 4. Перезачёт и исключённые предметы (cardExcludedSubjects)
                        glassSection(title: "Перезачёт и исключённые предметы") {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(viewModel.currentSelectionIsGroup
                                     ? viewModel.excludedSubjectsSummary
                                     : "Доступно при выборе учебной группы")
                                    .font(.caption)
                                    .foregroundColor(.secondary)

                                Button(action: {
                                    HapticsService.shared.selection()
                                    showingExcludedSheet = true
                                }) {
                                    HStack(spacing: 10) {
                                        Image(systemName: "line.3.horizontal.decrease.circle.fill")
                                            .foregroundColor(viewModel.currentSelectionIsGroup ? .uniWindowAmber : .secondary)
                                            .font(.title3)
                                        Text("Настроить вычеркнутые предметы")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(viewModel.currentSelectionIsGroup ? .primary : .secondary)
                                            .multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(!viewModel.currentSelectionIsGroup)
                            }
                        }

                        // 5. Уведомления и таймер
                        glassSection(title: "Уведомления и таймер") {
                            VStack(spacing: 12) {
                                Toggle(isOn: $viewModel.liveLessonNotifEnabled) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Живое уведомление пары")
                                            .font(.subheadline.weight(.medium))
                                        Text("Этапы 45-5-45 и перемена для текущей пары")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Divider().opacity(0.25)

                                Toggle("Напоминание перед началом пары", isOn: $viewModel.remindersEnabled)
                                    .font(.subheadline.weight(.medium))

                                if viewModel.remindersEnabled {
                                    Divider().opacity(0.25)

                                    HStack {
                                        Text("Время напоминания")
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                        Picker("Время напоминания", selection: $viewModel.reminderMinutesBefore) {
                                            Text("За 10 минут").tag(10)
                                            Text("За 15 минут").tag(15)
                                            Text("За 30 минут").tag(30)
                                        }
                                        .pickerStyle(.menu)
                                    }
                                }

                                Divider().opacity(0.25)

                                Toggle("Утренний дайджест в 07:30", isOn: $viewModel.morningDigestEnabled)
                                    .font(.subheadline.weight(.medium))

                                Divider().opacity(0.25)

                                Toggle(isOn: $viewModel.autoSyncEnabled) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Фоновая автосинхронизация (12 ч)")
                                            .font(.subheadline.weight(.medium))
                                        Text("Автопроверка обновлений расписания в фоне")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }

                        // 6. Оформление и семестр
                        glassSection(title: "Оформление и семестр", footer: viewModel.semesterDescription) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Label("Тема приложения", systemImage: "circle.lefthalf.filled")
                                        .font(.subheadline.weight(.medium))
                                    Spacer()
                                    Picker("Тема приложения", selection: $viewModel.themeMode) {
                                        ForEach(ThemeMode.allCases) { mode in
                                            Text(mode.rawValue).tag(mode)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                }

                                Divider().opacity(0.25)

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Пресет Liquid Glass")
                                        .font(.subheadline.weight(.medium))

                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 10) {
                                            ForEach(GlassPreset.allCases) { preset in
                                                let isSelected = (viewModel.glassPreset == preset)
                                                Button(action: {
                                                    viewModel.glassPreset = preset
                                                }) {
                                                    VStack(spacing: 5) {
                                                        Circle()
                                                            .fill(
                                                                LinearGradient(
                                                                    colors: [preset.swatchStart, preset.swatchEnd],
                                                                    startPoint: .topLeading,
                                                                    endPoint: .bottomTrailing
                                                                )
                                                            )
                                                            .frame(width: 34, height: 34)
                                                            .overlay(
                                                                Circle().strokeBorder(
                                                                    isSelected ? Color.primary : Color.white.opacity(0.35),
                                                                    lineWidth: isSelected ? 2.2 : 1
                                                                )
                                                            )

                                                        Text(preset.displayName)
                                                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                                                            .foregroundColor(isSelected ? .primary : .secondary)
                                                    }
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        .padding(.vertical, 2)
                                    }
                                }

                                Divider().opacity(0.25)

                                Toggle(isOn: $viewModel.reducedTransparency) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Уменьшить прозрачность")
                                            .font(.subheadline.weight(.medium))
                                        Text("Снижает размытие и отключает анимацию фона")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Divider().opacity(0.25)

                                Picker(
                                    "Семестр",
                                    selection: Binding(
                                        get: { viewModel.selectedSemester },
                                        set: { viewModel.selectSemester($0) }
                                    )
                                ) {
                                    ForEach(SemesterType.allCases) { semester in
                                        Text(semester.shortName).tag(semester)
                                    }
                                }
                                .pickerStyle(.segmented)

                                Text(viewModel.selectedSemesterShortLabel)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.secondary)

                                Divider().opacity(0.25)

                                DatePicker(
                                    "Начало семестра",
                                    selection: $viewModel.semesterStartDate,
                                    displayedComponents: [.date]
                                )
                                .font(.subheadline.weight(.medium))
                            }
                        }

                        // 7. Кэш и данные
                        glassSection(title: "Кэш и данные", footer: viewModel.cacheStatusMessage) {
                            VStack(spacing: 12) {
                                Button(action: {
                                    Task { await viewModel.forceRefresh() }
                                }) {
                                    HStack {
                                        Label("Обновить расписание с сайта", systemImage: "arrow.clockwise")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.uniNextSky)
                                        Spacer()
                                        if viewModel.isRefreshing {
                                            ProgressView()
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(viewModel.isRefreshing)

                                Divider().opacity(0.25)

                                Button(action: {
                                    viewModel.clearCache()
                                }) {
                                    HStack {
                                        Label("Сбросить кэш", systemImage: "arrow.counterclockwise")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.uniWindowAmber)
                                        Spacer()
                                    }
                                }
                                .buttonStyle(.plain)

                                Divider().opacity(0.25)

                                Button(role: .destructive, action: {
                                    HapticsService.shared.impact(.medium)
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                        showingClearDataDialog = true
                                    }
                                }) {
                                    HStack {
                                        Label("Очистить данные", systemImage: "trash")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.uniRose)
                                        Spacer()
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // 7.5. Резервное копирование
                        glassSection(title: "Резервное копирование") {
                            VStack(spacing: 12) {
                                Button(action: {
                                    HapticsService.shared.selection()
                                    do {
                                        backupDocument = try viewModel.exportBackup()
                                        showingBackupExporter = true
                                    } catch {
                                        backupStatusTitle = "Ошибка экспорта"
                                        backupStatusMessage = error.localizedDescription
                                        showingBackupAlert = true
                                    }
                                }) {
                                    HStack {
                                        Label("Экспортировать копию (.json)", systemImage: "externaldrive.badge.plus")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.primary)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)

                                Divider().opacity(0.25)

                                Button(action: {
                                    HapticsService.shared.selection()
                                    showingBackupImporter = true
                                }) {
                                    HStack {
                                        Label("Восстановить из файла", systemImage: "arrow.down.doc")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.primary)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.bold())
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // 8. О приложении
                        glassSection(title: "О приложении") {
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(viewModel.aboutVersionText)
                                        .font(.headline.bold())
                                        .foregroundColor(.primary)

                                    Text(viewModel.lastUpdatedFormatted)
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    Text(viewModel.examsLastUpdatedFormatted)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Divider().opacity(0.25)

                                HStack {
                                    Text("Университет")
                                        .font(.subheadline)
                                    Spacer()
                                    Text("РГАТУ им. П.А. Соловьёва")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }

                                Button(action: {
                                    Task {
                                        if let release = await viewModel.checkForUpdatesManually() {
                                            updateReleaseInfo = release
                                        }
                                    }
                                }) {
                                    HStack(spacing: 8) {
                                        Image(systemName: "arrow.down.circle")
                                            .font(.subheadline.weight(.semibold))
                                        Text("Проверить обновления")
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                        if viewModel.isCheckingUpdate {
                                            ProgressView()
                                        }
                                    }
                                    .foregroundColor(.primary)
                                }
                                .buttonStyle(.plain)
                                .disabled(viewModel.isCheckingUpdate)

                                if let msg = viewModel.updateStatusMessage {
                                    Text(msg)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Button(action: {
                                    UserDefaults.standard.set(false, forKey: Constants.prefOnboardingCompleted)
                                    dismiss()
                                }) {
                                    HStack(spacing: 8) {
                                        Image(systemName: "sparkles.rectangle.stack")
                                            .font(.subheadline.weight(.semibold))
                                        Text("Показать знакомство заново")
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                    }
                                    .foregroundColor(.primary)
                                }
                                .buttonStyle(.plain)

                                Button(action: {
                                    HapticsService.shared.selection()
                                    if let url = URL(string: Constants.githubReleasesURL) {
                                        openURL(url)
                                    }
                                }) {
                                    HStack(spacing: 8) {
                                        Image(systemName: "sparkles")
                                            .font(.subheadline.weight(.semibold))
                                        Text("Что нового и релизы (GitHub)")
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Image(systemName: "arrow.up.right.square")
                                            .font(.caption.bold())
                                    }
                                }
                                .buttonStyle(GlassButtonStyle(variant: .primary, fullWidth: true, reducedTransparency: viewModel.reducedTransparency))
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }

                if showingClearDataDialog {
                    clearDataGlassDialog
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                        .zIndex(10)
                }
            }
            .preferredColorScheme(viewModel.themeMode.colorScheme)
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
            .sheet(isPresented: $showingSelectionSheet) {
                SelectionView { name, isGroup in
                    viewModel.selectTarget(name: name, isGroup: isGroup)
                }
            }
            .sheet(isPresented: $showingFinderSheet) {
                RoomTeacherFinderSheet(
                    repository: .shared,
                    weekCalculator: WeekCalculator(semesterStartDate: viewModel.semesterStartDate),
                    initialSemester: viewModel.selectedSemester
                )
            }
            .sheet(isPresented: $showingDiffSheet) {
                if let diff = repository.lastScheduleDiff {
                    ScheduleDiffSheet(diff: diff) {
                        showingDiffSheet = false
                    }
                }
            }
            .sheet(isPresented: $showingBellSheet) {
                BellScheduleSheet(clockState: ScheduleClock.compute(for: Date(), scheduleLessons: []))
            }
            .sheet(isPresented: $showingSessionSheet) {
                SessionScheduleSheet(
                    targetName: viewModel.currentSelectionName,
                    isGroup: viewModel.currentSelectionIsGroup,
                    onOpenFreeRooms: { _ in
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            showingFinderSheet = true
                        }
                    }
                )
            }
            .sheet(item: $exportTarget) { target in
                ExportScheduleSheet(
                    daySchedule: target.day,
                    weekSchedule: target.week,
                    targetName: target.targetName,
                    isGroup: target.isGroup
                )
            }
            .sheet(isPresented: $showingExcludedSheet) {
                ExcludedSubjectsSheet(
                    groupName: viewModel.currentSelectionName,
                    allSubjects: viewModel.allSubjectsForCurrentGroup
                )
            }
            .sheet(item: $updateReleaseInfo) { release in
                UpdateAvailableSheet(release: release)
            }
            .fileExporter(
                isPresented: $showingBackupExporter,
                document: backupDocument,
                contentType: .json,
                defaultFilename: "UniSchedule-Backup-\(DateUtils.isoDateFormatter.string(from: Date())).json"
            ) { result in
                switch result {
                case .success:
                    backupStatusTitle = "Копия сохранена"
                    backupStatusMessage = "Резервная копия заметок, фото, событий, ссылок и настроек успешно экспортирована."
                    showingBackupAlert = true
                case .failure(let error):
                    backupStatusTitle = "Ошибка экспорта"
                    backupStatusMessage = error.localizedDescription
                    showingBackupAlert = true
                }
            }
            .fileImporter(
                isPresented: $showingBackupImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    do {
                        let report = try viewModel.importBackup(from: url)
                        backupStatusTitle = "Данные восстановлены"
                        backupStatusMessage = report.summaryText
                    } catch {
                        backupStatusTitle = "Ошибка импорта"
                        backupStatusMessage = error.localizedDescription
                    }
                    showingBackupAlert = true
                case .failure(let error):
                    backupStatusTitle = "Ошибка импорта"
                    backupStatusMessage = error.localizedDescription
                    showingBackupAlert = true
                }
            }
            .alert(backupStatusTitle, isPresented: $showingBackupAlert) {
                Button("ОК", role: .cancel) {}
            } message: {
                Text(backupStatusMessage)
            }
        }
    }

    @ViewBuilder
    private func glassSection<Content: View>(
        title: String,
        footer: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption.bold())
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)

            content()
                .padding(14)
                .liquidGlassCard(cornerRadius: 18, state: .normal, reducedTransparency: viewModel.reducedTransparency)

            if let footer, !footer.isEmpty {
                Text(footer)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
            }
        }
    }

    private var clearDataGlassDialog: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showingClearDataDialog = false
                    }
                }

            VStack(spacing: 16) {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: 42))
                    .foregroundColor(.uniRose)

                VStack(spacing: 6) {
                    Text("Очистить данные")
                        .font(.headline.bold())
                        .foregroundColor(.primary)

                    Text("Удалить расписание и настройки?")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    Button("Отмена") {
                        HapticsService.shared.selection()
                        withAnimation(.easeOut(duration: 0.2)) {
                            showingClearDataDialog = false
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(GlassButtonStyle(variant: .secondary, fullWidth: true, reducedTransparency: viewModel.reducedTransparency))

                    Button("Удалить") {
                        viewModel.clearAllData()
                        withAnimation(.easeOut(duration: 0.2)) {
                            showingClearDataDialog = false
                        }
                    }
                    .font(.subheadline.bold())
                    .buttonStyle(GlassButtonStyle(variant: .danger, fullWidth: true, reducedTransparency: viewModel.reducedTransparency))
                }
            }
            .padding(22)
            .frame(maxWidth: 320)
            .liquidGlassCard(cornerRadius: 24, state: .normal, reducedTransparency: viewModel.reducedTransparency)
            .padding(.horizontal, 24)
        }
    }
}
