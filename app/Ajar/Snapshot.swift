import Foundation

/// The latest reading, shared with the widget. The widget runs as its own
/// process, so the two meet in a shared app group container.
struct Snapshot: Codable, Equatable, Sendable {
    var co2: Int
    var temperature: Double?
    var humidity: Double?
    var date: Date
    var isDemo: Bool

    static let appGroup = "group.com.ethanyanxu.ajar"
    private static let key = "latestSnapshot"

    static func load() -> Snapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.appGroup)?.set(data, forKey: Self.key)
    }
}
