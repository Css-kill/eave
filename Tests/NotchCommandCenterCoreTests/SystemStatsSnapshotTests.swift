import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("System stats snapshot")
struct SystemStatsSnapshotTests {
    @Test("decodes older stats JSON with defaults for M4 fields")
    func decodesOlderStatsJSONWithDefaultsForM4Fields() throws {
        let data = """
        {
          "cpuUsage": 0.4,
          "memoryUsage": 0.5,
          "networkDownBytesPerSecond": 1200,
          "networkUpBytesPerSecond": 300,
          "batteryPercentage": 0.75,
          "isCharging": true
        }
        """.data(using: .utf8)!

        let snapshot = try JSONDecoder().decode(SystemStatsSnapshot.self, from: data)

        #expect(snapshot.cpuUsage == 0.4)
        #expect(snapshot.diskReadBytesPerSecond == 0)
        #expect(snapshot.diskWriteBytesPerSecond == 0)
        #expect(snapshot.gpuUsage == nil)
        #expect(snapshot.cpuTemperature == nil)
    }

    @Test("normalizes M4 stats fields")
    func normalizesM4StatsFields() {
        let snapshot = SystemStatsSnapshot(
            cpuUsage: 1.4,
            memoryUsage: -0.2,
            networkDownBytesPerSecond: -10,
            networkUpBytesPerSecond: 5,
            batteryPercentage: 1.3,
            isCharging: false,
            diskReadBytesPerSecond: -100,
            diskWriteBytesPerSecond: 240,
            gpuUsage: 1.7,
            cpuTemperature: -12
        )

        #expect(snapshot.cpuUsage == 1)
        #expect(snapshot.memoryUsage == 0)
        #expect(snapshot.networkDownBytesPerSecond == 0)
        #expect(snapshot.diskReadBytesPerSecond == 0)
        #expect(snapshot.diskWriteBytesPerSecond == 240)
        #expect(snapshot.gpuUsage == 1)
        #expect(snapshot.cpuTemperature == nil)
    }
}
