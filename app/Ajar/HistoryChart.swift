import Charts
import SwiftData
import SwiftUI

/// CO₂ over time, with the alert thresholds drawn as dashed lines.
struct HistoryChart: View {
    let readings: [SensorReading]

    private struct Point: Identifiable {
        let date: Date
        let co2: Int
        var id: Date { date }
    }

    private var points: [Point] {
        readings.compactMap { reading in
            reading.co2.map { Point(date: reading.date, co2: $0) }
        }
    }

    var body: some View {
        if points.isEmpty {
            Text("No history yet")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let highest = points.map(\.co2).max() ?? 0
            Chart {
                threshold(AirQuality.stuffyPPM, quality: .stuffy)
                threshold(AirQuality.openWindowPPM, quality: .openWindow)
                ForEach(points) { point in
                    LineMark(
                        x: .value("Time", point.date),
                        y: .value("CO₂ (ppm)", point.co2)
                    )
                    .interpolationMethod(.monotone)
                }
            }
            .chartYScale(domain: 400...max(1400, highest + 100))
        }
    }

    private func threshold(_ ppm: Int, quality: AirQuality) -> some ChartContent {
        RuleMark(y: .value(quality.message, ppm))
            .foregroundStyle(quality.color.opacity(0.6))
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
    }
}

/// The chart for readings saved on the phone since `start`.
struct SavedHistoryChart: View {
    @Query private var records: [ReadingRecord]

    init(since start: Date) {
        _records = Query(
            filter: #Predicate<ReadingRecord> { $0.date >= start },
            sort: \ReadingRecord.date
        )
    }

    var body: some View {
        HistoryChart(readings: records.map(\.reading))
    }
}
