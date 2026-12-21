import AppKit
import NotchCommandCenterCore
import SwiftUI

/// Which apps keep their menu bar icons while the rest are tucked away.
struct MenuBarSettingsPage: View {
    let model: AppModel

    var body: some View {
        Form {
            Section(L10n.text(.tabMenuBar)) {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(L10n.text(.settingMenuBarHiding), isOn: Binding(
                        get: { model.settings.menuBarHidingEnabled && model.menuBarHidingAvailable },
                        set: { value in model.updateSettings { $0.menuBarHidingEnabled = value } }
                    ))
                    .disabled(!model.menuBarHidingAvailable)
                    Text(L10n.text(model.menuBarHidingAvailable ? .settingMenuBarHidingDetail : .settingMenuBarHidingUnavailable))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                LabeledContent(L10n.text(.settingMenuBarRevealShortcut)) {
                    ShortcutRecorderField(
                        mapping: model.settings.menuBarRevealShortcut,
                        allowsClearing: true,
                        model: model
                    ) { mapping in
                        model.updateSettings { $0.menuBarRevealShortcut = mapping }
                    }
                }
                .disabled(!isOn)
                Text(L10n.text(.settingMenuBarHidingLimits))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if isOn {
                let list = appList
                Section {
                    Text(L10n.text(.settingMenuBarAlwaysShownDetail))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } header: {
                    Text(L10n.text(.sectionMenuBarAlwaysShown))
                }
                if !list.systemIcons.isEmpty {
                    Section(L10n.text(.sectionMenuBarSystemIcons)) {
                        ForEach(list.systemIcons) { systemIconRow($0) }
                    }
                }
                if !list.menuBarApps.isEmpty {
                    Section(L10n.text(.sectionMenuBarApps)) {
                        ForEach(list.menuBarApps) { appRow($0) }
                    }
                }
                if !list.otherApps.isEmpty {
                    Section(L10n.text(.sectionMenuBarOtherApps)) {
                        ForEach(list.otherApps) { appRow($0) }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var isOn: Bool {
        model.settings.menuBarHidingEnabled && model.menuBarHidingAvailable
    }

    private func appRow(_ app: MenuBarAppCandidate) -> some View {
        Toggle(isOn: Binding(
            get: { model.settings.menuBarAlwaysShown.contains(app.bundleIdentifier) },
            set: { keep in setAlwaysShown(app.bundleIdentifier, keep) }
        )) {
            HStack(spacing: 8) {
                Image(nsImage: Self.icon(for: app))
                    .resizable()
                    .frame(width: 18, height: 18)
                Text(app.name)
                if !app.isRunning {
                    Text(L10n.text(.menuBarAppNotRunning))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func systemIconRow(_ icon: MenuBarSystemIcon) -> some View {
        Toggle(isOn: Binding(
            get: { model.settings.menuBarAlwaysShown.contains(icon.bundleIdentifier) },
            set: { keep in setAlwaysShown(icon.bundleIdentifier, keep) }
        )) {
            HStack(spacing: 8) {
                Image(systemName: Self.symbol(for: icon))
                    .frame(width: 18, height: 18)
                Text(L10n.text(Self.title(for: icon)))
            }
        }
    }

    private static func symbol(for icon: MenuBarSystemIcon) -> String {
        switch icon {
        case .inputMenu: "keyboard"
        case .search: "magnifyingglass"
        }
    }

    private static func title(for icon: MenuBarSystemIcon) -> ProductTextKey {
        switch icon {
        case .inputMenu: .menuBarSystemIconInputMenu
        case .search: .menuBarSystemIconSearch
        }
    }

    private static func icon(for app: MenuBarAppCandidate) -> NSImage {
        guard let path = app.bundlePath else { return NSImage() }
        return NSWorkspace.shared.icon(forFile: path)
    }

    private func setAlwaysShown(_ bundleIdentifier: String, _ keep: Bool) {
        model.updateSettings { settings in
            settings.menuBarAlwaysShown.removeAll { $0 == bundleIdentifier }
            if keep { settings.menuBarAlwaysShown.append(bundleIdentifier) }
        }
    }

    /// Running apps, plus kept ones that are not running now.
    private var appList: MenuBarAppList {
        var candidates = NSWorkspace.shared.runningApplications.compactMap { app -> MenuBarAppCandidate? in
            guard app.activationPolicy != .prohibited, let bundleIdentifier = app.bundleIdentifier else { return nil }
            return MenuBarAppCandidate(
                bundleIdentifier: bundleIdentifier,
                name: app.localizedName ?? "",
                bundlePath: app.bundleURL?.path,
                isAccessory: app.activationPolicy == .accessory,
                isRunning: true
            )
        }
        let running = Set(candidates.map(\.bundleIdentifier))
        for bundleIdentifier in model.settings.menuBarAlwaysShown where !running.contains(bundleIdentifier) {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
            let info = url.flatMap { Bundle(url: $0)?.infoDictionary }
            candidates.append(MenuBarAppCandidate(
                bundleIdentifier: bundleIdentifier,
                name: url.map { FileManager.default.displayName(atPath: $0.path) } ?? bundleIdentifier,
                bundlePath: url?.path,
                isAccessory: (info?["LSUIElement"] as? Bool) ?? false,
                isRunning: false
            ))
        }
        return MenuBarAppList.make(
            from: candidates,
            kept: model.settings.menuBarAlwaysShown,
            ownBundleIdentifier: Bundle.main.bundleIdentifier ?? ""
        )
    }
}
