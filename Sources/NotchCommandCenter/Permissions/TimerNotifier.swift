import AppKit
import NotchCommandCenterCore
@preconcurrency import UserNotifications

final class TimerNotifier {
    func notifyTimerCompleted() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            if granted {
                let content = UNMutableNotificationContent()
                content.title = ProductText.text(.timerCompleteTitle)
                content.body = ProductText.text(.timerCompleteBody)
                content.sound = .default
                let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
                center.add(request)
            } else {
                NSSound.beep()
            }
        }
    }
}
