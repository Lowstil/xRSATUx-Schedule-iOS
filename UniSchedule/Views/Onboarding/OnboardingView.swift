import SwiftUI

/// 3-screen Liquid Glass Onboarding matching Android v3.5.
public struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var repository = ScheduleRepository.shared
    @AppStorage(Constants.prefReducedTransparency) private var reducedTransparency = false
    @AppStorage(Constants.prefAutoSyncEnabled) private var autoSyncEnabled = true
    @AppStorage(Constants.prefRemindersEnabled) private var remindersEnabled = false
    @AppStorage(Constants.prefOnboardingCompleted) private var onboardingCompleted = false

    @State private var currentPage = 0
    @State private var searchText = ""
    @State private var selectedTab: SelectionTab = .groups
    @State private var selectedTargetName: String
    @State private var selectedIsGroup: Bool
    @State private var notificationGranted = false

    public let onComplete: (String, Bool) -> Void

    public init(onComplete: @escaping (String, Bool) -> Void) {
        self.onComplete = onComplete
        let savedName = UserDefaults.standard.string(forKey: Constants.prefSelectionName) ?? "ИВБ-24"
        let savedIsGroup = (UserDefaults.standard.string(forKey: Constants.prefSelectionType) ?? "group") == "group"
        _selectedTargetName = State(initialValue: savedName)
        _selectedIsGroup = State(initialValue: savedIsGroup)
    }

    private var filteredTargets: [String] {
        let base = (selectedTab == .teachers) ? repository.teachers : repository.groups
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return Array(base.prefix(30)) }
        return Array(base.filter { $0.localizedCaseInsensitiveContains(q) }.prefix(30))
    }

    public var body: some View {
        ZStack {
            AmbientBackdropView(reducedTransparency: reducedTransparency)

            VStack(spacing: 12) {
                HStack {
                    Text("Шаг \(currentPage + 1) из 3")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)

                    Spacer()

                    Button("Пропустить") {
                        finishOnboarding()
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    featuresPage.tag(1)
                    notificationsPage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                // Bottom CTA
                Button(action: {
                    HapticsService.shared.selection()
                    if currentPage < 2 {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            currentPage += 1
                        }
                    } else {
                        finishOnboarding()
                    }
                }) {
                    Text(currentPage < 2 ? "Далее" : "Начать работу")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.accentColor)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
            }
        }
    }

    private var welcomePage: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.accentColor.opacity(0.16))
                        .frame(width: 52, height: 52)
                    Image(systemName: "airplane.departure")
                        .font(.title2.bold())
                        .foregroundColor(.accentColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("РГАТУ Расписание")
                        .font(.title2.bold())
                    Text("Выберите вашу группу или преподавателя")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 20)

            Picker("Тип", selection: $selectedTab) {
                Text("Группы").tag(SelectionTab.groups)
                Text("Преподаватели").tag(SelectionTab.teachers)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)

            SearchBarView(text: $searchText)
                .padding(.horizontal, 20)

            HStack {
                Text("Выбрано:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(selectedTargetName)
                    .font(.subheadline.bold())
                    .foregroundColor(.accentColor)
            }
            .padding(.horizontal, 20)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(filteredTargets, id: \.self) { name in
                        let isSelected = name.caseInsensitiveCompare(selectedTargetName) == .orderedSame
                        Button(action: {
                            HapticsService.shared.selection()
                            selectedTargetName = name
                            selectedIsGroup = (selectedTab != .teachers)
                        }) {
                            HStack {
                                Text(name)
                                    .font(.subheadline.weight(isSelected ? .bold : .medium))
                                    .foregroundColor(.primary)
                                Spacer()
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(isSelected ? .accentColor : .secondary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .liquidGlassCard(
                                cornerRadius: 14,
                                state: isSelected ? .next : .normal,
                                reducedTransparency: reducedTransparency
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
        .padding(.top, 8)
    }

    private var featuresPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Всё под рукой")
                    .font(.title2.bold())
                Text("Быстрая навигация, контроль пропусков и полезные инструменты")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                featureRow(
                    icon: "rectangle.split.3x3",
                    color: .uniNextSky,
                    title: "Режим День и Сетка недели",
                    subtitle: "Переключайтесь между карточками дня (36 недель Осень/Весна) и компактной сеткой ПН–СБ."
                )
                featureRow(
                    icon: "books.vertical",
                    color: .uniCustomPurple,
                    title: "Досье предмета и домашки",
                    subtitle: "Нажмите на название предмета для прогресса курса, фото доски и полезных ссылок."
                )
                featureRow(
                    icon: "checkmark.seal",
                    color: .uniLiveEmerald,
                    title: "Посещаемость 3.0 и Н-ки",
                    subtitle: "Удерживайте карточку пары для отметки и следите за допустимым порогом пропусков."
                )
                featureRow(
                    icon: "building.2",
                    color: .uniWindowAmber,
                    title: "Свободные аудитории и преподаватели",
                    subtitle: "Находите свободные кабинеты по корпусам и текущее место преподавателя."
                )
            }
            .padding(20)
        }
    }

    private var notificationsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Уведомления и синхронизация")
                    .font(.title2.bold())
                Text("Получайте напоминания перед парой и узнавайте об изменениях расписания")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                VStack(spacing: 12) {
                    Toggle("Фоновая автосинхронизация (12 ч)", isOn: $autoSyncEnabled)
                        .font(.subheadline.weight(.medium))

                    Divider().opacity(0.25)

                    Toggle("Напоминание перед началом пары", isOn: $remindersEnabled)
                        .font(.subheadline.weight(.medium))

                    Divider().opacity(0.25)

                    Button(action: {
                        Task {
                            notificationGranted = await NotificationManager.shared.requestAuthorization()
                        }
                    }) {
                        HStack {
                            Image(systemName: notificationGranted ? "bell.badge.fill" : "bell")
                            Text(notificationGranted ? "Уведомления разрешены" : "Разрешить уведомления")
                                .font(.subheadline.bold())
                            Spacer()
                        }
                        .foregroundColor(notificationGranted ? .uniLiveEmerald : .accentColor)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)
            }
            .padding(20)
        }
    }

    private func featureRow(icon: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3.bold())
                .foregroundColor(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 16, reducedTransparency: reducedTransparency)
    }

    private func finishOnboarding() {
        onboardingCompleted = true
        AutoSyncManager.shared.scheduleNextSyncIfEnabled()
        onComplete(selectedTargetName, selectedIsGroup)
        dismiss()
    }
}

