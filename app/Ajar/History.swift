import Foundation
import SwiftData

/// A reading saved on the phone. Saved readings never leave the device.
@Model
final class ReadingRecord {
    var date: Date
    var co2: Int
    var temperature: Double?
    var humidity: Double?

    init(date: Date, co2: Int, temperature: Double?, humidity: Double?) {
        self.date = date
        self.co2 = co2
        self.temperature = temperature
        self.humidity = humidity
    }

    var reading: SensorReading {
        SensorReading(co2: co2, temperature: temperature, humidity: humidity, date: date)
    }
}

/// Decides which readings to save. The monitor sends one every 5 seconds,
/// but one a minute is plenty for a classroom and keeps a day to about
/// 1,440 rows.
struct HistorySampler {
    var interval: TimeInterval = 60
    private var lastKept: Date?

    mutating func shouldKeep(_ reading: SensorReading) -> Bool {
        guard reading.co2 != nil else { return false }
        if let lastKept, reading.date.timeIntervalSince(lastKept) < interval {
            return false
        }
        lastKept = reading.date
        return true
    }
}

/// Handles each new reading: saves real ones to the history and raises the
/// stale-air alert. It lives outside the views so it keeps working while
/// Ajar is in the background.
@MainActor
final class Recorder {
    private let context: ModelContext
    private let alert: @MainActor (_ co2: Int) -> Void
    private var sampler = HistorySampler()
    private var alarm = StaleAirAlarm()

    init(context: ModelContext, alert: @escaping @MainActor (_ co2: Int) -> Void) {
        self.context = context
        self.alert = alert
    }

    func handle(_ reading: SensorReading, isDemo: Bool) {
        guard let co2 = reading.co2 else { return }
        if !isDemo, sampler.shouldKeep(reading) {
            context.insert(ReadingRecord(
                date: reading.date,
                co2: co2,
                temperature: reading.temperature,
                humidity: reading.humidity
            ))
        }
        if alarm.shouldAlert(co2: co2) {
            alert(co2)
        }
    }
}
