import AppKit
import NotchCommandCenterCore
import SwiftUI

struct OnboardingView: View {
    let model: AppModel
    let onFinish: () -> Void
    @State private var step = 0
    @State private var permissionSnapshot = OnboardingPermissionSnapshot.current

    var body: some View {
        VStack(spacing: 18) {
            header

            Group {
                switch step {
                case 0:
                    welcomeStep
                case 1:
                    permissionsStep
                default:
                    modulesStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            footer
        }
        .padding(24)
        .frame(width: 480, height: 520)
        .onAppear(perform: refreshPermissionSnapshot)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshPermissionSnapshot()
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.topthird.inset.filled")
                    .font(.system(size: 18, weight: .semibold))
                Text(L10n.text(.appName))
                    .font(.system(size: 17, weight: .semibold))
            }
            Spacer()
            Text("\(step + 1) / 3")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }

    private var welcomeStep: some View {
        VStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.black)
                    .frame(width: 240, height: 58)
                Image(systemName: "rectangle.topthird.inset.filled")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white)
            }
            Text(L10n.text(.onboardingIntro))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
    }

    private var permissionsStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.text(.onboardingPermissionsTitle))
                    .font(.system(size: 18, weight: .semibold))
                Text(L10n.text(.onboardingPermissionsBody))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            permissionRow(
                title: L10n.text(.permissionCalendar),
                status: permissionSnapshot.calendar.displayName,
                symbol: permissionSnapshot.calendar.systemImage,
                isGranted: permissionSnapshot.calendar == .granted,
                description: L10n.text(.onboardingCalendarDescription)
            ) {
                openPermissionSettings(SystemSettingsLink.calendarPrivacy.open)
            }
            permissionRow(
                title: L10n.text(.permissionAutomation),
                status: L10n.text(.permissionRequestedOnMediaUse),
                symbol: "music.note",
                isGranted: false,
                description: L10n.text(.onboardingAutomationDescription)
            ) {
                SystemSettingsLink.automationPrivacy.open()
            }
            permissionRow(
                title: L10n.text(.permissionLocation),
                status: permissionSnapshot.location.displayName,
                symbol: permissionSnapshot.location.systemImage,
                isGranted: permissionSnapshot.location == .granted,
                description: L10n.text(.onboardingLocationDescription)
            ) {
                openPermissionSettings(SystemSettingsLink.locationPrivacy.open)
            }
            Text(L10n.text(.onboardingPermissionsSkipNote))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var modulesStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.text(.sectionModules))
                .font(.system(size: 18, weight: .semibold))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                ForEach(FeatureID.configurableModules) { module in
                    OnboardingModuleTile(
                        module: module,
                        symbol: moduleSymbol(for: module),
                        isEnabled: model.settings.isEnabled(module)
                    ) {
                        model.updateSettings { settings in
                            settings.setModule(module, enabled: !settings.isEnabled(module))
                        }
                    }
                }
            }
        }
        .frame(maxWidth: 390, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 18)
    }

    private var footer: some View {
        HStack {
            Button(L10n.text(.skip)) {
                finish()
            }
            Spacer()
            if step > 0 {
                Button(L10n.text(.back)) { step -= 1 }
            }
            Button(step == 2 ? L10n.text(.finish) : L10n.text(.next)) {
                if step == 2 {
                    finish()
                } else {
                    step += 1
                }
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    private func permissionRow(
        title: String,
        status: String,
        symbol: String,
        isGranted: Bool,
        description: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .frame(width: 24)
                .foregroundStyle(isGranted ? .green : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(isGranted ? L10n.text(.permissionGranted) : L10n.text(.grant), action: action)
                .disabled(isGranted)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.quaternary.opacity(0.45)))
    }

    private func openPermissionSettings(_ action: () -> Void) {
        action()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            refreshPermissionSnapshot()
        }
    }

    private func refreshPermissionSnapshot() {
        permissionSnapshot = .current
    }

    private func moduleSymbol(for module: FeatureID) -> String {
        switch module {
        case .media:
            return "music.note"
        case .stats:
            return "cpu"
        case .today:
            return "calendar.day.timeline.left"
        case .timer:
            return "timer"
        case .clipboard:
            return "doc.on.clipboard"
        case .fileShelf:
            return "folder"
        case .colorPicker:
            return "eyedropper"
        }
    }

    private func finish() {
        model.completeOnboarding()
        onFinish()
    }
}

private struct OnboardingPermissionSnapshot: Equatable {
    var calendar: PermissionStatus
    var location: PermissionStatus

    static var current: OnboardingPermissionSnapshot {
        OnboardingPermissionSnapshot(
            calendar: PermissionCenter.calendarStatus,
            location: PermissionCenter.locationStatus
        )
    }
}

private struct OnboardingModuleTile: View {
    let module: FeatureID
    let symbol: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 30, height: 30)
                    .foregroundStyle(isEnabled ? .white : .secondary)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isEnabled ? Color.accentColor : Color.secondary.opacity(0.12))
                    }

                Text(module.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 4)

                Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isEnabled ? Color.accentColor : Color.secondary.opacity(0.45))
            }
            .padding(.horizontal, 12)
            .frame(height: 54)
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isEnabled ? Color.accentColor.opacity(0.10) : Color.secondary.opacity(0.07))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isEnabled ? Color.accentColor.opacity(0.35) : Color.secondary.opacity(0.12), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(module.displayName))
        .accessibilityValue(Text(isEnabled ? L10n.text(.permissionGranted) : L10n.text(.permissionNotGranted)))
    }
}