// MARK: - GitHub Release Update Sheet (v3.5)

public struct UpdateAvailableSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage(Constants.prefReducedTransparency) private var reducedTransparency = false

    public let release: AppReleaseInfo

    public init(release: AppReleaseInfo) {
        self.release = release
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdropView(reducedTransparency: reducedTransparency)

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Доступно обновление")
                                .font(.title3.bold())
                            Spacer()
                            Text(release.tagName)
                                .font(.caption.bold())
                                .foregroundColor(.uniLiveEmerald)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .liquidGlassCapsule(tint: .uniLiveEmerald, reducedTransparency: reducedTransparency)
                        }

                        Text(release.releaseName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)

                    ScrollView {
                        Text(release.changelog)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                    }
                    .liquidGlassCard(cornerRadius: 18, reducedTransparency: reducedTransparency)

                    VStack(spacing: 10) {
                        Button(action: {
                            if let url = URL(string: release.htmlUrl) {
                                openURL(url)
                            }
                            dismiss()
                        }) {
                            Text("Открыть релиз на GitHub")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Color.accentColor)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        HStack(spacing: 10) {
                            Button("Напомнить позже") {
                                dismiss()
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .liquidGlassCapsule(reducedTransparency: reducedTransparency)

                            Button("Пропустить версию") {
                                AppUpdateManager.shared.skipVersion(release.tagName)
                                dismiss()
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .liquidGlassCapsule(reducedTransparency: reducedTransparency)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .navigationTitle("Обновление")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
