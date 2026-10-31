import SwiftData
import SwiftUI

struct ContentView: View {
    @State private var monitor = Monitor()
    @State private var sampler = HistorySampler()
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            if let co2 = monitor.reading?.co2 {
                let quality = AirQuality(co2: co2)
                Text("\(co2)")
                    .font(.system(size: 96, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(quality.color)
                    .contentTransition(.numericText())
                Text("ppm CO₂")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Text(quality.message)
                    .font(.title2.weight(.semibold))
            } else {
                ProgressView()
                Text("Waiting for a reading")
                    .foregroundStyle(.secondary)
            }
            if let reading = monitor.reading {
                HStack(spacing: 32) {
                    if let temperature = reading.temperature {
                        Label("\(temperature, format: .number.precision(.fractionLength(1))) °C", systemImage: "thermometer.medium")
                    }
                    if let humidity = reading.humidity {
                        Label("\(humidity, format: .number.precision(.fractionLength(0)))%", systemImage: "humidity")
                    }
                }
                .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                Text(monitor.demoMode ? "This demo" : "Last 2 hours")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                if monitor.demoMode {
                    HistoryChart(readings: monitor.demoHistory)
                } else {
                    SavedHistoryChart(since: .now.addingTimeInterval(-2 * 60 * 60))
                }
            }
            .frame(height: 200)
            Text(monitor.status.description)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Toggle("Demo mode", isOn: Binding(
                get: { monitor.demoMode },
                set: { monitor.setDemoMode($0) }
            ))
            .disabled(!monitor.bluetoothSupported)
        }
        .padding()
        .animation(.default, value: monitor.reading?.co2)
        .onChange(of: monitor.reading) { _, reading in
            save(reading)
        }
    }

    /// Saves real readings, at most one a minute. Demo readings stay in memory.
    private func save(_ reading: SensorReading?) {
        guard !monitor.demoMode, let reading, let co2 = reading.co2,
              sampler.shouldKeep(reading) else { return }
        modelContext.insert(ReadingRecord(
            date: reading.date,
            co2: co2,
            temperature: reading.temperature,
            humidity: reading.humidity
        ))
    }
}

extension AirQuality {
    var color: Color {
        switch self {
        case .fresh: .green
        case .stuffy: .orange
        case .openWindow: .red
        }
    }

    var message: String {
        switch self {
        case .fresh: "Air is fresh"
        case .stuffy: "Getting stuffy"
        case .openWindow: "Time to open a window"
        }
    }
}

extension Monitor.Status {
    var description: String {
        switch self {
        case .starting: "Starting Bluetooth…"
        case .bluetoothOff: "Bluetooth is off"
        case .bluetoothUnavailable: "No Bluetooth here, so showing demo readings"
        case .notAllowed: "Allow Bluetooth for Ajar in Settings"
        case .searching: "Looking for your monitor…"
        case .connecting(let name): "Connecting to \(name)…"
        case .connected(let name): "Connected to \(name)"
        case .demo: "Demo mode: simulated readings"
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: ReadingRecord.self, inMemory: true)
}
