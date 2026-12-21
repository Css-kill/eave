import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("SMC CPU temperature sensors")
struct SMCCodecCPUSensorTests {
    @Test("Apple Silicon float readings decode little-endian")
    func decodesFloatReadings() {
        let bytes = withUnsafeBytes(of: Float(41.5)) { Array($0) }
        #expect(SMCCodec.temperature(fromFloatBytes: bytes) == 41.5)
        #expect(SMCCodec.temperature(fromFloatBytes: [0, 0]) == nil)
    }

    @Test("performance-core sensors are preferred, then efficiency cores, then Intel keys")
    func picksCPUSensors() {
        let appleSilicon = ["TB0T", "Te04", "Tp00", "Tp04", "Tg08", "TC0P"]
        #expect(SMCCodec.cpuTemperatureKeys(from: appleSilicon) == ["Tp00", "Tp04"])
        #expect(SMCCodec.cpuTemperatureKeys(from: ["Te04", "Te05", "TB0T"]) == ["Te04", "Te05"])
        #expect(SMCCodec.cpuTemperatureKeys(from: ["TC0P", "TB0T"]) == ["TC0P"])
        #expect(SMCCodec.cpuTemperatureKeys(from: ["TB0T", "Tg08"]).isEmpty)
    }
}
