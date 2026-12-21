import Foundation
import IOKit.ps
import NotchCommandCenterCore

final class PowerSourceObserver: @unchecked Sendable {
    private let post: @MainActor (TransientEvent) -> Void
    private var runLoopSource: CFRunLoopSource?
    private var lastSnapshot: Snapshot?
    private var didTriggerLowBattery = false
    private(set) var diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticPowerHUD), status: .ok, detail: ProductText.text(.diagnosticStarting))

    init(post: @escaping @MainActor (TransientEvent) -> Void) {
        self.post = post
    }

    func start() {
        guard runLoopSource == nil else { return }
        lastSnapshot = readSnapshot()
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let observer = Unmanaged<PowerSourceObserver>.fromOpaque(context).takeUnretainedValue()
            observer.handlePowerChanged()
        }, context)?.takeRetainedValue() else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticPowerHUD), status: .warning, detail: ProductText.text(.diagnosticPowerUnavailable))
            return
        }
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticPowerHUD), status: .ok, detail: ProductText.text(.diagnosticWorking))
    }

    func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        runLoopSource = nil
        lastSnapshot = nil
        didTriggerLowBattery = false
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticPowerHUD), status: .ok, detail: ProductText.text(.diagnosticTurnedOff))
    }

    private func handlePowerChanged() {
        guard let snapshot = readSnapshot() else { return }
        defer { lastSnapshot = snapshot }

        if snapshot.isCharging {
            didTriggerLowBattery = false
        }

        if let previous = lastSnapshot, previous.isCharging != snapshot.isCharging {
            let postEvent = post
            Task { @MainActor in
                postEvent(.power(isCharging: snapshot.isCharging, percentage: snapshot.percentage))
            }
        }

        if
            !snapshot.isCharging,
            let percentage = snapshot.percentage,
            percentage <= 0.10,
            !didTriggerLowBattery
        {
            didTriggerLowBattery = true
            let postEvent = post
            Task { @MainActor in
                postEvent(.batteryLow(percentage: percentage))
            }
        }
    }

    private func readSnapshot() -> Snapshot? {
        guard
            let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return nil
        }

        for source in list {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }

            let state = description[kIOPSPowerSourceStateKey as String] as? String
            let current = description[kIOPSCurrentCapacityKey as String] as? Double
            let max = description[kIOPSMaxCapacityKey as String] as? Double
            let percentage = current.flatMap { current in
                max.flatMap { max in max > 0 ? current / max : nil }
            }
            return Snapshot(isCharging: state == kIOPSACPowerValue, percentage: percentage)
        }
        return nil
    }

    private struct Snapshot: Equatable {
        var isCharging: Bool
        var percentage: Double?
    }
}
