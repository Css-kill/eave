import Testing
@testable import NotchCommandCenter

@Suite("SMC call layout")
struct SMCLayoutTests {
    /// AppleSMC reads the C `SMCKeyData_t`; Swift packs fields into the tail
    /// padding of a nested struct unless it is padded explicitly.
    @Test("the parameter struct matches the C layout")
    func matchesCLayout() {
        #expect(MemoryLayout<SMCParamStruct>.stride == 80)
        #expect(MemoryLayout<SMCParamStruct>.offset(of: \SMCParamStruct.result) == 40)
        #expect(MemoryLayout<SMCParamStruct>.offset(of: \SMCParamStruct.data8) == 42)
        #expect(MemoryLayout<SMCParamStruct>.offset(of: \SMCParamStruct.data32) == 44)
        #expect(MemoryLayout<SMCParamStruct>.offset(of: \SMCParamStruct.bytes) == 48)
    }
}
