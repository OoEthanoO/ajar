import Foundation
import Testing
@testable import Ajar

struct NearbyMonitorsTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)
    let first = UUID()
    let second = UUID()

    @Test func listsMonitorsByName() {
        var nearby = NearbyMonitors()
        nearby.hear(second, name: "Ajar 91C0", rssi: -50, at: start)
        nearby.hear(first, name: "Ajar 3F2A", rssi: -85, at: start)
        nearby.hear(second, name: "Ajar 91C0", rssi: -90, at: start + 1)
        #expect(nearby.list.map(\.name) == ["Ajar 3F2A", "Ajar 91C0"])
    }

    @Test func reportsOnlyChangesYouCanSee() {
        var nearby = NearbyMonitors()
        let found = nearby.hear(first, name: "Ajar 3F2A", rssi: -55, at: start)
        let sameBars = nearby.hear(first, name: "Ajar 3F2A", rssi: -58, at: start + 1)
        let fewerBars = nearby.hear(first, name: "Ajar 3F2A", rssi: -65, at: start + 2)
        let renamed = nearby.hear(first, name: "Ajar 3F2A (demo)", rssi: -65, at: start + 3)
        #expect([found, sameBars, fewerBars, renamed] == [true, false, true, true])
    }

    @Test func keepsTheLastSignalWhenIOSCouldNotMeasureIt() {
        var nearby = NearbyMonitors()
        nearby.hear(first, name: "Ajar 3F2A", rssi: -65, at: start)
        nearby.hear(first, name: "Ajar 3F2A", rssi: nil, at: start + 1)
        #expect(nearby.list.first?.bars == 3)
    }

    @Test func dropsMonitorsThatGoQuiet() {
        var nearby = NearbyMonitors()
        nearby.hear(first, name: "Ajar 3F2A", rssi: -60, at: start)
        nearby.hear(second, name: "Ajar 91C0", rssi: -60, at: start + 8)
        let droppedAtTimeout = nearby.removeStale(now: start + 10)
        let droppedAfterTimeout = nearby.removeStale(now: start + 11)
        #expect(!droppedAtTimeout)
        #expect(droppedAfterTimeout)
        #expect(nearby.list.map(\.name) == ["Ajar 91C0"])
    }

    @Test func turnsSignalStrengthIntoBars() {
        let bars = [-45, -60, -61, -70, -75, -80, -95].map {
            NearbyMonitor(id: first, name: "Ajar", rssi: $0, lastHeard: start).bars
        }
        #expect(bars == [4, 4, 3, 3, 2, 2, 1])
        #expect(NearbyMonitor(id: first, name: "Ajar", rssi: nil, lastHeard: start).bars == 0)
    }
}

struct ChosenMonitorTests {
    @Test func isRememberedUntilForgotten() throws {
        let suite = "AjarTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(ChosenMonitor.load(from: defaults) == nil)
        let chosen = ChosenMonitor(id: UUID(), name: "Ajar 3F2A")
        chosen.save(to: defaults)
        #expect(ChosenMonitor.load(from: defaults) == chosen)
        ChosenMonitor.forget(in: defaults)
        #expect(ChosenMonitor.load(from: defaults) == nil)
    }
}
