import AppKit
import Foundation
import NotchCommandCenterCore

enum UpdateInstallPromptPresenter {
    @MainActor
    static func show(downloadURL: URL, didOpen: Bool) {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = ProductText.text(.updateDownloaded)
        if didOpen {
            alert.informativeText = ProductText.text(.updateOpenedInstruction, downloadURL.lastPathComponent)
        } else {
            alert.informativeText = ProductText.text(.updateSavedInstruction, downloadURL.lastPathComponent)
        }
        alert.addButton(withTitle: ProductText.text(.okButton))
        alert.runModal()
    }
}
