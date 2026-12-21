import Foundation
import NotchCommandCenterCore
import Testing

@Suite("Menu bar app list")
struct MenuBarAppListTests {
    private func app(
        _ id: String, _ name: String, _ path: String?, accessory: Bool = false, running: Bool = true
    ) -> MenuBarAppCandidate {
        MenuBarAppCandidate(bundleIdentifier: id, name: name, bundlePath: path, isAccessory: accessory, isRunning: running)
    }

    @Test("only apps installed in Applications are listed, not helpers or system agents")
    func onlyInstalledApps() {
        let list = MenuBarAppList.make(from: [
            app("com.clash", "Clash Verge", "/Applications/Clash Verge.app", accessory: true),
            app("com.clash.net", "Clash Verge Networking", "/Applications/Clash Verge.app/Contents/Library/Networking.app", accessory: true),
            app("com.apple.AirPlayUIAgent", "AirPlay Receiver", "/System/Library/CoreServices/AirPlayUIAgent.app", accessory: true),
            app("com.wechat", "WeChat", "/Applications/WeChat.app"),
            app("com.tool", "Tool", "/Applications/Utilities/Tool.app", accessory: true),
            app("com.dev", "Dev Build", "/Users/me/code/dist/Dev.app", accessory: true),
            app("com.noname", "", "/Applications/Nameless.app", accessory: true),
            app("com.own", "Eave", "/Applications/Eave.app", accessory: true),
        ], kept: [], ownBundleIdentifier: "com.own")
        #expect(list.menuBarApps.map(\.bundleIdentifier) == ["com.clash", "com.tool"])
        #expect(list.otherApps.map(\.bundleIdentifier) == ["com.wechat"])
    }

    @Test("kept apps stay listed when they are not running, and each group is sorted by name")
    func keptAndSorted() {
        let list = MenuBarAppList.make(from: [
            app("com.b", "beta", "/Applications/B.app", accessory: true),
            app("com.a", "Alpha", "/Applications/A.app", accessory: true),
            app("com.gone", "Gone", "/Applications/Gone.app", accessory: true, running: false),
            app("com.unkept", "Unkept", "/Applications/Unkept.app", accessory: true, running: false),
        ], kept: ["com.gone"], ownBundleIdentifier: "com.own")
        #expect(list.menuBarApps.map(\.bundleIdentifier) == ["com.a", "com.b", "com.gone"])
    }

    @Test("macOS's own icons that would be tucked away are offered while their owner runs, or once kept")
    func systemIcons() {
        let inputMenu = app(
            "com.apple.TextInputMenuAgent", "TextInputMenuAgent",
            "/System/Library/CoreServices/TextInputMenuAgent.app", accessory: true
        )
        let running = MenuBarAppList.make(from: [
            inputMenu,
            app("com.apple.AirPlayUIAgent", "AirPlay Receiver", "/System/Library/CoreServices/AirPlayUIAgent.app", accessory: true),
        ], kept: [], ownBundleIdentifier: "com.own")
        #expect(running.systemIcons == [.inputMenu])
        #expect(running.menuBarApps.isEmpty)
        #expect(running.otherApps.isEmpty)

        let kept = MenuBarAppList.make(from: [], kept: ["com.apple.campo"], ownBundleIdentifier: "com.own")
        #expect(kept.systemIcons == [.search])
        #expect(MenuBarAppList.make(from: [], kept: [], ownBundleIdentifier: "com.own").systemIcons.isEmpty)
    }

    @Test("a kept app's helpers running from inside its bundle are allowed with it")
    func helpersOfKeptApps() {
        let running = [
            MenuBarRunningApp(bundleIdentifier: "com.lark", bundlePath: "/Applications/Lark.app"),
            MenuBarRunningApp(
                bundleIdentifier: "com.lark.helper",
                bundlePath: "/Applications/Lark.app/Contents/Frameworks/Lark Framework.framework/Versions/1/Helpers/Lark Helper.app"
            ),
            MenuBarRunningApp(
                bundleIdentifier: "com.lark.helper",
                bundlePath: "/Applications/Lark.app/Contents/Frameworks/Lark Framework.framework/Versions/1/Helpers/Lark Helper (GPU).app"
            ),
            MenuBarRunningApp(bundleIdentifier: "com.larkspur", bundlePath: "/Applications/Lark.app.backup/Larkspur.app"),
            MenuBarRunningApp(bundleIdentifier: "com.docker", bundlePath: "/Applications/Docker.app"),
            MenuBarRunningApp(bundleIdentifier: "com.docker.helper", bundlePath: "/Applications/Docker.app/Contents/MacOS/Docker Desktop.app"),
        ]
        #expect(MenuBarAllowList.make(kept: ["com.wechat", "com.lark"], running: running) == ["com.wechat", "com.lark", "com.lark.helper"])
        #expect(MenuBarAllowList.make(kept: ["com.wechat"], running: running) == ["com.wechat"])
        #expect(MenuBarAllowList.make(kept: ["com.lark", "com.lark.helper"], running: running) == ["com.lark", "com.lark.helper"])
    }
}
