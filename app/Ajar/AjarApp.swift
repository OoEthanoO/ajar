import SwiftData
import SwiftUI

@main
struct AjarApp: App {
    private let container: ModelContainer
    private let notifier = Notifier()
    @State private var monitor: Monitor

    init() {
        do {
            container = try ModelContainer(for: ReadingRecord.self)
        } catch {
            fatalError("Couldn't open the reading history: \(error)")
        }
        let recorder = Recorder(context: container.mainContext, alert: notifier.postStaleAir)
        _monitor = State(initialValue: Monitor(onReading: recorder.handle))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(monitor: monitor)
                .task { await Notifier.requestPermission() }
        }
        .modelContainer(container)
    }
}
