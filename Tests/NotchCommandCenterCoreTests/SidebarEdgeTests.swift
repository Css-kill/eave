import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Sidebar edge")
struct SidebarEdgeTests {
    @Test("a drop snaps to the side of the screen it lands in")
    func dropSnapsToNearestSide() {
        #expect(SidebarEdge.nearest(pointerX: 100, screenMinX: 0, screenMaxX: 1512) == .left)
        #expect(SidebarEdge.nearest(pointerX: 1400, screenMinX: 0, screenMaxX: 1512) == .right)
        // A second display to the left of the main one.
        #expect(SidebarEdge.nearest(pointerX: -1800, screenMinX: -1920, screenMaxX: 0) == .left)
        #expect(SidebarEdge.nearest(pointerX: -100, screenMinX: -1920, screenMaxX: 0) == .right)
    }

    @Test("the docked side and display round-trip, defaulting to the right")
    func dockedSideRoundTrips() throws {
        var settings = AppSettings.default
        #expect(settings.clipboardSidebarEdge == .right)
        #expect(settings.clipboardSidebarDisplayID == nil)
        settings.clipboardSidebarEdge = .left
        settings.clipboardSidebarDisplayID = 7
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.clipboardSidebarEdge == .left)
        #expect(decoded.clipboardSidebarDisplayID == 7)
    }

    @Test("folding the groups is remembered; settings from before start unfolded")
    func foldedGroupsRoundTrip() throws {
        var settings = AppSettings.default
        settings.clipboardGroupsFolded = true
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(AppSettings.self, from: data).clipboardGroupsFolded)

        var older = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        older.removeValue(forKey: "clipboardGroupsFolded")
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: older))
        #expect(!decoded.clipboardGroupsFolded)
    }
}
