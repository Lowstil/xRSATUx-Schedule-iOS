import Foundation
import Combine
import UserNotifications
#if canImport(BackgroundTasks)
import BackgroundTasks
#endif
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Quick Actions Router

public enum QuickActionType: String {
    case rooms = "com.university.schedule.shortcut.rooms"
    case teacher = "com.university.schedule.shortcut.teacher"
    case homework = "com.university.schedule.shortcut.homework"
}

@MainActor
public final class QuickActionRouter: ObservableObject {
    public static let shared = QuickActionRouter()
    @Published public var pendingAction: QuickActionType? = nil

    private init() {}

    public func handleShortcutType(_ type: String) {
        if let action = QuickActionType(rawValue: type) {
            pendingAction = action
        }
    }
}

// MARK: - GitHub Release Updater (v3.5)

public struct AppReleaseInfo: Equatable, Identifiable {
    public var id: String { tagName }
    public let tagName: String
    public let releaseName: String
    public let changelog: String
    public let htmlUrl: String

    public init(tagName: String, releaseName: String, changelog: String, htmlUrl: String) {
        self.tagName = tagName
        self.releaseName = releaseName
        self.changelog = changelog
        self.htmlUrl = htmlUrl
    }
}

public final class AppUpdateManager {
    public static let shared = AppUpdateManager()
    private let autoCheckInterval: TimeInterval = 48 * 60 * 60

    private init() {}

    public static func isNewerVersion(remote: String, local: String) -> Bool {
        let rParts = parseVersionComponents(remote)
        let lParts = parseVersionComponents(local)
        let count = max(rParts.count, lParts.count)
        for i in 0..<count {
            let r = i < rParts.count ? rParts[i] : 0
            let l = i < lParts.count ? lParts[i] : 0
            if r != l {
                return r > l
            }
        }
        return false
    }

    private static func parseVersionComponents(_ raw: String) -> [Int] {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if cleaned.hasPrefix("v") {
            cleaned.removeFirst()
        }
        if let dashIdx = cleaned.firstIndex(of: "-") {
            cleaned = String(cleaned[..<dashIdx])
        }
        return cleaned.split(separator: ".").map { Int($0) ?? 0 }
    }

    public func checkForUpdate(
        force: Bool = false,
        userDefaults: UserDefaults = .standard
    ) async -> AppReleaseInfo? {
        if !force {
            let lastCheck = userDefaults.double(forKey: Constants.prefLastUpdateCheck)
            if lastCheck > 0 && Date().timeIntervalSince1970 - lastCheck < autoCheckInterval {
                return nil
            }
        }

        guard let url = URL(string: Constants.githubLatestReleaseAPIURL) else {
            return nil
        }

        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("UniSchedule-iOS/\(Constants.aboutVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            userDefaults.set(Date().timeIntervalSince1970, forKey: Constants.prefLastUpdateCheck)

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                return nil
            }

            if !force,
               let skipped = userDefaults.string(forKey: Constants.prefSkippedUpdateTag),
               skipped.caseInsensitiveCompare(tag) == .orderedSame {
                return nil
            }

            guard Self.isNewerVersion(remote: tag, local: Constants.aboutVersion) else {
                return nil
            }

            let name = (json["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let body = (json["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let htmlUrl = (json["html_url"] as? String) ?? Constants.githubReleasesURL

            return AppReleaseInfo(
                tagName: tag,
                releaseName: (name?.isEmpty == false ? name! : "UniSchedule \(tag)"),
                changelog: body.isEmpty ? "Улучшения стабильности и интерфейса." : body,
                htmlUrl: htmlUrl
            )
        } catch {
            return nil
        }
    }

    public func skipVersion(_ tag: String, userDefaults: UserDefaults = .standard) {
        userDefaults.set(tag, forKey: Constants.prefSkippedUpdateTag)
    }
}

// MARK: - Background Auto-Sync (12h refresh)

public final class AutoSyncManager {
    public static let shared = AutoSyncManager()
    private var didRegisterTask = false

    private init() {}

    public func registerBackgroundTaskIfNeeded() {
        #if canImport(BackgroundTasks) && os(iOS)
        guard !didRegisterTask else { return }
        didRegisterTask = true
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: Constants.bgAutoSyncTaskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self.handleAppRefresh(task: refreshTask)
        }
        #endif
    }

    public func scheduleNextSyncIfEnabled(userDefaults: UserDefaults = .standard) {
        let enabled = (userDefaults.object(forKey: Constants.prefAutoSyncEnabled) as? Bool) ?? true
        #if canImport(BackgroundTasks) && os(iOS)
        guard enabled else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Constants.bgAutoSyncTaskIdentifier)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: Constants.bgAutoSyncTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
        #endif
    }

    #if canImport(BackgroundTasks) && os(iOS)
    private func handleAppRefresh(task: BGAppRefreshTask) {
        scheduleNextSyncIfEnabled()
        let syncTask = Task {
            do {
                try await ScheduleRepository.shared.refreshSchedule()
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Constants.prefLastAutoSync)
                let (diff, examChanges, selectionName) = await MainActor.run {
                    let repo = ScheduleRepository.shared
                    let name = (UserDefaults.standard.string(forKey: Constants.prefSelectionName) ?? "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    return (repo.lastScheduleDiff, repo.lastExamChanges, name)
                }
                let targetName = (diff?.targetName).flatMap { $0.isEmpty ? nil : $0 } ?? selectionName
                if let notification = ExamDiffComputer.formatNotificationBody(
                    selectionName: targetName,
                    scheduleDiff: diff,
                    examChanges: examChanges
                ) {
                    postSyncNotification(title: notification.title, body: notification.body)
                }
                task.setTaskCompleted(success: true)
            } catch {
                task.setTaskCompleted(success: false)
            }
        }
        task.expirationHandler = {
            syncTask.cancel()
        }
    }
    #endif

    private func postSyncNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "auto_sync_diff_\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
