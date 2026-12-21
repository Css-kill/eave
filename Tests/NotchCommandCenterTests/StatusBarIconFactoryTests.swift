import AppKit
import Testing
@testable import NotchCommandCenter

@Suite("Status bar icon")
struct StatusBarIconFactoryTests {
    @Test("app icon is a menu bar template image")
    func appIconIsMenuBarTemplateImage() {
        let image = StatusBarIconFactory.appIcon()

        #expect(image.isTemplate)
        #expect(image.size == NSSize(width: 22, height: 18))
    }
}
