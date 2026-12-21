import Testing
@testable import NotchCommandCenterCore

@Suite("Product text localization")
struct ProductTextTests {
    @Test("language selection prefers Simplified Chinese for Chinese locales")
    func languageSelectionPrefersSimplifiedChineseForChineseLocales() {
        #expect(ProductLanguage.preferred(from: ["zh-Hans-CN"]) == .simplifiedChinese)
        #expect(ProductLanguage.preferred(from: ["zh-Hant-TW"]) == .simplifiedChinese)
        #expect(ProductLanguage.preferred(from: ["en-US", "zh-Hans-CN"]) == .english)
    }

    @Test("language selection falls back to English")
    func languageSelectionFallsBackToEnglish() {
        #expect(ProductLanguage.preferred(from: ["fr-FR"]) == .english)
        #expect(ProductLanguage.preferred(from: []) == .english)
    }

    @Test("feature names are localized")
    func featureNamesAreLocalized() {
        #expect(ProductText.text(.featureMedia, language: .english) == "Media")
        #expect(ProductText.text(.featureMedia, language: .simplifiedChinese) == "媒体")
        #expect(ProductText.text(.featureClipboard, language: .simplifiedChinese) == "剪贴板")
    }

    @Test("brand name stays English in every supported language")
    func brandNameStaysEnglishInEverySupportedLanguage() {
        #expect(ProductText.text(.appName, language: .english) == "Eave")
        #expect(ProductText.text(.appName, language: .simplifiedChinese) == "Eave")
        #expect(ProductText.text(.quitApp, language: .english) == "Quit Eave")
        #expect(ProductText.text(.quitApp, language: .simplifiedChinese).contains("Eave"))
    }

    @Test("core display names use product text")
    func coreDisplayNamesUseProductText() {
        #expect(FeatureID.today.displayName(language: .english) == "Today")
        #expect(FeatureID.today.displayName(language: .simplifiedChinese) == "今日")
        #expect(DisplayPolicy.notchedPreferred.displayName(language: .simplifiedChinese) == "优先刘海屏")
        #expect(MediaProviderPreference.automatic.displayName(language: .simplifiedChinese) == "自动")
    }

    @Test("status text is localized")
    func statusTextIsLocalized() {
        #expect(ProductText.text(.permissionGranted, language: .english) == "Granted")
        #expect(ProductText.text(.permissionGranted, language: .simplifiedChinese) == "已授权")
        #expect(DiagnosticStatus.warning.displayName(language: .simplifiedChinese) == "警告")
        #expect(ProductText.text(.weatherRequestTimedOut, language: .english) == "Weather request timed out")
        #expect(ProductText.text(.weatherRequestTimedOut, language: .simplifiedChinese) == "天气请求超时")
    }

    @Test("stats labels and hover descriptions are localized")
    func statsLabelsAndHoverDescriptionsAreLocalized() {
        #expect(ProductText.text(.statsNetwork, language: .english) == "Network")
        #expect(ProductText.text(.statsNetwork, language: .simplifiedChinese) == "网络")
        #expect(ProductText.text(.statsDown, language: .simplifiedChinese) == "下行")
        #expect(ProductText.text(.statsDiskWriteTooltip, language: .english).contains("write"))
        #expect(ProductText.text(.statsNetworkDownTooltip, language: .simplifiedChinese).contains("下载"))
    }
}
