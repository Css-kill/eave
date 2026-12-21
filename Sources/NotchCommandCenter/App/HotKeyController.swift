import Carbon
import Foundation
import NotchCommandCenterCore

enum HotKeyRegistrationStatus: Equatable {
    case registered
    case failed(String)
}

final class HotKeyController {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let callback: () -> Void
    private let identifier: UInt32

    /// `identifier` must differ between controllers. A press goes to the
    /// handler installed last, which has to pass on any that is not its own.
    init(identifier: UInt32 = 1, callback: @escaping () -> Void) {
        self.identifier = identifier
        self.callback = callback
    }

    func register(shortcut: ShortcutMapping) -> HotKeyRegistrationStatus {
        unregister()

        guard let descriptor = hotKeyDescriptor(for: shortcut) else {
            return .failed("\(shortcut.displayName) is not supported")
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        let handlerStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, eventRef, userData in
                guard let eventRef, let userData else { return OSStatus(eventNotHandledErr) }

                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )

                let controller = Unmanaged<HotKeyController>.fromOpaque(userData).takeUnretainedValue()
                guard status == noErr, hotKeyID.id == controller.identifier else {
                    return OSStatus(eventNotHandledErr)
                }
                controller.callback()
                return noErr
            },
            1,
            &eventType,
            userData,
            &handlerRef
        )
        guard handlerStatus == noErr else {
            return .failed("Handler registration failed (\(handlerStatus))")
        }

        let hotKeyID = EventHotKeyID(signature: fourCharacterCode("NHB1"), id: identifier)
        let hotKeyStatus = RegisterEventHotKey(
            descriptor.keyCode,
            descriptor.modifierFlags,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )
        guard hotKeyStatus == noErr else {
            unregister()
            return .failed("\(shortcut.displayName) registration failed (\(hotKeyStatus))")
        }
        return .registered
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
    }

    deinit {
        unregister()
    }

    private func fourCharacterCode(_ string: String) -> OSType {
        string.utf8.reduce(0) { result, character in
            (result << 8) + OSType(character)
        }
    }

    private func hotKeyDescriptor(for shortcut: ShortcutMapping) -> (keyCode: UInt32, modifierFlags: UInt32)? {
        guard let keyCode = keyCode(for: shortcut.keyEquivalent) else { return nil }
        let modifierFlags = shortcut.modifiers.reduce(UInt32(0)) { result, modifier in
            result | carbonFlag(for: modifier)
        }
        guard modifierFlags != 0 else { return nil }
        return (keyCode, modifierFlags)
    }

    private func keyCode(for keyEquivalent: String) -> UInt32? {
        ShortcutKeyCatalog.keyCode(for: keyEquivalent)
    }

    private func carbonFlag(for modifier: ShortcutModifier) -> UInt32 {
        switch modifier {
        case .option:
            return UInt32(optionKey)
        case .control:
            return UInt32(controlKey)
        case .command:
            return UInt32(cmdKey)
        case .shift:
            return UInt32(shiftKey)
        }
    }
}
