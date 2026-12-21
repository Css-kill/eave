import Foundation
import NotchCommandCenterCore

protocol SettingsStoring {
    func load() -> AppSettings
    func save(_ settings: AppSettings)
}

final class UserDefaultsSettingsStore: SettingsStoring {
    private let key = "NotchCommandCenter.settings"
    private let advancedMigrationKey = "NotchCommandCenter.settings.advancedModulesMigrated"
    private let compactLayoutMigrationKey = "NotchCommandCenter.settings.compactLayoutMigrated"
    private let notchMergeMigrationKey = "NotchCommandCenter.settings.notchMergeMigrated"
    private let smoothHoverTimingMigrationKey = "NotchCommandCenter.settings.smoothHoverTimingMigrated"
    private let m6VisualRefreshMigrationKey = "NotchCommandCenter.settings.m6VisualRefreshMigrated"
    private let quietMediaHUDMigrationKey = "NotchCommandCenter.settings.quietMediaHUDMigrated"
    private let closedWingMigrationKey = "NotchCommandCenter.settings.closedWingMigrated"
    private let sourceCardsMigrationKey = "NotchCommandCenter.settings.sourceCardsMigrated"
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> AppSettings {
        guard
            let data = defaults.data(forKey: key),
            var settings = try? decoder.decode(AppSettings.self, from: data)
        else {
            return .default
        }
        if !defaults.bool(forKey: advancedMigrationKey) {
            settings.enabledModules.formUnion(FeatureID.defaultEnabledModules)
            save(settings)
            defaults.set(true, forKey: advancedMigrationKey)
        }
        if !defaults.bool(forKey: compactLayoutMigrationKey) {
            settings.dimensions = settings.dimensions.compactedForCommandSurface()
            save(settings)
            defaults.set(true, forKey: compactLayoutMigrationKey)
        }
        if !defaults.bool(forKey: notchMergeMigrationKey) {
            settings.dimensions = settings.dimensions.migratedForNotchMerge()
            save(settings)
            defaults.set(true, forKey: notchMergeMigrationKey)
        }
        if !defaults.bool(forKey: smoothHoverTimingMigrationKey) {
            let migrated = settings.migratedForSmoothHoverTiming()
            if migrated != settings {
                settings = migrated
                save(settings)
            }
            defaults.set(true, forKey: smoothHoverTimingMigrationKey)
        }
        if !defaults.bool(forKey: m6VisualRefreshMigrationKey) {
            let migrated = settings.migratedForM6VisualRefresh()
            if migrated != settings {
                settings = migrated
                save(settings)
            }
            defaults.set(true, forKey: m6VisualRefreshMigrationKey)
        }
        if !defaults.bool(forKey: quietMediaHUDMigrationKey) {
            if settings.hudMediaEnabled {
                settings.hudMediaEnabled = false
                save(settings)
            }
            defaults.set(true, forKey: quietMediaHUDMigrationKey)
        }
        if !defaults.bool(forKey: closedWingMigrationKey) {
            settings = settings.migratedForClosedWingSetting()
            save(settings)
            defaults.set(true, forKey: closedWingMigrationKey)
        }
        if !defaults.bool(forKey: sourceCardsMigrationKey) {
            settings = settings.migratedForSourceCards()
            save(settings)
            defaults.set(true, forKey: sourceCardsMigrationKey)
        }
        let normalized = settings.normalizedForNotchSurface()
        if normalized != settings {
            settings = normalized
            save(settings)
        }
        return settings
    }

    func save(_ settings: AppSettings) {
        guard let data = try? encoder.encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}
