import Foundation

/// One set of values from the monitor. Any field can be missing: the monitor
/// reports "not known" until its first measurement.
struct SensorReading: Equatable, Sendable {
    var co2: Int?             // ppm
    var temperature: Double?  // °C
    var humidity: Double?     // %
    var date: Date = .now
}

/// The Bluetooth SIG Environmental Sensing format the firmware uses.
/// See docs/protocol.md.
enum EnvironmentalSensing {
    static let serviceUUID = "181A"
    static let co2UUID = "2B8C"
    static let temperatureUUID = "2A6E"
    static let humidityUUID = "2A6F"

    /// uint16 in ppm; 0xFFFF means not known.
    static func co2(from data: Data) -> Int? {
        guard let raw = uint16(data), raw != 0xFFFF else { return nil }
        return Int(raw)
    }

    /// sint16 in hundredths of a degree Celsius; 0x8000 means not known.
    static func temperature(from data: Data) -> Double? {
        guard let raw = uint16(data), raw != 0x8000 else { return nil }
        return Double(Int16(bitPattern: raw)) / 100
    }

    /// uint16 in hundredths of a percent; 0xFFFF means not known.
    static func humidity(from data: Data) -> Double? {
        guard let raw = uint16(data), raw != 0xFFFF else { return nil }
        return Double(raw) / 100
    }

    /// Reads a little-endian 16-bit value, or nil if the length is wrong.
    private static func uint16(_ data: Data) -> UInt16? {
        guard data.count == 2 else { return nil }
        let bytes = [UInt8](data)
        return UInt16(bytes[0]) | UInt16(bytes[1]) << 8
    }
}

/// How the room's CO₂ compares with the alert thresholds. The thresholds are
/// starting points to tune with teachers, not health limits, and they match
/// the firmware's LED colours.
enum AirQuality: Sendable {
    case fresh
    case stuffy
    case openWindow

    static let stuffyPPM = 800
    static let openWindowPPM = 1200

    init(co2: Int) {
        switch co2 {
        case ..<Self.stuffyPPM: self = .fresh
        case ..<Self.openWindowPPM: self = .stuffy
        default: self = .openWindow
        }
    }
}

/// Fake readings for demo mode: CO₂ climbs the way it does in a full
/// classroom, then drops when someone opens a window.
struct ClassroomSimulator {
    private var co2 = 450.0
    private var windowOpen = false

    mutating func next(at date: Date = .now) -> SensorReading {
        co2 += windowOpen ? -120 : .random(in: 20...40)
        if co2 >= 1500 { windowOpen = true }
        if co2 <= 450 {
            co2 = 450
            windowOpen = false
        }
        return SensorReading(
            co2: Int(co2),
            temperature: 21.5 + .random(in: -0.2...0.2),
            humidity: 40 + .random(in: -1...1),
            date: date
        )
    }
}
