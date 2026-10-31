import SwiftUI
import WidgetKit

struct AirEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot?
}

struct AirProvider: TimelineProvider {
    func placeholder(in context: Context) -> AirEntry {
        AirEntry(date: .now, snapshot: Snapshot(co2: 650, temperature: 21.5, humidity: 40, date: .now, isDemo: false))
    }

    func getSnapshot(in context: Context, completion: @escaping (AirEntry) -> Void) {
        completion(AirEntry(date: .now, snapshot: Snapshot.load() ?? placeholder(in: context).snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AirEntry>) -> Void) {
        // The app refreshes the widget when the air changes, so no schedule is needed.
        let entry = AirEntry(date: .now, snapshot: Snapshot.load())
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct AirWidgetView: View {
    let entry: AirEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                if family == .systemMedium {
                    HStack(alignment: .top) {
                        reading(snapshot)
                        Spacer()
                        details(snapshot)
                    }
                } else {
                    reading(snapshot)
                }
            } else {
                Text("Open Ajar to connect your monitor")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func reading(_ snapshot: Snapshot) -> some View {
        let quality = AirQuality(co2: snapshot.co2)
        return VStack(alignment: .leading, spacing: 2) {
            Text(quality.message)
                .font(.headline)
                .foregroundStyle(quality.color)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Text("\(snapshot.co2)")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
            Text("ppm CO₂")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(snapshot.isDemo ? "Demo reading" : "Updated \(snapshot.date, style: .relative) ago")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func details(_ snapshot: Snapshot) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            if let temperature = snapshot.temperature {
                Label("\(temperature, format: .number.precision(.fractionLength(1))) °C", systemImage: "thermometer.medium")
            }
            if let humidity = snapshot.humidity {
                Label("\(humidity, format: .number.precision(.fractionLength(0)))%", systemImage: "humidity")
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
}

@main
struct AjarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AjarWidget", provider: AirProvider()) { entry in
            AirWidgetView(entry: entry)
        }
        .configurationDisplayName("Classroom air")
        .description("The latest CO₂ reading, and when to open a window.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
