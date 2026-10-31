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
        let widget = WidgetPublisher()
        _monitor = State(initialValue: Monitor { reading, isDemo in
            recorder.handle(reading, isDemo: isDemo)
            widget.publish(reading, isDemo: isDemo)
        })
    }

    var body: some Scene {
        WindowGroup {
            ContentView(monitor: monitor)
                .task { await Notifier.requestPermission() }
        }
        .modelContainer(container)
    }
}
