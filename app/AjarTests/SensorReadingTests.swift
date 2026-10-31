import Foundation
import Testing
@testable import Ajar

struct EnvironmentalSensingTests {
    @Test func decodesCO2() {
        #expect(EnvironmentalSensing.co2(from: Data([0x8C, 0x03])) == 908)
    }

    @Test func co2NotKnownIsNil() {
        #expect(EnvironmentalSensing.co2(from: Data([0xFF, 0xFF])) == nil)
    }

    @Test func decodesNegativeTemperature() {
        #expect(EnvironmentalSensing.temperature(from: Data([0x9C, 0xFF])) == -1.0)
    }

    @Test func temperatureNotKnownIsNil() {
        #expect(EnvironmentalSensing.temperature(from: Data([0x00, 0x80])) == nil)
    }

    @Test func decodesHumidity() {
        #expect(EnvironmentalSensing.humidity(from: Data([0xA0, 0x0F])) == 40.0)
    }

    @Test func rejectsWrongLength() {
        #expect(EnvironmentalSensing.co2(from: Data([0x01])) == nil)
        #expect(EnvironmentalSensing.co2(from: Data([0x01, 0x02, 0x03])) == nil)
    }

    @Test func decodesSlicedData() {
        let packet = Data([0x00, 0x8C, 0x03])
        #expect(EnvironmentalSensing.co2(from: packet.dropFirst()) == 908)
    }
}

struct AirQualityTests {
    @Test(arguments: [
        (450, AirQuality.fresh),
        (799, .fresh),
        (800, .stuffy),
        (1199, .stuffy),
        (1200, .openWindow),
    ])
    func thresholds(co2: Int, expected: AirQuality) {
        #expect(AirQuality(co2: co2) == expected)
    }
}

struct ClassroomSimulatorTests {
    @Test func staysInRange() {
        var simulator = ClassroomSimulator()
        for _ in 0..<500 {
            let reading = simulator.next()
            #expect((450...1540).contains(reading.co2 ?? 0))
        }
    }
}
