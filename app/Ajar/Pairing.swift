import Foundation

/// A monitor in range while the teacher is choosing one.
struct NearbyMonitor: Identifiable, Equatable {
    /// CoreBluetooth's identifier for the monitor. It stays the same on one
    /// phone, but each phone has its own.
    let id: UUID
    var name: String
    /// Signal strength in dBm, if iOS could measure it.
    var rssi: Int?
    var lastHeard: Date

    /// Signal bars, 0 to 4. The monitor in the same room usually has the most.
    var bars: Int {
        guard let rssi else { return 0 }
        if rssi >= -60 { return 4 }
        if rssi >= -70 { return 3 }
        if rssi >= -80 { return 2 }
        return 1
    }
}

/// The monitors heard recently. They're sorted by name, not signal, so the
/// list holds still under the teacher's finger while signals rise and fall.
struct NearbyMonitors {
    /// A monitor drops off the list when it hasn't been heard for this long.
    var timeout: TimeInterval = 10
    private(set) var list: [NearbyMonitor] = []

    /// Notes an advertisement. Monitors advertise many times a second, so this
    /// returns whether the list looks any different, to save redrawing it.
    @discardableResult
    mutating func hear(_ id: UUID, name: String, rssi: Int?, at date: Date) -> Bool {
        guard let index = list.firstIndex(where: { $0.id == id }) else {
            list.append(NearbyMonitor(id: id, name: name, rssi: rssi, lastHeard: date))
            sort()
            return true
        }
        let before = list[index]
        list[index].name = name
        list[index].rssi = rssi ?? before.rssi
        list[index].lastHeard = date
        let changed = list[index].name != before.name || list[index].bars != before.bars
        sort()
        return changed
    }

    /// Drops monitors that have gone quiet, such as one that was unplugged.
    /// Returns whether any were dropped.
    @discardableResult
    mutating func removeStale(now: Date) -> Bool {
        let count = list.count
        list.removeAll { now.timeIntervalSince($0.lastHeard) > timeout }
        return list.count != count
    }

    private mutating func sort() {
        list.sort { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
    }
}

/// The monitor this phone reads from. It's saved, so Ajar goes back to the
/// same one every time, never to the monitor in the classroom next door.
struct ChosenMonitor: Codable, Equatable {
    let id: UUID
    var name: String

    private static let key = "chosenMonitor"

    static func load(from defaults: UserDefaults = .standard) -> ChosenMonitor? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(ChosenMonitor.self, from: data)
    }

    func save(to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
    }

    static func forget(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}
