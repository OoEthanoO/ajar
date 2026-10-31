import SwiftUI

// Shared by the app and the widget, so both describe the air the same way.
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
