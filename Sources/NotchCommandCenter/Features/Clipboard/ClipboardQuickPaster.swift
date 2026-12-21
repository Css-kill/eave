import AppKit
import ApplicationServices
import NotchCommandCenterCore

/// Pastes a pinned entry, or an item of the current group, into the app in front: puts it on the pasteboard,
/// presses Command-V, then gives the user their own clipboard back.
///
/// Pressing keys for the user needs the Accessibility permission. Without it
/// the entry is only copied, ready for the user to paste.
@MainActor
final class ClipboardQuickPaster {
    private let clipboard: ClipboardFeature
    private let restoreDelay: Duration
    private let isTrusted: () -> Bool
    private let frontmostApp: () -> String?
    private let requestTrust: (_ isFirstTime: Bool) -> Void
    private let sendPaste: () -> Void
    private let reportFailure: () -> Void
    private let reportStep: (ClipboardGroupStep) -> Void
    private let willPaste: () -> Void
    private var explainedApps: Set<String?> = []
    private var restoreTask: Task<Void, Never>?

    /// `restoreDelay` leaves slower apps time to read the pasteboard.
    /// `willPaste` runs before the pasteboard is touched.
    init(
        clipboard: ClipboardFeature,
        restoreDelay: Duration = .milliseconds(800),
        isTrusted: @escaping () -> Bool = { PermissionCenter.canControlFrontmostApp },
        frontmostApp: @escaping () -> String? = { NSWorkspace.shared.frontmostApplication?.bundleIdentifier },
        requestTrust: @escaping (_ isFirstTime: Bool) -> Void = { ClipboardQuickPaster.offerAccess(isFirstTime: $0) },
        sendPaste: @escaping () -> Void = { ClipboardQuickPaster.pressCommandV() },
        reportFailure: @escaping () -> Void = { NSSound.beep() },
        reportStep: @escaping (ClipboardGroupStep) -> Void = { _ in },
        willPaste: @escaping () -> Void = {}
    ) {
        self.clipboard = clipboard
        self.restoreDelay = restoreDelay
        self.isTrusted = isTrusted
        self.frontmostApp = frontmostApp
        self.requestTrust = requestTrust
        self.sendPaste = sendPaste
        self.reportFailure = reportFailure
        self.reportStep = reportStep
        self.willPaste = willPaste
    }

    /// Returns the pending restore of the user's clipboard, if there is one.
    @discardableResult
    func paste(slot: Int) -> Task<Void, Never>? {
        guard let entry = clipboard.history.entry(inPinSlot: slot) else { return nil }
        return paste(entry.content)
    }

    /// Pastes the current group's items one at a time, the next on each call
    /// and the first again after the last.
    @discardableResult
    func pasteGroup() -> Task<Void, Never>? {
        guard
            let group = clipboard.history.currentGroup,
            let item = clipboard.takeNextGroupItem(of: group)
        else { return nil }
        return paste(item.content, step: item.step)
    }

    private func paste(_ content: ClipboardContent, step: ClipboardGroupStep? = nil) -> Task<Void, Never>? {
        willPaste()

        let isTrusted = isTrusted()
        AppLog.clipboard.info("quick paste group=\(step != nil) trusted=\(isTrusted)")
        guard isTrusted else {
            guard clipboard.copy(content) else {
                reportFailure()
                return nil
            }
            if let step { reportStep(step) }
            requestTrust(explainedApps.insert(frontmostApp()).inserted)
            return nil
        }

        guard clipboard.copyTemporarily(content) else {
            reportFailure()
            return nil
        }
        if let step { reportStep(step) }
        sendPaste()

        restoreTask?.cancel()
        let task = Task { [clipboard, restoreDelay] in
            try? await Task.sleep(for: restoreDelay)
            // A later paste took over, and restores instead.
            guard !Task.isCancelled else { return }
            clipboard.restorePasteboard()
        }
        restoreTask = task
        return task
    }

    /// Set when the user prefers copying over giving Eave access.
    static let copyOnlyKey = "NotchCommandCenter.quickPasteCopyOnly"

    /// The first time in an app, says why nothing was pasted and offers to ask
    /// for that app. After that the system decides whether to ask again.
    private static func offerAccess(isFirstTime: Bool) {
        guard !UserDefaults.standard.bool(forKey: copyOnlyKey) else { return }
        let app = NSWorkspace.shared.frontmostApplication
        guard isFirstTime else {
            PermissionCenter.requestControl(ofBundleID: app?.bundleIdentifier)
            return
        }
        let alert = NSAlert()
        alert.messageText = L10n.text(.quickPasteNeedsAccessTitle)
        alert.informativeText = L10n.text(.quickPasteNeedsAccessMessage, app?.localizedName ?? "")
        alert.addButton(withTitle: L10n.text(.quickPasteCopyOnly))
        alert.addButton(withTitle: L10n.text(.quickPasteAllowThisApp))
        NSApp.activate()
        let response = alert.runModal()
        app?.activate()
        if response == .alertFirstButtonReturn {
            UserDefaults.standard.set(true, forKey: copyOnlyKey)
        } else {
            PermissionCenter.requestControl(ofBundleID: app?.bundleIdentifier)
        }
    }

    /// The flags are set outright, so the Option key still held from the
    /// shortcut does not turn this into Option-Command-V.
    private static func pressCommandV() {
        guard let keyCode = ShortcutKeyCatalog.keyCode(for: "V") else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: isDown)
            event?.flags = .maskCommand
            event?.post(tap: .cgSessionEventTap)
        }
    }
}
