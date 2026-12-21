import AppKit
import ApplicationServices
import CoreLocation
import EventKit
import Foundation
import NotchCommandCenterCore

enum PermissionStatus: Sendable {
    case granted
    case notGranted

    var displayName: String {
        switch self {
        case .granted:
            return ProductText.text(.permissionGranted)
        case .notGranted:
            return ProductText.text(.permissionNotGranted)
        }
    }

    var systemImage: String {
        switch self {
        case .granted:
            return "checkmark.seal"
        case .notGranted:
            return "exclamationmark.triangle"
        }
    }
}

enum PermissionCenter {
    static var accessibilityStatus: PermissionStatus {
        AXIsProcessTrusted() ? .granted : .notGranted
    }

    /// Whether keys pressed for the user reach the app in front. Since macOS
    /// 27.3 access can be given for some apps only.
    @MainActor
    static var canControlFrontmostApp: Bool {
        guard AXIsProcessTrusted() else { return false }
        guard #available(macOS 27.3, *),
              let target = NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
              target != Bundle.main.bundleIdentifier
        else { return true }
        return AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionTargetBundleIdentifier: target] as CFDictionary)
    }

    /// Asks to control one app, the one being pasted into. Never asks for all
    /// of them: since macOS 27.3 that hands over photos, websites, typing and
    /// settings too, far more than pasting needs.
    static func requestControl(ofBundleID bundleID: String?) {
        guard #available(macOS 27.3, *) else {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            return
        }
        guard let bundleID else { return }
        let options: [CFString: Any] = [
            "AXTrustedCheckOptionPrompt" as CFString: true,
            kAXTrustedCheckOptionTargetBundleIdentifier: bundleID
        ]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static var calendarStatus: PermissionStatus {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .authorized, .fullAccess:
            return .granted
        case .notDetermined, .restricted, .denied, .writeOnly:
            return .notGranted
        @unknown default:
            return .notGranted
        }
    }

    static var locationStatus: PermissionStatus {
        let manager = CLLocationManager()
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return .granted
        case .notDetermined, .restricted, .denied:
            return .notGranted
        @unknown default:
            return .notGranted
        }
    }
}
