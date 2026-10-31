import Foundation
import WidgetKit

/// Decides when to refresh the widget. iOS limits how often an app can
/// refresh its widgets, so this refreshes when the air changes level (or
/// demo mode turns on or off) and otherwise at most every 15 minutes. The
/// widget's "updated … ago" line keeps counting on its own in between.
struct WidgetRefreshPolicy {
    var interval: TimeInterval = 15 * 60
    private var lastQuality: AirQuality?
    private var lastWasDemo: Bool?
    private var lastRefresh: Date?

    mutating func shouldRefresh(for snapshot: Snapshot) -> Bool {
        let quality = AirQuality(co2: snapshot.co2)
        let due = lastRefresh.map { snapshot.date.timeIntervalSince($0) >= interval } ?? true
        guard due || quality != lastQuality || snapshot.isDemo != lastWasDemo else { return false }
        lastQuality = quality
        lastWasDemo = snapshot.isDemo
        lastRefresh = snapshot.date
        return true
    }
}

/// Shares every reading with the widget and refreshes it when the policy says.
@MainActor
final class WidgetPublisher {
    private var policy = WidgetRefreshPolicy()

    func publish(_ reading: SensorReading, isDemo: Bool) {
        guard let co2 = reading.co2 else { return }
        let snapshot = Snapshot(
            co2: co2,
            temperature: reading.temperature,
            humidity: reading.humidity,
            date: reading.date,
            isDemo: isDemo
        )
        snapshot.save()
        if policy.shouldRefresh(for: snapshot) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
