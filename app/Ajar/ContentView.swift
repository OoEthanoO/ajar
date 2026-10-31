import SwiftData
import SwiftUI

struct ContentView: View {
    let monitor: Monitor
    @State private var confirmingChange = false

    var body: some View {
        VStack(spacing: 16) {
            if monitor.status == .choosing {
                MonitorPicker(monitors: monitor.nearby) { monitor.choose($0) }
            } else {
                Spacer()
                currentReading
                Spacer()
                history
            }
            HStack(spacing: 4) {
                Text(monitor.status.description)
                    .foregroundStyle(.secondary)
                if let chosen = monitor.chosen, !monitor.demoMode {
                    Button("Change") { confirmingChange = true }
                        .confirmationDialog(
                            "Choose a different monitor?",
                            isPresented: $confirmingChange,
                            titleVisibility: .visible
                        ) {
                            Button("Choose Another Monitor") { monitor.changeMonitor() }
                        } message: {
                            Text("Ajar will stop reading \(chosen.name) and list the monitors in range.")
                        }
                }
            }
            .font(.footnote)
            Toggle("Demo mode", isOn: Binding(
                get: { monitor.demoMode },
                set: { monitor.setDemoMode($0) }
            ))
            .disabled(!monitor.bluetoothSupported)
        }
        .padding()
        .animation(.default, value: monitor.reading?.co2)
    }

    @ViewBuilder private var currentReading: some View {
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
    }

    private var history: some View {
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
    }
}

extension Monitor.Status {
    var description: String {
        switch self {
        case .starting: "Starting Bluetooth…"
        case .bluetoothOff: "Bluetooth is off"
        case .bluetoothUnavailable: "No Bluetooth here, so showing demo readings"
        case .notAllowed: "Allow Bluetooth for Ajar in Settings"
        case .choosing: "Looking for monitors in range…"
        case .connecting(let name): "Looking for \(name)…"
        case .connected(let name): "Connected to \(name)"
        case .demo: "Demo mode: simulated readings"
        }
    }
}

#Preview {
    ContentView(monitor: Monitor())
        .modelContainer(for: ReadingRecord.self, inMemory: true)
}
