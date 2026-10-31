import Foundation
import UserNotifications

/// Decides when to alert: once when CO₂ reaches the open-window level, then
/// not again until the room has aired out below the stuffy level. A room
/// hovering around 1200 ppm gets one alert, not one every few seconds.
struct StaleAirAlarm {
    private var armed = true

    mutating func shouldAlert(co2: Int) -> Bool {
        if co2 < AirQuality.stuffyPPM {
            armed = true
        }
        guard armed, co2 >= AirQuality.openWindowPPM else { return false }
        armed = false
        return true
    }
}

/// Posts the "open a window" notification.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    static func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])
    }

    func postStaleAir(co2: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Time to open a window"
        content.body = "CO₂ has reached \(co2) ppm."
        content.sound = .default
        // Reusing the identifier replaces an older alert instead of stacking.
        let request = UNNotificationRequest(identifier: "stale-air", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    // Show the alert even while Ajar is on screen.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
