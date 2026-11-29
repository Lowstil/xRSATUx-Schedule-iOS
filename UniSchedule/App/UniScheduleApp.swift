import SwiftUI
#if canImport(UIKit)
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let shortcutItem = options.shortcutItem {
            Task { @MainActor in
                QuickActionRouter.shared.handleShortcutType(shortcutItem.type)
            }
        }
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        Task { @MainActor in
            QuickActionRouter.shared.handleShortcutType(shortcutItem.type)
        }
        completionHandler(true)
    }
}
#endif

@main
struct UniScheduleApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif

    @AppStorage(Constants.prefThemeMode) private var savedTheme = ThemeMode.system.rawValue
    @AppStorage(Constants.prefGlassPreset) private var savedPreset = GlassPreset.default.rawValue
    @AppStorage(Constants.prefOnboardingCompleted) private var onboardingCompleted = false
    @Environment(\.colorScheme) private var systemColorScheme

    init() {
        AutoSyncManager.shared.registerBackgroundTaskIfNeeded()
        AutoSyncManager.shared.scheduleNextSyncIfEnabled()
    }

    private var colorScheme: ColorScheme? {
        ThemeMode(rawValue: savedTheme)?.colorScheme
    }

    private var effectiveTint: Color {
        let effectiveScheme = colorScheme ?? systemColorScheme
        return GlassPreset.fromId(savedPreset).accentColor(for: effectiveScheme)
    }

    var body: some Scene {
        WindowGroup {
            MainScheduleView()
                .preferredColorScheme(colorScheme)
                .tint(effectiveTint)
                .fullScreenCover(isPresented: Binding(
                    get: { !onboardingCompleted },
                    set: { if !$0 { onboardingCompleted = true } }
                )) {
                    OnboardingView { name, isGroup in
                        UserDefaults.standard.set(isGroup ? "group" : "teacher", forKey: Constants.prefSelectionType)
                        UserDefaults.standard.set(name, forKey: Constants.prefSelectionName)
                        ScheduleRepository.shared.saveFastTargetCache(
                            for: ScheduleRepository.shared.activeSemester,
                            targetName: name,
                            isGroup: isGroup
                        )
                        NotificationCenter.default.post(name: NSNotification.Name("SelectionTargetChanged"), object: nil)
                    }
                    .preferredColorScheme(colorScheme)
                    .tint(effectiveTint)
                }
        }
    }
}
