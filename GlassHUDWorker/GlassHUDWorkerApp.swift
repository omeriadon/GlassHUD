import SwiftUI

@main
struct GlassHUDWorkerApp: App {
    @NSApplicationDelegateAdaptor(WorkerAppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
