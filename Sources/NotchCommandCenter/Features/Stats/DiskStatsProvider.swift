import Foundation
import IOKit
import NotchCommandCenterCore

final class DiskStatsProvider {
    private var previous: (read: UInt64, write: UInt64, timestamp: Date)?
    private(set) var diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticDiskStats), status: .ok, detail: ProductText.text(.diagnosticNotMeasured))

    func throughput(now: Date) -> (read: Double, write: Double) {
        let totals = readTotals()
        guard totals.found else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticDiskStats), status: .warning, detail: ProductText.text(.diagnosticDiskUnavailable))
            previous = nil
            return (0, 0)
        }

        defer { previous = (totals.read, totals.write, now) }
        guard let previous else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticDiskStats), status: .ok, detail: ProductText.text(.diagnosticWorking))
            return (0, 0)
        }

        let elapsed = max(0.1, now.timeIntervalSince(previous.timestamp))
        let readDelta = totals.read >= previous.read ? totals.read - previous.read : 0
        let writeDelta = totals.write >= previous.write ? totals.write - previous.write : 0
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticDiskStats), status: .ok, detail: ProductText.text(.diagnosticWorking))
        return (Double(readDelta) / elapsed, Double(writeDelta) / elapsed)
    }

    private func readTotals() -> (read: UInt64, write: UInt64, found: Bool) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iterator) == KERN_SUCCESS else {
            return (0, 0, false)
        }
        defer { IOObjectRelease(iterator) }

        var totalRead: UInt64 = 0
        var totalWrite: UInt64 = 0
        var found = false

        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            defer { IOObjectRelease(service) }

            guard
                let statistics = IORegistryEntryCreateCFProperty(
                    service,
                    "Statistics" as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue() as? [String: Any]
            else {
                continue
            }

            totalRead += uint64Value(statistics["Bytes (Read)"])
            totalWrite += uint64Value(statistics["Bytes (Write)"])
            found = true
        }

        return (totalRead, totalWrite, found)
    }

    private func uint64Value(_ value: Any?) -> UInt64 {
        if let value = value as? UInt64 {
            return value
        }
        if let value = value as? Int64 {
            return value > 0 ? UInt64(value) : 0
        }
        if let value = value as? NSNumber {
            return value.uint64Value
        }
        return 0
    }
}
