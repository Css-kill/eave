import Carbon
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
@Suite("Global shortcuts", .serialized)
struct HotKeyControllerTests {
    private final class Presses { var ids: [UInt32] = [] }

    /// Delivers a hot key press inside this process, as the system would.
    private func press(_ id: UInt32) throws {
        var event: EventRef?
        try #require(CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event) == noErr)
        let press = try #require(event)
        defer { ReleaseEvent(press) }
        var hotKeyID = EventHotKeyID(signature: 0, id: id)
        SetEventParameter(
            press,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            MemoryLayout<EventHotKeyID>.size,
            &hotKeyID
        )
        SendEventToEventTarget(press, GetEventDispatcherTarget())
    }

    @Test("each shortcut reaches its own controller, in whatever order they were registered")
    func everyShortcutArrives() throws {
        let presses = Presses()
        let ids: [UInt32] = [9001, 9002, 9003]
        let controllers = ids.map { id in HotKeyController(identifier: id) { presses.ids.append(id) } }
        defer { controllers.forEach { $0.unregister() } }
        // Combinations nothing else uses.
        for (controller, key) in zip(controllers, ["7", "8", "9"]) {
            let shortcut = ShortcutMapping(keyEquivalent: key, displayName: key, modifiers: [.control, .option, .shift, .command])
            #expect(controller.register(shortcut: shortcut) == .registered)
        }
        for id in ids { try press(id) }
        #expect(presses.ids == ids)
    }
}
