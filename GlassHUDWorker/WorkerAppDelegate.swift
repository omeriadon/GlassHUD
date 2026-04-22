import AppKit

final class WorkerAppDelegate: NSObject, NSApplicationDelegate {
    private let controller = WorkerController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
    }
}
