import CoreGraphics
import Foundation
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
private final class FakeVisibility: MenuBarVisibilityRestricting {
    var isAvailable = true
    var succeeds = true
    var calls: [String] = []
    /// When set, answers wait until `answer()`, as the system's do. A later
    /// request or a lift overtakes the ones still waiting.
    var answersLater = false
    private var pending: [(completion: @MainActor (MenuBarRestrictionResult) -> Void, overtaken: Bool)] = []

    func restrict(allowing bundleIdentifiers: [String], completion: @escaping @MainActor (MenuBarRestrictionResult) -> Void) {
        calls.append("restrict:" + bundleIdentifiers.joined(separator: ","))
        overtakePending()
        if answersLater {
            pending.append((completion, false))
        } else {
            completion(succeeds ? .held : .refused)
        }
    }

    func lift() {
        calls.append("lift")
        overtakePending()
    }

    private func overtakePending() {
        pending = pending.map { ($0.completion, true) }
    }

    func answer() {
        let waiting = pending
        pending = []
        for item in waiting {
            item.completion(item.overtaken ? .superseded : (succeeds ? .held : .refused))
        }
    }
}

@MainActor
@Suite("Menu bar icon hider")
struct MenuBarIconHiderTests {
    private let visibility = FakeVisibility()
    private static let screen = MenuBarScreen(
        frame: CGRect(x: 0, y: 0, width: 1800, height: 1169), menuBarHeight: 37, rightAreaMinX: 1000
    )
    private static let inZone = CGPoint(x: 1200, y: 1160)
    private static let offBar = CGPoint(x: 400, y: 500)

    private func settings(enabled: Bool, shown: [String] = ["com.wechat"]) -> AppSettings {
        var settings = AppSettings.default
        settings.menuBarHidingEnabled = enabled
        settings.menuBarAlwaysShown = shown
        return settings
    }

    /// The hider's clock, pointer and windows.
    private final class Driver {
        var now: TimeInterval = 0
        var pointer = CGPoint(x: 400, y: 500)
        var windows: [MenuBarWindowInfo] = []
        var runningApps: [MenuBarRunningApp] = []
    }

    private func makeHider(_ driver: Driver) -> MenuBarIconHider {
        MenuBarIconHider(
            visibility: visibility,
            ownBundleIdentifier: "own",
            ownPID: 1,
            clock: { driver.now },
            pointer: { driver.pointer },
            windows: { driver.windows },
            screens: { [Self.screen] },
            runningApps: { driver.runningApps },
            startsTimer: false
        )
    }

    private func run(_ hider: MenuBarIconHider, _ driver: Driver, until end: TimeInterval) {
        while driver.now < end - 1e-9 {
            driver.now += 0.05
            hider.tick()
        }
    }

