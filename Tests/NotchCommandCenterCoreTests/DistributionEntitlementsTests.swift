import Foundation
import Testing

@Suite("Distribution entitlements")
struct DistributionEntitlementsTests {
    @Test("release entitlements include Today permission capabilities")
    func releaseEntitlementsIncludeTodayPermissionCapabilities() throws {
        let entitlements = try releaseEntitlements()

        #expect(entitlements["com.apple.security.personal-information.calendars"] as? Bool == true)
        #expect(entitlements["com.apple.security.personal-information.location"] as? Bool == true)
    }

    @Test("staged app bundle includes configured application icon")
    func stagedAppBundleIncludesConfiguredApplicationIcon() throws {
        let packageRoot = Self.packageRoot()
        let buildScript = packageRoot
            .appendingPathComponent("script")
            .appendingPathComponent("build_and_run.sh")
        let script = try String(contentsOf: buildScript, encoding: .utf8)

        #expect(script.contains("APP_ICON_NAME=\"Eave.icns\""))
        #expect(script.contains("CFBundleIconFile"))
        #expect(script.contains("iconutil -c icns"))
        #expect(script.contains("$APP_RESOURCES/$APP_ICON_NAME"))
    }

    private func releaseEntitlements() throws -> [String: Any] {
        let packageRoot = Self.packageRoot()
        let entitlementsURL = packageRoot
            .appendingPathComponent("entitlements")
            .appendingPathComponent("release.entitlements")
        let data = try Data(contentsOf: entitlementsURL)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return try #require(plist as? [String: Any])
    }

    private static func packageRoot() -> URL {
        let testFile = URL(fileURLWithPath: #filePath)
        return testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}
