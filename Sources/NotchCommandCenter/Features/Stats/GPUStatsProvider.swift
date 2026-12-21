import Foundation
import IOKit
import NotchCommandCenterCore

final class GPUStatsProvider {
    private(set) var diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticGPUStats), status: .ok, detail: ProductText.text(.diagnosticNotMeasured))

    func usage() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticGPUStats), status: .warning, detail: ProductText.text(.diagnosticGPUUnavailable))
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var samples: [Double] = []
        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            defer { IOObjectRelease(service) }

            guard
                let stats = IORegistryEntryCreateCFProperty(
                    service,
                    "PerformanceStatistics" as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue() as? [String: Any]
            else {
                continue
            }

            if let value = utilizationValue(in: stats) {
                samples.append(value)
            }
        }

        guard let usage = samples.max() else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticGPUStats), status: .warning, detail: ProductText.text(.diagnosticGPUUnavailable))
            return nil
        }

        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticGPUStats), status: .ok, detail: ProductText.text(.diagnosticWorking))
        return min(1, max(0, usage))
    }

    private func utilizationValue(in dictionary: [String: Any]) -> Double? {
        let preferredKeys = [
            "Device Utilization %",
            "GPU Core Utilization",
            "Renderer Utilization %",
            "Tiler Utilization %"
        ]

        for key in preferredKeys {
            if let value = doubleValue(dictionary[key]) {
                return normalize(value)
            }
        }

        for (key, value) in dictionary where key.localizedCaseInsensitiveContains("utilization") {
            if let value = doubleValue(value) {
                return normalize(value)
            }
        }

        return nil
    }

    private func normalize(_ value: Double) -> Double {
        value > 1 ? value / 100 : value
    }

    private func doubleValue(_ value: Any?) -> Double? {
        if let value = value as? Double {
            return value
        }
        if let value = value as? NSNumber {
            return value.doubleValue
        }
        if let value = value as? String {
            return Double(value)
        }
        return nil
    }
}
