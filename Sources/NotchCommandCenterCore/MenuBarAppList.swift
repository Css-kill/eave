import Foundation

/// An app that might have menu bar icons.
public struct MenuBarAppCandidate: Equatable, Identifiable, Sendable {
    public var id: String { bundleIdentifier }
    public var bundleIdentifier: String
    public var name: String
    /// Where the app's bundle is; nil when it cannot be found.
    public var bundlePath: String?
    /// Lives in the menu bar and not in the Dock.
    public var isAccessory: Bool
    public var isRunning: Bool

    public init(bundleIdentifier: String, name: String, bundlePath: String?, isAccessory: Bool, isRunning: Bool) {
        self.bundleIdentifier = bundleIdentifier
        self.name = name
        self.bundlePath = bundlePath
        self.isAccessory = isAccessory
        self.isRunning = isRunning
    }
}

/// An icon of macOS's own that is tucked away with the apps' icons, because
/// a system process outside Applications owns it. It stays shown once that
/// process is allowed by bundle identifier, as an app is.
public enum MenuBarSystemIcon: String, CaseIterable, Identifiable, Sendable {
    /// The input source menu.
    case inputMenu
    /// The magnifying glass.
    case search

    public var id: String { bundleIdentifier }

    public var bundleIdentifier: String {
        switch self {
        case .inputMenu: "com.apple.TextInputMenuAgent"
        case .search: "com.apple.campo"
        }
    }
}

/// What is worth offering on the menu bar page. macOS does not say which
/// apps own icons, so this keeps the ones a person installed: apps in
/// Applications, and not helpers inside another app. Of macOS's own icons
/// only the known ones that would be tucked away are offered; the clock,
/// Wi-Fi, battery and Control Center are kept anyway.
public struct MenuBarAppList: Equatable, Sendable {
    /// macOS's own icons that can be kept: the owner runs, or is kept already.
    public var systemIcons: [MenuBarSystemIcon]
    /// Apps that live in the menu bar only.
    public var menuBarApps: [MenuBarAppCandidate]
    /// Apps with windows that may also have an icon.
    public var otherApps: [MenuBarAppCandidate]

    public static func make(
        from candidates: [MenuBarAppCandidate], kept: [String], ownBundleIdentifier: String
    ) -> MenuBarAppList {
        var seen = Set<String>()
        let listed = candidates.filter { app in
            guard app.isRunning || kept.contains(app.bundleIdentifier),
                  app.bundleIdentifier != ownBundleIdentifier,
                  !app.name.trimmingCharacters(in: .whitespaces).isEmpty,
                  let path = app.bundlePath, isInstalled(path)
            else { return false }
            return seen.insert(app.bundleIdentifier).inserted
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let running = Set(candidates.filter(\.isRunning).map(\.bundleIdentifier))
        return MenuBarAppList(
            systemIcons: MenuBarSystemIcon.allCases.filter {
                running.contains($0.bundleIdentifier) || kept.contains($0.bundleIdentifier)
            },
            menuBarApps: listed.filter(\.isAccessory),
            otherApps: listed.filter { !$0.isAccessory }
        )
    }

    /// In /Applications, and not inside another app's bundle.
    static func isInstalled(_ path: String) -> Bool {
        guard path.hasPrefix("/Applications/") else { return false }
        let inner = path.dropFirst("/Applications/".count).dropLast(path.hasSuffix("/") ? 1 : 0)
        return inner.hasSuffix(".app") && !inner.dropLast(4).contains(".app/")
    }
}

/// A running app: who it is and where its bundle is.
public struct MenuBarRunningApp: Equatable, Sendable {
    public var bundleIdentifier: String
    public var bundlePath: String

    public init(bundleIdentifier: String, bundlePath: String) {
        self.bundleIdentifier = bundleIdentifier
        self.bundlePath = bundlePath
    }
}

public enum MenuBarAllowList {
    /// What to allow so the kept apps' icons stay: the apps themselves, then
    /// the helpers running from inside a kept app's bundle. Some apps' icons
    /// belong to such a helper, which has a bundle identifier of its own.
    public static func make(kept: [String], running: [MenuBarRunningApp]) -> [String] {
        var seen = Set<String>()
        let apps = kept.filter { seen.insert($0).inserted }
        let roots = running.filter { seen.contains($0.bundleIdentifier) }.map {
            $0.bundlePath.hasSuffix("/") ? $0.bundlePath : $0.bundlePath + "/"
        }
        let helpers = running
            .filter { app in roots.contains { app.bundlePath.hasPrefix($0) } }
            .map(\.bundleIdentifier)
            .sorted()
            .filter { seen.insert($0).inserted }
        return apps + helpers
    }
}
