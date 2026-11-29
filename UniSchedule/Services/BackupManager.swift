import Foundation
import SwiftUI
import UniformTypeIdentifiers

public struct BackupSettings: Codable, Equatable {
    public var themeMode: String
    public var glassPreset: String
    public var reducedTransparency: Bool
    public var autoSyncEnabled: Bool
    public var remindersEnabled: Bool
    public var reminderMinutesBefore: Int
    public var morningDigestEnabled: Bool
    public var liveLessonNotifEnabled: Bool
    public var skipLimitPercent: Int

    public init(
        themeMode: String = ThemeMode.system.rawValue,
        glassPreset: String = GlassPreset.default.rawValue,
        reducedTransparency: Bool = false,
        autoSyncEnabled: Bool = true,
        remindersEnabled: Bool = false,
        reminderMinutesBefore: Int = 15,
        morningDigestEnabled: Bool = false,
        liveLessonNotifEnabled: Bool = true,
        skipLimitPercent: Int = 30
    ) {
        self.themeMode = themeMode
        self.glassPreset = glassPreset
        self.reducedTransparency = reducedTransparency
        self.autoSyncEnabled = autoSyncEnabled
        self.remindersEnabled = remindersEnabled
        self.reminderMinutesBefore = reminderMinutesBefore
        self.morningDigestEnabled = morningDigestEnabled
        self.liveLessonNotifEnabled = liveLessonNotifEnabled
        self.skipLimitPercent = skipLimitPercent
    }
}

public struct UniScheduleBackup: Codable {
    public var schemaVersion: Int
    public var exportedAt: Date
    public var favorites: [GroupOrTeacher]
    public var notes: [LessonNote]
    public var notePhotosBase64: [String: String]
    public var customEvents: [CustomEvent]
    public var skippedLessons: [String]
    public var attendedLessons: [String]
    public var manualAdjustments: [String: Int]
    public var excludedSubjects: [String: [String]]
    public var subjectLinks: [String: [SubjectLink]]
    public var settings: BackupSettings

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        favorites: [GroupOrTeacher] = [],
        notes: [LessonNote] = [],
        notePhotosBase64: [String: String] = [:],
        customEvents: [CustomEvent] = [],
        skippedLessons: [String] = [],
        attendedLessons: [String] = [],
        manualAdjustments: [String: Int] = [:],
        excludedSubjects: [String: [String]] = [:],
        subjectLinks: [String: [SubjectLink]] = [:],
        settings: BackupSettings = BackupSettings()
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.favorites = favorites
        self.notes = notes
        self.notePhotosBase64 = notePhotosBase64
        self.customEvents = customEvents
        self.skippedLessons = skippedLessons
        self.attendedLessons = attendedLessons
        self.manualAdjustments = manualAdjustments
        self.excludedSubjects = excludedSubjects
        self.subjectLinks = subjectLinks
        self.settings = settings
    }
}

public struct BackupRestoreReport: Equatable {
    public let notesCount: Int
    public let photosCount: Int
    public let customEventsCount: Int
    public let favoritesCount: Int
    public let linksCount: Int

    public var summaryText: String {
        "Восстановлено: заметок \(notesCount) (фото: \(photosCount)), событий \(customEventsCount), избранного \(favoritesCount), ссылок \(linksCount)."
    }
}

public struct BackupDocument: FileDocument {
    public static var readableContentTypes: [UTType] { [.json] }
    public var data: Data

    public init(data: Data = Data()) {
        self.data = data
    }

