import CoreBluetooth
import Foundation
import Observation

/// Finds the Ajar monitor over Bluetooth and keeps its latest reading. In demo
/// mode, and wherever Bluetooth isn't available (such as the iOS Simulator),
/// it makes up readings instead.
@MainActor
@Observable
final class Monitor: NSObject {
    enum Status: Equatable {
        case starting
        case bluetoothOff
        case bluetoothUnavailable
        case notAllowed
        case searching
        case connecting(String)
        case connected(String)
        case demo
    }

    private(set) var status = Status.starting
    private(set) var reading: SensorReading?
    /// Demo readings so far, for the chart. Demo readings are never saved.
    private(set) var demoHistory: [SensorReading] = []
    private(set) var demoMode = false
    private(set) var bluetoothSupported = true

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var demoTask: Task<Void, Never>?
    @ObservationIgnored private let onReading: @MainActor (SensorReading, _ isDemo: Bool) -> Void

    private static let serviceUUID = CBUUID(string: EnvironmentalSensing.serviceUUID)
    private static let co2UUID = CBUUID(string: EnvironmentalSensing.co2UUID)
    private static let temperatureUUID = CBUUID(string: EnvironmentalSensing.temperatureUUID)
    private static let humidityUUID = CBUUID(string: EnvironmentalSensing.humidityUUID)

    /// `onReading` runs for every new reading, even while Ajar is in the
    /// background, so saving and alerts don't depend on the screen being on.
    init(onReading: @escaping @MainActor (SensorReading, _ isDemo: Bool) -> Void = { _, _ in }) {
        self.onReading = onReading
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    func setDemoMode(_ enabled: Bool) {
        guard enabled != demoMode else { return }
        demoMode = enabled
        reading = nil
        demoHistory = []
        if enabled {
            startDemo()
        } else {
            demoTask?.cancel()
            demoTask = nil
            searchIfReady()
        }
    }

    private func startDemo() {
        central?.stopScan()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
            self.peripheral = nil
        }
        status = .demo
        demoTask = Task { [weak self] in
            var simulator = ClassroomSimulator()
            while !Task.isCancelled {
                self?.showDemo(simulator.next())
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func showDemo(_ next: SensorReading) {
        reading = next
        demoHistory.append(next)
        // 150 readings, 2 seconds apart, is the last five minutes.
        if demoHistory.count > 150 {
            demoHistory.removeFirst(demoHistory.count - 150)
        }
        onReading(next, true)
    }

    /// Starts looking for the monitor if Bluetooth is ready, or says why not.
    private func searchIfReady() {
        guard !demoMode, let central else { return }
        switch central.state {
        case .poweredOn:
            guard peripheral == nil else { return }
            status = .searching
            central.scanForPeripherals(withServices: [Self.serviceUUID])
        case .poweredOff:
            status = .bluetoothOff
        case .unauthorized:
            status = .notAllowed
        case .unsupported:
            bluetoothSupported = false
            status = .bluetoothUnavailable
            setDemoMode(true)
        default:
            status = .starting
        }
    }
}

// The central manager is created with the main queue, so these callbacks
// always arrive on the main actor.
extension Monitor: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn {
            peripheral = nil
        }
        searchIfReady()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        guard self.peripheral == nil else { return }
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        status = .connecting(peripheral.name ?? "Ajar")
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = .connected(peripheral.name ?? "Ajar")
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        self.peripheral = nil
        searchIfReady()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        self.peripheral = nil
        guard !demoMode else { return }
        reading = nil
        searchIfReady()
    }
}

extension Monitor: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else { return }
        peripheral.discoverCharacteristics(
            [Self.co2UUID, Self.temperatureUUID, Self.humidityUUID],
            for: service
        )
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: (any Error)?
    ) {
        for characteristic in service.characteristics ?? [] {
            peripheral.readValue(for: characteristic)
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: (any Error)?
    ) {
        guard !demoMode, let data = characteristic.value else { return }
        var updated = reading ?? SensorReading()
        switch characteristic.uuid {
        case Self.co2UUID: updated.co2 = EnvironmentalSensing.co2(from: data)
        case Self.temperatureUUID: updated.temperature = EnvironmentalSensing.temperature(from: data)
        case Self.humidityUUID: updated.humidity = EnvironmentalSensing.humidity(from: data)
        default: return
        }
        updated.date = .now
        reading = updated
        onReading(updated, false)
    }
}
