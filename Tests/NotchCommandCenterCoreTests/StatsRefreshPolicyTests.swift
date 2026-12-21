import Testing
@testable import NotchCommandCenterCore

@Suite("Stats refresh policy")
struct StatsRefreshPolicyTests {
    @Test("disabled stats never refresh")
    func disabledStatsNeverRefresh() {
        #expect(!StatsRefreshPolicy.shouldRefresh(
            tick: 5,
            statsEnabled: false,
            isExpanded: true,
            selectedModule: .stats
        ))
    }

    @Test("visible stats module refreshes every tick")
    func visibleStatsModuleRefreshesEveryTick() {
        #expect(StatsRefreshPolicy.shouldRefresh(
            tick: 2,
            statsEnabled: true,
            isExpanded: true,
            selectedModule: .stats
        ))
    }

    @Test("background stats refreshes only on the sampling interval")
    func backgroundStatsRefreshesOnlyOnSamplingInterval() {
        #expect(!StatsRefreshPolicy.shouldRefresh(
            tick: 4,
            statsEnabled: true,
            isExpanded: false,
            selectedModule: .media
        ))
        #expect(StatsRefreshPolicy.shouldRefresh(
            tick: 5,
            statsEnabled: true,
            isExpanded: false,
            selectedModule: .media
        ))
    }
}
