import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Language preference")
struct ProductTextLanguageTests {
    @Test("a picked language overrides the system one")
    func pickedLanguageOverridesTheSystemOne() {
        #expect(ProductLanguage.resolve(override: nil, systemLanguages: ["en-CN", "zh-Hans-CN"]) == .english)
        #expect(ProductLanguage.resolve(override: .simplifiedChinese, systemLanguages: ["en-CN"]) == .simplifiedChinese)
        #expect(ProductLanguage.resolve(override: .english, systemLanguages: ["zh-Hans-CN"]) == .english)
        #expect(LanguagePreference.simplifiedChinese.language == .simplifiedChinese)
    }

    @Test("language preference round-trips and defaults to the system")
    func languagePreferenceRoundTrips() throws {
        var settings = AppSettings.default
        #expect(settings.languagePreference == .system)
        settings.languagePreference = .simplifiedChinese
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(AppSettings.self, from: data).languagePreference == .simplifiedChinese)
        #expect(try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8)).languagePreference == .system)
        #expect(LanguagePreference.system.language == nil)
    }
}