    public init(configuration: ReadConfiguration) throws {
        guard let content = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = content
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

public final class BackupManager {
    public static let shared = BackupManager()

    private init() {}

    public func exportBackupData(
        repository: ScheduleRepository = .shared,
        userDefaults: UserDefaults = .standard
    ) throws -> Data {
        let notes = repository.getAllNotes()
        var photosMap: [String: String] = [:]
        for note in notes {
            guard let path = note.imagePath, !path.isEmpty,
                  let fileURL = repository.loadNotePhotoURL(path: path),
                  let bytes = try? Data(contentsOf: fileURL) else {
                continue
            }
            photosMap[fileURL.lastPathComponent] = bytes.base64EncodedString()
        }

        let dict = userDefaults.dictionaryRepresentation()
        var manualAdjustments: [String: Int] = [:]
        var excludedSubjects: [String: [String]] = [:]
        for (key, value) in dict {
            if key.hasPrefix(Constants.prefAttendanceManualPrefix), let intVal = value as? Int {
                manualAdjustments[key] = intVal
            } else if key.hasPrefix(Constants.prefExcludedSubjectsPrefix), let arrVal = value as? [String] {
                excludedSubjects[key] = arrVal
            }
        }

        let settings = BackupSettings(
            themeMode: userDefaults.string(forKey: Constants.prefThemeMode) ?? ThemeMode.system.rawValue,
            glassPreset: userDefaults.string(forKey: Constants.prefGlassPreset) ?? GlassPreset.default.rawValue,
            reducedTransparency: userDefaults.bool(forKey: Constants.prefReducedTransparency),
            autoSyncEnabled: (userDefaults.object(forKey: Constants.prefAutoSyncEnabled) as? Bool) ?? true,
            remindersEnabled: userDefaults.bool(forKey: Constants.prefRemindersEnabled),
            reminderMinutesBefore: {
                let m = userDefaults.integer(forKey: Constants.prefReminderMinutesBefore)
                return m > 0 ? m : 15
            }(),
            morningDigestEnabled: userDefaults.bool(forKey: Constants.prefMorningDigestEnabled),
            liveLessonNotifEnabled: (userDefaults.object(forKey: Constants.prefLiveLessonNotifEnabled) as? Bool) ?? true,
            skipLimitPercent: AttendanceManager.shared.skipLimitPercent
        )

        let backup = UniScheduleBackup(
            schemaVersion: 1,
            exportedAt: Date(),
            favorites: repository.favorites,
            notes: notes,
            notePhotosBase64: photosMap,
            customEvents: repository.customEvents,
            skippedLessons: userDefaults.stringArray(forKey: Constants.prefSkippedLessons) ?? [],
            attendedLessons: userDefaults.stringArray(forKey: Constants.prefAttendedLessons) ?? [],
            manualAdjustments: manualAdjustments,
            excludedSubjects: excludedSubjects,
            subjectLinks: repository.exportAllSubjectLinks(),
            settings: settings
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    public func importBackupData(
        _ data: Data,
        repository: ScheduleRepository = .shared,
        userDefaults: UserDefaults = .standard
    ) throws -> BackupRestoreReport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(UniScheduleBackup.self, from: data)

        var restoredPhotoMap: [String: String] = [:]
        for (origName, b64) in backup.notePhotosBase64 {
            if let imgData = Data(base64Encoded: b64),
               let savedName = repository.saveNotePhoto(imgData) {
                restoredPhotoMap[origName] = savedName
            }
        }

        let remappedNotes: [LessonNote] = backup.notes.map { note in
            var copy = note
            if let path = note.imagePath {
                let fileName = URL(fileURLWithPath: path).lastPathComponent
                if let mapped = restoredPhotoMap[fileName] {
                    copy.imagePath = mapped
                }
            }
            return copy
        }

        repository.restoreBackupPayload(
            favorites: backup.favorites,
            notes: remappedNotes,
            customEvents: backup.customEvents,
            subjectLinks: backup.subjectLinks
        )

        userDefaults.set(backup.skippedLessons, forKey: Constants.prefSkippedLessons)
        userDefaults.set(backup.attendedLessons, forKey: Constants.prefAttendedLessons)

        // Replace manual adjustments & excluded subjects cleanly
        for key in userDefaults.dictionaryRepresentation().keys {
            if key.hasPrefix(Constants.prefAttendanceManualPrefix) ||
                key.hasPrefix(Constants.prefExcludedSubjectsPrefix) {
                userDefaults.removeObject(forKey: key)
            }
        }
        for (k, v) in backup.manualAdjustments {
            userDefaults.set(v, forKey: k)
        }
        for (k, v) in backup.excludedSubjects {
            userDefaults.set(v, forKey: k)
        }

        // Restore preferences
        userDefaults.set(backup.settings.themeMode, forKey: Constants.prefThemeMode)
        userDefaults.set(GlassPreset.fromId(backup.settings.glassPreset).rawValue, forKey: Constants.prefGlassPreset)
        userDefaults.set(backup.settings.reducedTransparency, forKey: Constants.prefReducedTransparency)
        userDefaults.set(backup.settings.autoSyncEnabled, forKey: Constants.prefAutoSyncEnabled)
        userDefaults.set(backup.settings.remindersEnabled, forKey: Constants.prefRemindersEnabled)
        userDefaults.set(backup.settings.reminderMinutesBefore, forKey: Constants.prefReminderMinutesBefore)
        userDefaults.set(backup.settings.morningDigestEnabled, forKey: Constants.prefMorningDigestEnabled)
        userDefaults.set(backup.settings.liveLessonNotifEnabled, forKey: Constants.prefLiveLessonNotifEnabled)
        AttendanceManager.shared.skipLimitPercent = backup.settings.skipLimitPercent
        AttendanceManager.shared.invalidateCache()

        NotificationCenter.default.post(name: NSNotification.Name("AttendanceChanged"), object: nil)
        NotificationCenter.default.post(name: NSNotification.Name("SemesterConfigChanged"), object: nil)
        NotificationCenter.default.post(name: NSNotification.Name("NotificationSettingsChanged"), object: nil)

        let linksTotal = backup.subjectLinks.values.reduce(0) { $0 + $1.count }
        return BackupRestoreReport(
            notesCount: remappedNotes.count,
            photosCount: restoredPhotoMap.count,
            customEventsCount: backup.customEvents.count,
            favoritesCount: backup.favorites.count,
            linksCount: linksTotal
        )
    }
}
