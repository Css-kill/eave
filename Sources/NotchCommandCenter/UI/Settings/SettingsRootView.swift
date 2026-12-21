import AppKit
import NotchCommandCenterCore
import SwiftUI

/// The pages of Settings, each short enough to take in at a glance.
enum SettingsTab: CaseIterable {
    case general, notch, modules, media, clipboard, menuBar, diagnostics

    var title: String {
        switch self {
        case .general: L10n.text(.tabGeneral)
        case .notch: L10n.text(.sectionNotch)
        case .modules: L10n.text(.sectionModules)
        case .media: L10n.text(.featureMedia)
        case .clipboard: L10n.text(.sectionClipboard)
        case .menuBar: L10n.text(.tabMenuBar)
        case .diagnostics: L10n.text(.tabDiagnostics)
        }
    }
}

struct SettingsRootView: View {
    let model: AppModel
    @State private var tab: SettingsTab

    init(model: AppModel, tab: SettingsTab = .general) {
        self.model = model
        _tab = State(initialValue: tab)
    }

    var body: some View {
        TabView(selection: $tab) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                page(tab)
                    .tabItem { Text(tab.title) }
                    .tag(tab)
            }
        }
        .padding(20)
        .frame(width: 560, height: 600)
    }

    @ViewBuilder
    private func page(_ tab: SettingsTab) -> some View {
        switch tab {
        case .general: generalSettings
        case .notch: notchSettings
        case .modules: moduleSettings
        case .media: mediaSettings
        case .clipboard: clipboardSettings
        case .menuBar: MenuBarSettingsPage(model: model)
        case .diagnostics: diagnosticsSettings
        }
    }

    private var generalSettings: some View {
        Form {
            Section(L10n.text(.sectionApplication)) {
                Picker(L10n.text(.settingLanguage), selection: Binding(
                    get: { model.settings.languagePreference },
                    set: { value in model.updateSettings { $0.languagePreference = value } }
                )) {
                    ForEach(LanguagePreference.allCases) { preference in
                        Text(preference.displayName).tag(preference)
                    }
                }
                Toggle(L10n.text(.settingLaunchAtLogin), isOn: Binding(
                    get: { model.settings.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                Toggle(L10n.text(.settingShowDockIcon), isOn: Binding(
                    get: { model.settings.showDockIcon },
                    set: { value in model.updateSettings { $0.showDockIcon = value } }
                ))
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(L10n.text(.settingShowMenuBarIcon), isOn: Binding(
                        get: { model.settings.showMenuBarIcon },
                        set: { value in model.updateSettings { $0.showMenuBarIcon = value } }
                    ))
                    if !model.settings.showMenuBarIcon {
                        Text(L10n.text(.settingMenuBarIconHiddenDetail))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if model.isMenuBarIconBlocked {
                        Text(L10n.text(.settingMenuBarIconBlockedDetail))
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Button(L10n.text(.openMenuBarSettings), action: SystemSettingsLink.menuBar.open)
                            .controlSize(.small)
                    }
                }
                Button(L10n.text(.quitApp), role: .destructive) {
                    NSApp.terminate(nil)
                }
            }

            Section(L10n.text(.sectionPermissions)) {
                PermissionStatusRow(
                    title: L10n.text(.permissionAccessibility),
                    value: PermissionCenter.accessibilityStatus.displayName,
                    systemImage: PermissionCenter.accessibilityStatus.systemImage
                )
                .help(L10n.text(.clipboardAllowDirectPasteDetail))
                PermissionStatusRow(
                    title: L10n.text(.permissionCalendar),
                    value: PermissionCenter.calendarStatus.displayName,
                    systemImage: PermissionCenter.calendarStatus.systemImage
                )
                PermissionStatusRow(
                    title: L10n.text(.permissionAutomation),
                    value: L10n.text(.permissionRequestedOnMediaUse),
                    systemImage: "music.note"
                )
                PermissionStatusRow(
                    title: L10n.text(.permissionLocation),
                    value: PermissionCenter.locationStatus.displayName,
                    systemImage: PermissionCenter.locationStatus.systemImage
                )
            }
        }
        .formStyle(.grouped)
    }

    private var notchSettings: some View {
        Form {
            Section(L10n.text(.sectionNotch)) {
                Picker(L10n.text(.settingDisplay), selection: Binding(
                    get: { model.settings.displayPolicy },
                    set: { value in model.updateSettings { $0.displayPolicy = value } }
                )) {
                    ForEach(DisplayPolicy.allCases) { policy in
                        Text(policy.displayName).tag(policy)
                    }
                }

                sliderRow(L10n.text(.settingWingWidth), keyPath: \.wingWidth, range: NotchDimensions.wingWidthRange)
                sliderRow(L10n.text(.settingExpandedWidth), keyPath: \.expandedWidth, range: NotchDimensions.expandedWidthRange)
                sliderRow(L10n.text(.settingExpandedHeight), keyPath: \.expandedHeight, range: NotchDimensions.expandedHeightRange)
                sliderRow(L10n.text(.settingTopOffset), keyPath: \.topOffset, range: NotchDimensions.topOffsetRange)
            }

            Section(L10n.text(.sectionBehavior)) {
                HStack {
                    Text(L10n.text(.settingHoverOpen))
                    Slider(value: Binding(
                        get: { model.settings.hoverOpenDelay },
                        set: { value in model.updateSettings { $0.hoverOpenDelay = value } }
                    ), in: 0...0.5)
                    Text(String(format: "%.2fs", model.settings.hoverOpenDelay))
                        .monospacedDigit()
                        .frame(width: 58, alignment: .trailing)
                }

                HStack {
                    Text(L10n.text(.settingHoverClose))
                    Slider(value: Binding(
                        get: { model.settings.hoverCloseDelay },
                        set: { value in model.updateSettings { $0.hoverCloseDelay = value } }
                    ), in: 0.05...0.8)
                    Text(String(format: "%.2fs", model.settings.hoverCloseDelay))
                        .monospacedDigit()
                        .frame(width: 58, alignment: .trailing)
                }

                Toggle(L10n.text(.settingSwipeOpenClose), isOn: Binding(
                    get: { model.settings.gesturesEnabled },
                    set: { value in model.updateSettings { $0.gesturesEnabled = value } }
                ))
                LabeledContent(L10n.text(.settingShortcut)) {
                    ShortcutRecorderField(mapping: model.settings.shortcut, model: model) { mapping in
                        guard let mapping else { return }
                        model.updateSettings { $0.shortcut = mapping }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var moduleSettings: some View {
        Form {
            Section(L10n.text(.sectionModules)) {
                ForEach(FeatureID.configurableModules) { module in
                    Toggle(module.displayName, isOn: moduleBinding(module))
                }
            }

            Section(L10n.text(.sectionLiveActivities)) {
                Toggle(L10n.text(.settingMediaChanges), isOn: Binding(
                    get: { model.settings.hudMediaEnabled },
                    set: { value in model.updateSettings { $0.hudMediaEnabled = value } }
                ))
                Toggle(L10n.text(.settingVolume), isOn: Binding(
                    get: { model.settings.hudVolumeEnabled },
                    set: { value in model.updateSettings { $0.hudVolumeEnabled = value } }
                ))
                Toggle(L10n.text(.settingBrightness), isOn: Binding(
                    get: { model.settings.hudBrightnessEnabled },
                    set: { value in model.updateSettings { $0.hudBrightnessEnabled = value } }
                ))
                Toggle(L10n.text(.settingPower), isOn: Binding(
                    get: { model.settings.hudPowerEnabled },
                    set: { value in model.updateSettings { $0.hudPowerEnabled = value } }
                ))
                Toggle(L10n.text(.settingBluetooth), isOn: Binding(
                    get: { model.settings.hudBluetoothEnabled },
                    set: { value in model.updateSettings { $0.hudBluetoothEnabled = value } }
                ))
            }
        }
        .formStyle(.grouped)
    }

    private var mediaSettings: some View {
        Form {
            Section(L10n.text(.featureMedia)) {
                Toggle(L10n.text(.settingSwipeMediaControls), isOn: Binding(
                    get: { model.settings.mediaSwipeGesturesEnabled },
                    set: { value in model.updateSettings { $0.mediaSwipeGesturesEnabled = value } }
                ))
            }

            Section(L10n.text(.sectionLyrics)) {
                Toggle(isOn: Binding(
                    get: { model.settings.lyricsEnabled },
                    set: { value in model.updateSettings { $0.lyricsEnabled = value } }
                )) {
                    Text(L10n.text(.settingShowLyrics))
                    Text(L10n.text(.settingShowLyricsDetail))
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(L10n.text(.settingLyricsOffset))
                        Slider(value: Binding(
                            get: { model.settings.lyricsOffset },
                            set: { value in model.updateSettings { $0.lyricsOffset = (value * 10).rounded() / 10 } }
                        ), in: AppSettings.lyricsOffsetRange)
                        Text(String(format: "%+.1fs", model.settings.lyricsOffset))
                            .monospacedDigit()
                            .frame(width: 58, alignment: .trailing)
                    }
                    Text(L10n.text(.settingLyricsOffsetDetail))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .disabled(!model.settings.lyricsEnabled)
                Toggle(L10n.text(.settingMenuBarLyrics), isOn: Binding(
                    get: { model.settings.menuBarLyricsEnabled },
                    set: { value in model.updateSettings { $0.menuBarLyricsEnabled = value } }
                ))
                .disabled(!model.settings.lyricsEnabled)
            }
        }
        .formStyle(.grouped)
    }

    private var clipboardSettings: some View {
        Form {
            Section(L10n.text(.sectionClipboard)) {
                Toggle(L10n.text(.settingRecordTextHistory), isOn: Binding(
                    get: { model.settings.clipboardMonitoringEnabled },
                    set: { value in model.updateSettings { $0.clipboardMonitoringEnabled = value } }
                ))
                Toggle(L10n.text(.settingProtectSensitiveText), isOn: Binding(
                    get: { model.settings.protectSensitiveClipboardContent },
                    set: { value in model.updateSettings { $0.protectSensitiveClipboardContent = value } }
                ))
                .disabled(!model.settings.clipboardMonitoringEnabled)
                LabeledContent(L10n.text(.settingClipboardSidebarShortcut)) {
                    ShortcutRecorderField(
                        mapping: model.settings.clipboardSidebarShortcut,
                        allowsClearing: true,
                        model: model
                    ) { mapping in
                        model.updateSettings { $0.clipboardSidebarShortcut = mapping }
                    }
                }
                LabeledContent(L10n.text(.settingClipboardGroupShortcut)) {
                    ShortcutRecorderField(
                        mapping: model.settings.clipboardGroupShortcut,
                        allowsClearing: true,
                        model: model
                    ) { mapping in
                        model.updateSettings { $0.clipboardGroupShortcut = mapping }
                    }
                }
                Toggle(L10n.text(.settingClipboardSidebarAutoHide), isOn: Binding(
                    get: { model.settings.clipboardSidebarAutoHide },
                    set: { value in model.updateSettings { $0.clipboardSidebarAutoHide = value } }
                ))
                Picker(L10n.text(.settingClipboardSidebarEdge), selection: Binding(
                    get: { model.settings.clipboardSidebarEdge },
                    set: { value in model.updateSettings { $0.clipboardSidebarEdge = value } }
                )) {
                    ForEach(SidebarEdge.allCases) { edge in
                        Text(edge.displayName).tag(edge)
                    }
                }
                .pickerStyle(.segmented)
                Button(L10n.text(.clearHistory)) {
                    model.clipboard.clear()
                }
            }
        }
        .formStyle(.grouped)
    }

    private var diagnosticsSettings: some View {
        Form {
            Section(L10n.text(.tabDiagnostics)) {
                LabeledContent(L10n.text(.diagnosticsOverall), value: model.diagnostics.report.overallStatus.displayName)
                Button(L10n.text(.exportDiagnostics)) {
                    model.exportDiagnostics()
                }

                if model.diagnostics.report.items.isEmpty {
                    LabeledContent(L10n.text(.diagnosticWindow), value: L10n.text(.noDiagnosticsYet))
                } else {
                    ForEach(model.diagnostics.report.items) { item in
                        diagnosticRow(item)
                    }
                }
            }

            Section(L10n.text(.sectionUpdates)) {
                Button(L10n.text(.checkNow)) {
                    model.checkForUpdates()
                }
                LabeledContent(L10n.text(.status), value: model.updates.status.displayName)
                if case .available = model.updates.status {
                    Button(L10n.text(.downloadUpdate)) {
                        model.updates.downloadAvailable()
                    }
                }
                if model.updates.downloadStatus != .idle {
                    LabeledContent(L10n.text(.download), value: model.updates.downloadStatus.displayName)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func diagnosticRow(_ item: DiagnosticItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon(for: item.status))
                .foregroundStyle(color(for: item.status))
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 12, weight: .semibold))
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }

    private func sliderRow(_ title: String, keyPath: WritableKeyPath<NotchDimensions, Double>, range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title)
            Slider(value: dimensionsBinding(keyPath), in: range)
            Text("\(Int(model.settings.dimensions[keyPath: keyPath]))")
                .monospacedDigit()
                .frame(width: 44, alignment: .trailing)
        }
    }

    private func moduleBinding(_ module: FeatureID) -> Binding<Bool> {
        Binding(
            get: { model.settings.isEnabled(module) },
            set: { enabled in
                model.updateSettings { settings in
                    settings.setModule(module, enabled: enabled)
                }
            }
        )
    }

    private func dimensionsBinding(_ keyPath: WritableKeyPath<NotchDimensions, Double>) -> Binding<Double> {
        Binding(
            get: { model.settings.dimensions[keyPath: keyPath] },
            set: { value in
                model.updateSettings { settings in
                    settings.dimensions[keyPath: keyPath] = value
                }
            }
        )
    }

    private func icon(for status: DiagnosticStatus) -> String {
        switch status {
        case .ok:
            return "checkmark.circle.fill"
        case .warning:
            return "exclamationmark.triangle.fill"
        case .failed:
            return "xmark.octagon.fill"
        }
    }

    private func color(for status: DiagnosticStatus) -> Color {
        switch status {
        case .ok:
            return .mint
        case .warning:
            return .yellow
        case .failed:
            return .red
        }
    }
}
