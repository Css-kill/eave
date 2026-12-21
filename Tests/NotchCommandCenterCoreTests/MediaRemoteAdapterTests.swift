import Foundation
import NotchMediaRemoteAdapter
import Testing

@_silgen_name("notch_media_remote_test_json_with_numbers")
private func testJSONWithNumbers(
    _ duration: Double,
    _ position: Double,
    _ playbackRate: Double
) -> UnsafePointer<CChar>?

@Suite("Media remote adapter")
struct MediaRemoteAdapterTests {
    @Test("non-finite media numbers serialize as safe JSON")
    func nonFiniteMediaNumbersSerializeAsSafeJSON() throws {
        let pointer = try #require(testJSONWithNumbers(.nan, .infinity, -.infinity))
        defer { notch_media_remote_free(pointer) }

        let data = Data(String(cString: pointer).utf8)
        let payload = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(payload["available"] as? Bool == true)
        #expect(payload["duration"] as? Double == 0)
        #expect(payload["position"] as? Double == 0)
        #expect(payload["playbackRate"] as? Double == 0)
    }
}
