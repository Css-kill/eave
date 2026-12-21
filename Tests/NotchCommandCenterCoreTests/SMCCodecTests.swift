import Testing
@testable import NotchCommandCenterCore

@Suite("SMC codec")
struct SMCCodecTests {
    @Test("encodes and decodes four character keys")
    func encodesAndDecodesFourCharacterKeys() {
        let code = SMCCodec.fourCharCode("TC0P")

        #expect(code == 0x5443_3050)
        #expect(code.map(SMCCodec.keyString) == "TC0P")
        #expect(SMCCodec.fourCharCode("TOO-LONG") == nil)
        #expect(SMCCodec.fourCharCode("ABC") == nil)
    }

    @Test("decodes signed SP78 temperature bytes")
    func decodesSignedSP78TemperatureBytes() {
        #expect(SMCCodec.temperature(fromSP78Bytes: [0x2A, 0x80]) == 42.5)
        #expect(SMCCodec.temperature(fromSP78Bytes: [0xFF, 0x00]) == -1)
        #expect(SMCCodec.temperature(fromSP78Bytes: [0x00]) == nil)
    }
}
