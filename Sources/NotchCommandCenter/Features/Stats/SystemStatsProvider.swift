import Foundation
import IOKit.ps
import NotchCommandCenterCore

final class SystemStatsProvider {
    private var previousCPUInfo: host_cpu_load_info_data_t?
    private var previousNetwork: (down: UInt64, up: UInt64, timestamp: Date)?
    private let diskProvider = DiskStatsProvider()
    private let gpuProvider = GPUStatsProvider()
    private let temperatureAdapter = SMCTemperatureAdapter()

    var diagnosticItems: [DiagnosticItem] {
        [
            diskProvider.diagnosticItem,
            gpuProvider.diagnosticItem,
            temperatureAdapter.diagnosticItem
        ]
    }

    func snapshot(now: Date = Date()) -> SystemStatsSnapshot {
        let cpuUsage = readCPUUsage()
        let memoryUsage = readMemoryUsage()
        let network = readNetworkThroughput(now: now)
        let battery = readBattery()
        let disk = diskProvider.throughput(now: now)
        let capacity = readDiskCapacity(now: now)

        return SystemStatsSnapshot(
            cpuUsage: cpuUsage,
            memoryUsage: memoryUsage,
            networkDownBytesPerSecond: network.down,
            networkUpBytesPerSecond: network.up,
            batteryPercentage: battery.percentage,
            isCharging: battery.isCharging,
            diskReadBytesPerSecond: disk.read,
            diskWriteBytesPerSecond: disk.write,
            gpuUsage: gpuProvider.usage(),
            cpuTemperature: temperatureAdapter.readTemperature(),
            diskTotalBytes: capacity?.total,
            diskFreeBytes: capacity?.free
        )
    }

    private var cachedDiskCapacity: (total: Double, free: Double, readAt: Date)?

    /// Startup volume size and free space. Free space counts purgeable
    /// storage the way Finder does. Re-read at most every 30 seconds.
    private func readDiskCapacity(now: Date) -> (total: Double, free: Double)? {
        if let cachedDiskCapacity, now.timeIntervalSince(cachedDiskCapacity.readAt) < 30 {
            return (cachedDiskCapacity.total, cachedDiskCapacity.free)
        }
        let url = URL(fileURLWithPath: "/")
        guard
            let values = try? url.resourceValues(forKeys: [
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey
            ]),
            let total = values.volumeTotalCapacity,
            let free = values.volumeAvailableCapacityForImportantUsage
        else { return nil }
        cachedDiskCapacity = (Double(total), Double(free), now)
        return (Double(total), Double(free))
    }

    private func readCPUUsage() -> Double {
        guard let current = readCPUInfo() else { return 0 }
        defer { previousCPUInfo = current }
        guard let previousCPUInfo else { return 0 }

        let previousTicks = ticks(from: previousCPUInfo)
        let currentTicks = ticks(from: current)
        let deltas = zip(previousTicks, currentTicks).map { previous, current in
            current > previous ? current - previous : 0
        }

        let idle = Double(deltas[Int(CPU_STATE_IDLE)])
        let total = Double(deltas.reduce(0, +))
        guard total > 0 else { return 0 }
        return (total - idle) / total
    }

    private func readCPUInfo() -> host_cpu_load_info_data_t? {
        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, rebound, &count)
            }
        }
        return result == KERN_SUCCESS ? info : nil
    }

    private func ticks(from info: host_cpu_load_info_data_t) -> [UInt32] {
        [
            info.cpu_ticks.0,
            info.cpu_ticks.1,
            info.cpu_ticks.2,
            info.cpu_ticks.3
        ]
    }

    private func readMemoryUsage() -> Double {
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)

        var info = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS, ProcessInfo.processInfo.physicalMemory > 0 else { return 0 }

        let usedPages = UInt64(info.active_count + info.inactive_count + info.wire_count)
        let usedBytes = usedPages * UInt64(pageSize)
        return Double(usedBytes) / Double(ProcessInfo.processInfo.physicalMemory)
    }

    private func readNetworkThroughput(now: Date) -> (down: Double, up: Double) {
        let totals = readNetworkTotals()
        defer { previousNetwork = (totals.down, totals.up, now) }
        guard let previousNetwork else { return (0, 0) }

        let elapsed = max(0.1, now.timeIntervalSince(previousNetwork.timestamp))
        let down = totals.down >= previousNetwork.down ? totals.down - previousNetwork.down : 0
        let up = totals.up >= previousNetwork.up ? totals.up - previousNetwork.up : 0
        return (Double(down) / elapsed, Double(up) / elapsed)
    }

    private func readNetworkTotals() -> (down: UInt64, up: UInt64) {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0, let firstInterface = interfaces else {
            return (0, 0)
        }
        defer { freeifaddrs(interfaces) }

        var down: UInt64 = 0
        var up: UInt64 = 0
        var pointer: UnsafeMutablePointer<ifaddrs>? = firstInterface
        while pointer != nil {
            guard
                let interface = pointer?.pointee,
                let address = interface.ifa_addr,
                address.pointee.sa_family == UInt8(AF_LINK),
                let data = interface.ifa_data
            else {
                pointer = pointer?.pointee.ifa_next
                continue
            }

            let name = String(cString: interface.ifa_name)
            if !name.hasPrefix("lo") {
                let networkData = data.assumingMemoryBound(to: if_data.self).pointee
                down += UInt64(networkData.ifi_ibytes)
                up += UInt64(networkData.ifi_obytes)
            }
            pointer = interface.ifa_next
        }
        return (down, up)
    }

    private func readBattery() -> (percentage: Double?, isCharging: Bool) {
        guard
            let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return (nil, false)
        }

        for source in sources {
            guard
                let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                let currentCapacity = description[kIOPSCurrentCapacityKey as String] as? Double,
                let maxCapacity = description[kIOPSMaxCapacityKey as String] as? Double,
                maxCapacity > 0
            else {
                continue
            }

            let state = description[kIOPSPowerSourceStateKey as String] as? String
            return (currentCapacity / maxCapacity, state == kIOPSACPowerValue)
        }

        return (nil, false)
    }
}
