import Foundation
import SwiftData
import Testing
@testable import Ajar

struct StaleAirAlarmTests {
    @Test func alertsOncePerStaleSpell() {
        var alarm = StaleAirAlarm()
        let alerted = [600, 1100, 1250, 1300, 1150, 1250, 700, 900, 1210].map {
            alarm.shouldAlert(co2: $0)
        }
        // One alert at 1250. Dipping to 1150 doesn't re-arm it; airing out
        // below 800 does, so 1210 alerts again.
        #expect(alerted == [false, false, true, false, false, false, false, false, true])
    }
}

@MainActor
final class AlertLog {
    var co2Values: [Int] = []
}

@MainActor
struct RecorderTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: ReadingRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    @Test func savesRealReadingsButNotDemoOnes() throws {
        let container = try makeContainer()
        let recorder = Recorder(context: container.mainContext) { _ in }

        recorder.handle(SensorReading(co2: 700, date: start), isDemo: true)
        recorder.handle(SensorReading(co2: 650, date: start.addingTimeInterval(5)), isDemo: false)

        let saved = try container.mainContext.fetch(FetchDescriptor<ReadingRecord>())
        #expect(saved.map(\.co2) == [650])
    }

    @Test func alertsWhenTheAirGoesStale() throws {
        let container = try makeContainer()
        let log = AlertLog()
        let recorder = Recorder(context: container.mainContext) { log.co2Values.append($0) }

        for (i, co2) in [900, 1150, 1240, 1260].enumerated() {
            recorder.handle(SensorReading(co2: co2, date: start.addingTimeInterval(Double(i) * 5)), isDemo: false)
        }

        #expect(log.co2Values == [1240])
    }
}
