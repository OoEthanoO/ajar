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
