import SwiftUI

/// Lists the monitors in range so the teacher can choose the one in their
/// classroom.
struct MonitorPicker: View {
    let monitors: [NearbyMonitor]
    let choose: @MainActor (UUID) -> Void

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("Choose your monitor")
                    .font(.title.bold())
                Text("Pick the one in your classroom. It usually has the strongest signal.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 32)
            if monitors.isEmpty {
                Spacer()
                ProgressView()
                Text("No monitors found yet. Check that yours is plugged in.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(monitors) { monitor in
                            Button {
                                choose(monitor.id)
                            } label: {
                                row(for: monitor)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func row(for monitor: NearbyMonitor) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "sensor.fill")
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(monitor.name)
                .font(.headline)
            Spacer()
            Image(systemName: "cellularbars", variableValue: Double(monitor.bars) / 4)
                .accessibilityLabel("Signal \(monitor.bars) of 4")
        }
        .padding()
        .background(.fill.tertiary, in: .rect(cornerRadius: 12))
    }
}

#Preview {
    MonitorPicker(monitors: [
        NearbyMonitor(id: UUID(), name: "Ajar 3F2A", rssi: -55, lastHeard: .now),
        NearbyMonitor(id: UUID(), name: "Ajar 91C0", rssi: -78, lastHeard: .now),
    ]) { _ in }
    .padding()
}
