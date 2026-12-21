import AppKit
import NotchCommandCenterCore
import SwiftUI

/// Click, then press a key combination to set a shortcut. Esc cancels;
/// Delete clears it when clearing is allowed.
struct ShortcutRecorderField: View {
    let mapping: ShortcutMapping?
    var allowsClearing = false
    let model: AppModel
    let onChange: (ShortcutMapping?) -> Void

    @State private var isRecording = false
    @State private var monitor: Any?
    @State private var rejected = false

    var body: some View {
        HStack(spacing: 6) {
            Button {
                isRecording ? stopRecording() : startRecording()
            } label: {
                Text(label)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(isRecording ? Color.accentColor : (mapping == nil ? .secondary : .primary))
                    .frame(minWidth: 110)
                    .padding(.vertical, 3)
            }
            .buttonStyle(.bordered)
            .help(L10n.text(.shortcutRecorderHelp))

            if allowsClearing, mapping != nil, !isRecording {
                Button {
                    onChange(nil)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L10n.text(.shortcutClear))
            }
        }
        .onDisappear(perform: stopRecording)
    }

    private var label: String {
        if isRecording {
            return rejected ? L10n.text(.shortcutNeedsModifier) : L10n.text(.shortcutPressKeys)
        }
        return mapping?.symbolDisplay ?? L10n.text(.shortcutNone)
    }

    private func startRecording() {
        rejected = false
        isRecording = true
        model.setRecordingShortcut(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        if isRecording {
            isRecording = false
            model.setRecordingShortcut(false)
        }
    }

    private func handle(_ event: NSEvent) {
        switch event.keyCode {
        case 53: // Esc
            stopRecording()
            return
        case 51, 117: // Delete, Forward Delete
            if allowsClearing {
                onChange(nil)
                stopRecording()
            }
            return
        default:
            break
        }

        var modifiers = Set<ShortcutModifier>()
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command) { modifiers.insert(.command) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.shift) { modifiers.insert(.shift) }

        guard
            let keyName = ShortcutKeyCatalog.keyName(for: event.keyCode),
            let recorded = ShortcutMapping.recorded(keyName: keyName, modifiers: modifiers)
        else {
            rejected = true
            NSSound.beep()
            return
        }

        onChange(recorded)
        stopRecording()
    }
}
