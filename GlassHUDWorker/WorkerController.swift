import Foundation
import os

final class WorkerController {
    private let osdManager = OSDUIManager()
    private let notifier = HUDNotifier()
    private let volumeManager = VolumeManager()
    private let displayManager = DisplayManager()
    private let keyboardManager = KeyboardBacklightManager()
    private var usingPollingFallback = false
    private lazy var observer = ChangesObserver(
        notifier: notifier,
        volumeManager: volumeManager,
        displayManager: displayManager,
        keyboardManager: keyboardManager
    )
    private lazy var mediaKeyInterceptor = MediaKeyInterceptor(
        volumeManager: volumeManager,
        displayManager: displayManager,
        keyboardManager: keyboardManager,
        publish: { [weak self] payload in
            self?.notifier.post(payload)
        },
        reassertStop: { [weak self] in
            self?.reassertStop()
        }
    )
    private lazy var systemObserver = SystemObserver(reassertStop: { [weak self] in
        self?.reassertStop()
    })
    private var isEnabled = false
    private let logger = Logger(subsystem: "com.omeriadon.GlassHUDWorker", category: "controller")

    func start() {
        listenForToggle()
        enableReplacement()
    }

    func stop() {
        DistributedNotificationCenter.default().removeObserver(
            self,
            name: HUDConstants.toggleNotificationName,
            object: nil
        )
        disableReplacement()
    }

    private func listenForToggle() {
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleToggle(_:)),
            name: HUDConstants.toggleNotificationName,
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
    }

    @objc private func handleToggle(_ notification: Notification) {
        let enabled = notification.userInfo?[HUDConstants.toggleKey] as? Bool ?? true
        if enabled {
            enableReplacement()
        } else {
            disableReplacement()
        }
    }

    private func enableReplacement() {
        guard !isEnabled else { return }
        isEnabled = true
        reassertStop()
        usingPollingFallback = !mediaKeyInterceptor.start()
        if usingPollingFallback {
            observer.start()
        }
        systemObserver.start()
    }

    private func disableReplacement() {
        guard isEnabled else { return }
        isEnabled = false
        systemObserver.stop()
        if usingPollingFallback {
            observer.stop()
            usingPollingFallback = false
        }
        mediaKeyInterceptor.stop()
        do {
            try osdManager.start()
        } catch {
            logger.error("Failed to start OSDUIHelper: \(error.localizedDescription)")
        }
    }

    private func reassertStop() {
        guard isEnabled else { return }
        do {
            try osdManager.stop()
        } catch {
            logger.error("Failed to stop OSDUIHelper: \(error.localizedDescription)")
        }
    }
}
