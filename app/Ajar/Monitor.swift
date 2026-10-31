import CoreBluetooth
import Foundation
import Observation

/// Reads the classroom's Ajar monitor over Bluetooth and keeps its latest
/// reading. The first time, it lists the monitors in range so the teacher can
/// choose theirs; after that, it goes straight back to that one. In demo mode,
/// and wherever Bluetooth isn't available (such as the iOS Simulator), it
/// makes up readings instead.
@MainActor
@Observable
final class Monitor: NSObject {
    enum Status: Equatable {
        case starting
        case bluetoothOff
        case bluetoothUnavailable
        case notAllowed
        /// Listing the monitors in range so the teacher can choose one.
        case choosing
        /// Waiting for the chosen monitor, which connects once it's in range.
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
    /// The monitor this phone reads from, kept between launches.
    private(set) var chosen = ChosenMonitor.load()
    /// The monitors in range while choosing, for the picker.
    private(set) var nearby: [NearbyMonitor] = []

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheral: CBPeripheral?
    /// Monitors heard while choosing, kept so that choosing one can connect.
    @ObservationIgnored private var discovered: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var scanResults = NearbyMonitors()
    @ObservationIgnored private var pruneTask: Task<Void, Never>?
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

    /// Makes `id` this phone's monitor and connects to it.
    func choose(_ id: UUID) {
        guard let peripheral = discovered[id],
              let monitor = scanResults.list.first(where: { $0.id == id }) else { return }
        let choice = ChosenMonitor(id: id, name: monitor.name)
        choice.save()
        chosen = choice
        stopScanning()
        connect(peripheral)
    }

    /// Forgets the chosen monitor and lists the ones in range again.
    func changeMonitor() {
        ChosenMonitor.forget()
        chosen = nil
        reading = nil
        disconnect()
        searchIfReady()
    }

    private func startDemo() {
        disconnect()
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

    /// Once Bluetooth is ready, connects to the chosen monitor, or lists the
    /// monitors in range to choose from. Otherwise says why it can't.
    private func searchIfReady() {
        guard !demoMode, let central else { return }
        switch central.state {
        case .poweredOn:
            guard peripheral == nil else { return }
            if let chosen {
                if let known = central.retrievePeripherals(withIdentifiers: [chosen.id]).first {
                    connect(known)
                } else {
                    // iOS has forgotten the monitor, say after Bluetooth was
                    // reset, so scan until it turns up again.
                    status = .connecting(chosen.name)
                    central.scanForPeripherals(withServices: [Self.serviceUUID])
                }
            } else {
                startChoosing()
            }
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

    /// Asks iOS to connect. The request never times out: if the monitor is
    /// out of range or unplugged, iOS connects as soon as it's back, even with
    /// Ajar in the background.
    private func connect(_ peripheral: CBPeripheral) {
        self.peripheral = peripheral
        peripheral.delegate = self
        status = .connecting(chosen?.name ?? peripheral.name ?? "Ajar")
        central?.connect(peripheral)
    }

    private func startChoosing() {
        stopScanning()
        status = .choosing
        // Hearing every advertisement keeps the signal bars current and shows
        // which monitors have gone quiet. It costs battery, so it only runs
        // while choosing.
        central?.scanForPeripherals(
            withServices: [Self.serviceUUID],
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
        pruneTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                self?.removeQuietMonitors()
            }
        }
    }

    private func removeQuietMonitors() {
        if scanResults.removeStale(now: .now) {
            nearby = scanResults.list
        }
    }

    private func stopScanning() {
        // CoreBluetooth only takes commands while Bluetooth is on.
        if central?.state == .poweredOn {
            central?.stopScan()
        }
        pruneTask?.cancel()
        pruneTask = nil
        discovered = [:]
        scanResults = NearbyMonitors()
        nearby = []
    }

    /// Stops scanning and lets go of the monitor.
    private func disconnect() {
        stopScanning()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
            self.peripheral = nil
        }
    }
}

// The central manager is created with the main queue, so these callbacks
// always arrive on the main actor.
extension Monitor: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn {
            peripheral = nil
            stopScanning()
        }
        searchIfReady()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        guard !demoMode, self.peripheral == nil else { return }
        if let chosen {
            // With a monitor chosen, Ajar only scans when iOS has forgotten it.
            guard peripheral.identifier == chosen.id else { return }
            stopScanning()
            connect(peripheral)
            return
        }
        // The advertised name is fresher than `peripheral.name`, which iOS caches.
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? "Ajar"
        // iOS reports 127 when it couldn't measure the signal.
        let rssi = RSSI.intValue == 127 ? nil : RSSI.intValue
        discovered[peripheral.identifier] = peripheral
        if scanResults.hear(peripheral.identifier, name: name, rssi: rssi, at: .now) {
            nearby = scanResults.list
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = .connected(chosen?.name ?? peripheral.name ?? "Ajar")
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        guard peripheral == self.peripheral else { return }
        self.peripheral = nil
        searchIfReady()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        // Ignore a monitor that Ajar let go of on purpose.
        guard peripheral == self.peripheral else { return }
        self.peripheral = nil
        reading = nil
        // Wait for it to come back.
        searchIfReady()
    }
}

extension Monitor: @preconcurrency CBPeripheralDelegate {
    // The firmware adds "(demo)" to the name when it has no sensor, so keep
    // the saved name current.
    func peripheralDidUpdateName(_ peripheral: CBPeripheral) {
        guard let name = peripheral.name, var updated = chosen,
              updated.id == peripheral.identifier, updated.name != name else { return }
        updated.name = name
        updated.save()
        chosen = updated
        switch status {
        case .connecting: status = .connecting(name)
        case .connected: status = .connected(name)
        default: break
        }
    }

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
