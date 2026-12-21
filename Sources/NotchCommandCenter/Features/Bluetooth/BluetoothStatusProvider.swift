import Foundation
import NotchCommandCenterCore

struct BluetoothStatus: Equatable {
    var isAvailable: Bool
    var summary: String
    var connectedDeviceCount: Int

    static var unknown: BluetoothStatus {
        BluetoothStatus(isAvailable: false, summary: ProductText.text(.bluetoothUnknown), connectedDeviceCount: 0)
    }
}

final class BluetoothStatusProvider: @unchecked Sendable {
    func currentStatus() -> BluetoothStatus {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return BluetoothStatus(isAvailable: false, summary: ProductText.text(.bluetoothUnavailable), connectedDeviceCount: 0)
        }

        guard process.terminationStatus == 0 else {
            return BluetoothStatus(isAvailable: false, summary: ProductText.text(.bluetoothUnavailable), connectedDeviceCount: 0)
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let count = Self.connectedDeviceCount(from: data)
        return BluetoothStatus(
            isAvailable: true,
            summary: count == 1
                ? ProductText.text(.bluetoothConnectedDeviceSingular)
                : ProductText.text(.bluetoothConnectedDevicePlural, count),
            connectedDeviceCount: count
        )
    }

    /// Counts connected devices in `system_profiler SPBluetoothDataType -json`
    /// output. Current macOS lists them under `device_connected` as an array
    /// of `{name: properties}`; older releases flagged each device with
    /// `"device_connected": "attrib_Yes"`.
    static func connectedDeviceCount(from data: Data) -> Int {
        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            JSONSerialization.isValidJSONObject(object)
        else {
            return 0
        }
        return countConnectedDevices(in: object)
    }

    private static func countConnectedDevices(in object: Any) -> Int {
        if let dictionary = object as? [String: Any] {
            if let connected = dictionary["device_connected"] as? [Any] {
                return connected.count
            }
            let current = (dictionary["device_connected"] as? String) == "attrib_Yes" ? 1 : 0
            return current + dictionary.values.reduce(0) { total, value in
                total + countConnectedDevices(in: value)
            }
        }

        if let array = object as? [Any] {
            return array.reduce(0) { total, value in
                total + Self.countConnectedDevices(in: value)
            }
        }

        return 0
    }
}
