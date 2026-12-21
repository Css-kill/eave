public enum SMCCodec {
    public static func fourCharCode(_ key: String) -> UInt32? {
        let bytes = Array(key.utf8)
        guard bytes.count == 4 else { return nil }
        return bytes.reduce(UInt32(0)) { result, byte in
            (result << 8) | UInt32(byte)
        }
    }

    public static func keyString(_ code: UInt32) -> String {
        let bytes = [
            UInt8((code >> 24) & 0xff),
            UInt8((code >> 16) & 0xff),
            UInt8((code >> 8) & 0xff),
            UInt8(code & 0xff)
        ]
        return String(bytes: bytes, encoding: .utf8) ?? ""
    }

    /// Apple Silicon reports temperatures as little-endian `flt ` values.
    public static func temperature(fromFloatBytes bytes: [UInt8]) -> Double? {
        guard bytes.count >= 4 else { return nil }
        let bits = UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
        return Double(Float(bitPattern: bits))
    }

    /// The Intel CPU proximity sensor, read as `sp78`.
    public static let legacyCPUTemperatureKeys = ["TC0P"]

    /// The CPU die sensors among a Mac's SMC keys: the performance cores'
    /// `Tp**` on Apple Silicon, else the efficiency cores' `Te**`, else the
    /// Intel keys. Their average is the CPU temperature.
    public static func cpuTemperatureKeys(from keys: [String]) -> [String] {
        let performance = keys.filter { $0.hasPrefix("Tp") }
        if !performance.isEmpty { return performance }
        let efficiency = keys.filter { $0.hasPrefix("Te") }
        if !efficiency.isEmpty { return efficiency }
        return keys.filter { legacyCPUTemperatureKeys.contains($0) }
    }

    public static func temperature(fromSP78Bytes bytes: [UInt8]) -> Double? {
        guard bytes.count >= 2 else { return nil }
        let raw = Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1]))
        return Double(raw) / 256.0
    }
}