    @Test("nothing is tucked away while the switch is off")
    func off() {
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: false))
        #expect(visibility.calls.isEmpty)
    }

    @Test("turning it on keeps the picked apps and Eave")
    func on() {
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: true))
        #expect(visibility.calls == ["restrict:com.wechat,own"])
    }

    @Test("resting on the menu bar shows the icons; leaving it tucks them away again")
    func hover() {
        let driver = Driver()
        let hider = makeHider(driver)
        hider.apply(settings(enabled: true))
        driver.pointer = Self.inZone
        run(hider, driver, until: 0.2)
        #expect(visibility.calls == ["restrict:com.wechat,own"])
        run(hider, driver, until: 0.4)
        #expect(visibility.calls.last == "lift")

        driver.pointer = Self.offBar
        run(hider, driver, until: 3.3)
        #expect(visibility.calls.last == "lift")
        run(hider, driver, until: 3.6)
        #expect(visibility.calls == ["restrict:com.wechat,own", "lift", "restrict:com.wechat,own"])
    }

    @Test("an open menu from the bar keeps the icons up")
    func menuKeepsIcons() {
        let driver = Driver()
        let hider = makeHider(driver)
        hider.apply(settings(enabled: true))
        driver.pointer = Self.inZone
        run(hider, driver, until: 0.4)
        driver.pointer = Self.offBar
        driver.windows = [MenuBarWindowInfo(ownerPID: 9, layer: 101, bounds: CGRect(x: 1200, y: 37, width: 200, height: 300))]
        run(hider, driver, until: 10)
        #expect(visibility.calls.last == "lift")
    }

    @Test("changing the kept apps while tucked away swaps the list without showing everything")
    func swapList() {
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: true))
        hider.apply(settings(enabled: true, shown: ["com.wechat", "com.docker"]))
        #expect(visibility.calls == ["restrict:com.wechat,own", "restrict:com.wechat,com.docker,own"])
    }

    @Test("turning it off or quitting brings every icon back")
    func offAgain() {
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: true))
        hider.apply(settings(enabled: false))
        #expect(visibility.calls == ["restrict:com.wechat,own", "lift"])

        hider.apply(settings(enabled: true))
        hider.stop()
        #expect(visibility.calls.suffix(2) == ["restrict:com.wechat,own", "lift"])
    }

    @Test("a refused request is not repeated until the settings change")
    func failure() {
        let driver = Driver()
        visibility.succeeds = false
        let hider = makeHider(driver)
        hider.apply(settings(enabled: true))
        run(hider, driver, until: 5)
        #expect(visibility.calls == ["restrict:com.wechat,own"])
        hider.apply(settings(enabled: true, shown: []))
        #expect(visibility.calls == ["restrict:com.wechat,own", "restrict:own"])
    }

    @Test("the shortcut shows the icons and tucks them away")
    func shortcut() {
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: true))
        hider.toggleReveal()
        hider.toggleReveal()
        #expect(visibility.calls == ["restrict:com.wechat,own", "lift", "restrict:com.wechat,own"])
    }

    @Test("showing the icons while the system is still answering waits for the answer, then shows them")
    func revealWhileAnswering() {
        visibility.answersLater = true
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: true))
        visibility.answer()
        hider.apply(settings(enabled: true, shown: ["com.wechat", "com.docker"]))
        hider.toggleReveal()
        #expect(visibility.calls.last == "lift")
        // The overtaken answer neither hides the icons again nor counts as refused.
        visibility.answer()
        #expect(visibility.calls.last == "lift")

        hider.toggleReveal()
        visibility.answer()
        #expect(visibility.calls.last == "restrict:com.wechat,com.docker,own")
    }

    @Test("turning it off brings the icons back at once, even with the system still answering")
    func stopWhileAnswering() {
        visibility.answersLater = true
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: true))
        hider.apply(settings(enabled: false))
        #expect(visibility.calls == ["restrict:com.wechat,own", "lift"])
        visibility.answer()
        #expect(visibility.calls == ["restrict:com.wechat,own", "lift"])

        hider.apply(settings(enabled: true))
        #expect(visibility.calls.last == "restrict:com.wechat,own")
    }

    @Test("without the system's support nothing is asked")
    func unavailable() {
        visibility.isAvailable = false
        let hider = makeHider(Driver())
        hider.apply(settings(enabled: true))
        hider.toggleReveal()
        #expect(visibility.calls.isEmpty)
        #expect(!hider.isAvailable)
    }

    @Test("a kept app's helper is allowed with it, also when the app opens later")
    func helpers() {
        let driver = Driver()
        let lark = MenuBarRunningApp(bundleIdentifier: "com.lark", bundlePath: "/Applications/Lark.app")
        let helper = MenuBarRunningApp(
            bundleIdentifier: "com.lark.helper", bundlePath: "/Applications/Lark.app/Contents/Helpers/Lark Helper.app"
        )
        let hider = makeHider(driver)
        hider.apply(settings(enabled: true, shown: ["com.lark"]))
        #expect(visibility.calls == ["restrict:com.lark,own"])

        driver.runningApps = [lark, helper]
        hider.runningAppsChanged()
        #expect(visibility.calls.last == "restrict:com.lark,com.lark.helper,own")

        // An app that is not kept opening changes nothing.
        let count = visibility.calls.count
        driver.runningApps.append(MenuBarRunningApp(bundleIdentifier: "com.other", bundlePath: "/Applications/Other.app"))
        hider.runningAppsChanged()
        #expect(visibility.calls.count == count)
    }

    @Test("running apps are not watched while the switch is off")
    func helpersWhileOff() {
        let driver = Driver()
        let hider = makeHider(driver)
        hider.apply(settings(enabled: false, shown: ["com.lark"]))
        hider.runningAppsChanged()
        #expect(visibility.calls.isEmpty)
    }
}
