import Foundation
import Testing
@testable import NotchCommandCenter

@Suite("App formatters")
struct FormattersTests {
    @Test("file byte formatter returns stable file-size labels")
    func fileByteFormatterReturnsStableFileSizeLabels() {
        #expect(Formatters.fileBytes(1536).contains("KB"))
    }

    @Test("event time formatter uses fixed 24 hour time")
    func eventTimeFormatterUsesFixed24HourTime() {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = 2026
        components.month = 7
        components.day = 5
        components.hour = 9
        components.minute = 7
        let date = components.date!

        #expect(Formatters.eventTime(date, timeZone: TimeZone(secondsFromGMT: 0)!) == "09:07")
    }
}
