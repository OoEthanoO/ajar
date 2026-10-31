import Foundation
import Testing
@testable import Ajar

struct WidgetRefreshPolicyTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)

    private func snapshot(_ co2: Int, after seconds: Double, demo: Bool = false) -> Snapshot {
        Snapshot(co2: co2, temperature: nil, humidity: nil, date: start.addingTimeInterval(seconds), isDemo: demo)
    }

    @Test func refreshesWhenTheAirChangesLevel() {
        var policy = WidgetRefreshPolicy()
        let refreshed = [
            snapshot(600, after: 0),     // first reading
            snapshot(650, after: 60),    // still fresh
            snapshot(850, after: 120),   // now stuffy
            snapshot(900, after: 180),   // still stuffy
            snapshot(1250, after: 240),  // time to open a window
        ].map { policy.shouldRefresh(for: $0) }
        #expect(refreshed == [true, false, true, false, true])
    }

    @Test func refreshesAtLeastEvery15Minutes() {
        var policy = WidgetRefreshPolicy()
        let refreshed = [0.0, 14 * 60, 15 * 60, 20 * 60].map {
            policy.shouldRefresh(for: snapshot(600, after: $0))
        }
        #expect(refreshed == [true, false, true, false])
    }

    @Test func refreshesWhenDemoModeChanges() {
        var policy = WidgetRefreshPolicy()
        let refreshed = [snapshot(600, after: 0, demo: true), snapshot(600, after: 5)].map {
            policy.shouldRefresh(for: $0)
        }
        #expect(refreshed == [true, true])
    }
}
