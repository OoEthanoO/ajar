import Foundation
import SwiftData
import Testing
@testable import Ajar

struct HistorySamplerTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func keepsAtMostOneAMinute() {
        var sampler = HistorySampler()
        let kept = [0, 5, 30, 59, 60, 65, 125].map { seconds in
            sampler.shouldKeep(SensorReading(co2: 600, date: start.addingTimeInterval(Double(seconds))))
        }
        #expect(kept == [true, false, false, false, true, false, true])
    }

    @Test func skipsReadingsWithoutCO2() {
        var sampler = HistorySampler()
        let keptWithoutCO2 = sampler.shouldKeep(SensorReading(temperature: 21, date: start))
        let keptWithCO2 = sampler.shouldKeep(SensorReading(co2: 600, date: start.addingTimeInterval(1)))
        #expect(!keptWithoutCO2)
        #expect(keptWithCO2)
    }
}

@MainActor
struct SavedHistoryTests {
    @Test func fetchesOnlyRecentReadings() throws {
        let container = try ModelContainer(
            for: ReadingRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let now = Date.now
        context.insert(ReadingRecord(date: now.addingTimeInterval(-3 * 60 * 60), co2: 500, temperature: nil, humidity: nil))
        context.insert(ReadingRecord(date: now.addingTimeInterval(-10 * 60), co2: 900, temperature: 21.5, humidity: 40))

        let start = now.addingTimeInterval(-2 * 60 * 60)
        let recent = try context.fetch(FetchDescriptor<ReadingRecord>(
            predicate: #Predicate { $0.date >= start }
        ))

        #expect(recent.map(\.co2) == [900])
        #expect(recent.first?.reading.temperature == 21.5)
    }
}
