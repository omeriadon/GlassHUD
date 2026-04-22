import AppKit
import os

final class HUDWorkerController {
    static let shared = HUDWorkerController()

    private let center = DistributedNotificationCenter.default()
    private let logger = Logger(subsystem: "com.omeriadon.GlassHUD", category: "worker-controller")

    func launchIfNeeded() {
        let fallbackURL = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .appendingPathComponent("GlassHUDWorker.app")

        if FileManager.default.fileExists(atPath: fallbackURL.path) {
            openApplication(at: fallbackURL)
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: HUDConstants.workerBundleId) {
            openApplication(at: url)
        } else {
            logger.debug("GlassHUDWorker.app not found in bundle output.")
        }
    }

    func setReplacementEnabled(_ enabled: Bool) {
        launchIfNeeded()
        postToggle(enabled)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.postToggle(enabled)
        }
    }

    private func openApplication(at url: URL) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: configuration, completionHandler: nil)
    }

    private func postToggle(_ enabled: Bool) {
        center.postNotificationName(
            HUDConstants.toggleNotificationName,
            object: nil,
            userInfo: [HUDConstants.toggleKey: enabled],
            deliverImmediately: true
        )
    }
}
