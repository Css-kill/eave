import Foundation
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@Suite("Settings store migrations")
struct SettingsStoreMigrationTests {
    @Test("legacy media HUD setting migrates to quiet default")
    func legacyMediaHUDSettingMigratesToQuietDefault() throws {
        let suiteName = "NotchCommandCenterTests.SettingsStoreMigration.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var legacySettings = AppSettings.default
        legacySettings.hudMediaEnabled = true
        let data = try JSONEncoder().encode(legacySettings)
        defaults.set(data, forKey: "NotchCommandCenter.settings")

        let migrated = UserDefaultsSettingsStore(defaults: defaults).load()

        #expect(migrated.hudMediaEnabled == false)
    }
}
