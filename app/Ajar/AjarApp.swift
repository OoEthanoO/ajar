import SwiftUI

@main
struct AjarApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: ReadingRecord.self)
    }
}
