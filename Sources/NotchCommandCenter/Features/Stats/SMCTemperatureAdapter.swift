import Foundation
import IOKit
import NotchCommandCenterCore

final class SMCTemperatureAdapter {
    private var connection: io_connect_t = 0
    private(set) var diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticCPUTemperature), status: .ok, detail: ProductText.text(.diagnosticNotMeasured))

    deinit {
        if connection != 0 {
            IOServiceClose(connection)
        }
    }

    /// This Mac's CPU sensors, found once by listing its SMC keys.
    private var cpuSensors: [Sensor]?

    private struct Sensor {
        var code: UInt32
        var size: UInt32
        var type: String
    }

    func readTemperature() -> Double? {
        guard ensureConnected() else {
            return unavailable()
        }

        let sensors = cpuSensors ?? discoverCPUSensors()
        cpuSensors = sensors

        let readings = sensors.compactMap { sensor -> Double? in
            guard let bytes = readBytes(sensor.code, size: sensor.size) else { return nil }
            let value = sensor.type == "flt "
                ? SMCCodec.temperature(fromFloatBytes: bytes)
                : SMCCodec.temperature(fromSP78Bytes: bytes)
            guard let value, value.isFinite, value > 0, value < 130 else { return nil }
            return value
        }
        guard !readings.isEmpty else {
            return unavailable()
        }

        let temperature = readings.reduce(0, +) / Double(readings.count)
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticCPUTemperature), status: .ok, detail: ProductText.text(.diagnosticTemperatureValue, Int(temperature.rounded())))
        return temperature
    }

    private func unavailable() -> Double? {
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticCPUTemperature), status: .warning, detail: ProductText.text(.diagnosticTemperatureUnavailable))
        return nil
    }

    /// Lists every SMC key and keeps the CPU die sensors in a format this
    /// adapter can decode.
    private func discoverCPUSensors() -> [Sensor] {
        guard
            let countInfo = readKeyInfo(SMCCodec.fourCharCode("#KEY") ?? 0),
            let countBytes = readBytes(SMCCodec.fourCharCode("#KEY") ?? 0, size: countInfo.dataSize),
            countBytes.count >= 4
        else {
            return []
        }

        let count = countBytes.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        var temperatureKeys: [String: Sensor] = [:]
        for index in 0..<count {
            var input = SMCParamStruct()
            input.data8 = SMCCommand.readIndex.rawValue
            input.data32 = index
            var output = SMCParamStruct()
            guard call(input: &input, output: &output) else { continue }

            let name = SMCCodec.keyString(output.key)
            guard name.hasPrefix("T"), let info = readKeyInfo(output.key) else { continue }
            let type = SMCCodec.keyString(info.dataType)
            guard type == "flt " || type == "sp78" else { continue }
            temperatureKeys[name] = Sensor(code: output.key, size: info.dataSize, type: type)
        }

        return SMCCodec.cpuTemperatureKeys(from: temperatureKeys.keys.sorted()).compactMap { temperatureKeys[$0] }
    }

    private func ensureConnected() -> Bool {
        if connection != 0 { return true }

        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }

        var newConnection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &newConnection) == KERN_SUCCESS else {
            return false
        }

        connection = newConnection
        return true
    }

    private func readKeyInfo(_ code: UInt32) -> SMCKeyInfoData? {
        var input = SMCParamStruct()
        var output = SMCParamStruct()
        input.key = code
        input.data8 = SMCCommand.readKeyInfo.rawValue
        guard call(input: &input, output: &output) else { return nil }
        return output.keyInfo
    }

    private func readBytes(_ code: UInt32, size: UInt32) -> [UInt8]? {
        var input = SMCParamStruct()
        var output = SMCParamStruct()
        input.key = code
        input.keyInfo.dataSize = size
        input.data8 = SMCCommand.readBytes.rawValue
        guard call(input: &input, output: &output) else { return nil }
        return output.bytes.array(prefix: Int(size))
    }

    private func call(input: inout SMCParamStruct, output: inout SMCParamStruct) -> Bool {
        var outputSize = MemoryLayout<SMCParamStruct>.stride
        let result = withUnsafePointer(to: &input) { inputPointer in
            withUnsafeMutablePointer(to: &output) { outputPointer in
                IOConnectCallStructMethod(
                    connection,
                    UInt32(SMCSelector.handleYPCEvent.rawValue),
                    inputPointer,
                    MemoryLayout<SMCParamStruct>.stride,
                    outputPointer,
                    &outputSize
                )
            }
        }
        return result == KERN_SUCCESS && output.result == 0
    }
}

private enum SMCSelector: UInt32 {
    case handleYPCEvent = 2
}

private enum SMCCommand: UInt8 {
    case readBytes = 5
    case readIndex = 8
    case readKeyInfo = 9
}

struct SMCVersion {
    var major: UInt8 = 0
    var minor: UInt8 = 0
    var build: UInt8 = 0
    var reserved: UInt8 = 0
    var release: UInt16 = 0
}

struct SMCPLimitData {
    var version: UInt16 = 0
    var length: UInt16 = 0
    var cpuPLimit: UInt32 = 0
    var gpuPLimit: UInt32 = 0
    var memPLimit: UInt32 = 0
}

struct SMCKeyInfoData {
    var dataSize: UInt32 = 0
    var dataType: UInt32 = 0
    var dataAttributes: UInt8 = 0
    /// C pads this struct to 12 bytes; without it Swift would place the
    /// following `result`, `data8` and `data32` 3 bytes early and every SMC
    /// call would fail.
    var padding: (UInt8, UInt8, UInt8) = (0, 0, 0)
}

struct SMCBytes {
    var b0: UInt8 = 0
    var b1: UInt8 = 0
    var b2: UInt8 = 0
    var b3: UInt8 = 0
    var b4: UInt8 = 0
    var b5: UInt8 = 0
    var b6: UInt8 = 0
    var b7: UInt8 = 0
    var b8: UInt8 = 0
    var b9: UInt8 = 0
    var b10: UInt8 = 0
    var b11: UInt8 = 0
    var b12: UInt8 = 0
    var b13: UInt8 = 0
    var b14: UInt8 = 0
    var b15: UInt8 = 0
    var b16: UInt8 = 0
    var b17: UInt8 = 0
    var b18: UInt8 = 0
    var b19: UInt8 = 0
    var b20: UInt8 = 0
    var b21: UInt8 = 0
    var b22: UInt8 = 0
    var b23: UInt8 = 0
    var b24: UInt8 = 0
    var b25: UInt8 = 0
    var b26: UInt8 = 0
    var b27: UInt8 = 0
    var b28: UInt8 = 0
    var b29: UInt8 = 0
    var b30: UInt8 = 0
    var b31: UInt8 = 0

    func array(prefix count: Int) -> [UInt8] {
        withUnsafeBytes(of: self) { rawBuffer in
            Array(rawBuffer.prefix(max(0, min(32, count))))
        }
    }
}

struct SMCParamStruct {
    var key: UInt32 = 0
    var vers = SMCVersion()
    var pLimitData = SMCPLimitData()
    var keyInfo = SMCKeyInfoData()
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    var data32: UInt32 = 0
    var bytes = SMCBytes()
}
