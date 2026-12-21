import AppKit

@MainActor
final class WorkspaceEventObserver {
    private var cancelObservers: [() -> Void] = []

    init(onEvent: @MainActor @escaping (NotchEventBridge) -> Void) {
        let center = NSWorkspace.shared.notificationCenter

        observe(center, NSWorkspace.screensDidSleepNotification) {
            onEvent(.screenLocked)
        }
        observe(center, NSWorkspace.screensDidWakeNotification) {
            onEvent(.screenUnlocked)
        }
        observe(center, NSWorkspace.sessionDidResignActiveNotification) {
            onEvent(.screenLocked)
        }
        observe(center, NSWorkspace.sessionDidBecomeActiveNotification) {
            onEvent(.screenUnlocked)
        }
        observe(center, NSWorkspace.activeSpaceDidChangeNotification) {
            onEvent(.activeSpaceChanged)
        }
        observe(center, NSWorkspace.didActivateApplicationNotification) {
            onEvent(.activeApplicationChanged)
        }
        observeApplication(center, NSWorkspace.didLaunchApplicationNotification) { bundleIdentifier in
            onEvent(.applicationLaunched(bundleIdentifier: bundleIdentifier))
        }
        observeApplication(center, NSWorkspace.didTerminateApplicationNotification) { bundleIdentifier in
            onEvent(.applicationTerminated(bundleIdentifier: bundleIdentifier))
        }

        let distributedCenter = DistributedNotificationCenter.default()
        observe(distributedCenter, Notification.Name("com.apple.screenIsLocked")) {
            onEvent(.screenLocked)
        }
        observe(distributedCenter, Notification.Name("com.apple.screenIsUnlocked")) {
            onEvent(.screenUnlocked)
        }
    }

    func stop() {
        cancelObservers.forEach { $0() }
        cancelObservers.removeAll()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, handler: @MainActor @escaping () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            Task { @MainActor in
                handler()
            }
        }
        cancelObservers.append { center.removeObserver(token) }
    }

    private func observeApplication(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        handler: @MainActor @escaping (String?) -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { notification in
            let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Task { @MainActor in
                handler(application?.bundleIdentifier)
            }
        }
        cancelObservers.append { center.removeObserver(token) }
    }
}

enum NotchEventBridge {
    case screenLocked
    case screenUnlocked
    case displayChanged
    case activeSpaceChanged
    case activeApplicationChanged
    case applicationLaunched(bundleIdentifier: String?)
    case applicationTerminated(bundleIdentifier: String?)
}
