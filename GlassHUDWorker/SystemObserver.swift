import AppKit
import Foundation

final class SystemObserver: NSObject {
    private let reassertStop: () -> Void
    private let workspaceNotificationCenter = NSWorkspace.shared.notificationCenter
    private var timer: Timer?
    private var retryWorkItems: [DispatchWorkItem] = []
    private var isStarted = false

    init(reassertStop: @escaping () -> Void) {
        self.reassertStop = reassertStop
        super.init()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true

        workspaceNotificationCenter.addObserver(
            self,
            selector: #selector(screenSleepWake(_:)),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        workspaceNotificationCenter.addObserver(
            self,
            selector: #selector(screenSleepWake(_:)),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        workspaceNotificationCenter.addObserver(
            self,
            selector: #selector(handleWake(_:)),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        workspaceNotificationCenter.addObserver(
            self,
            selector: #selector(handleSleep(_:)),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        workspaceNotificationCenter.addObserver(
            self,
            selector: #selector(handleSessionDidBecomeActive(_:)),
            name: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenChange(_:)),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        restartTimer()
        scheduleReassertBurst()
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false

        workspaceNotificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        invalidateTimer()
        cancelPendingRetries()
    }

    @objc private func screenSleepWake(_ notification: Notification) {
        if notification.name == NSWorkspace.screensDidSleepNotification {
            return
        }
        scheduleReassertBurst()
    }

    @objc private func handleWake(_ notification: Notification) {
        restartTimer()
        scheduleReassertBurst()
    }

    @objc private func handleSleep(_ notification: Notification) {
        invalidateTimer()
        cancelPendingRetries()
    }

    @objc private func handleSessionDidBecomeActive(_ notification: Notification) {
        restartTimer()
        scheduleReassertBurst()
    }

    @objc private func handleScreenChange(_ notification: Notification) {
        scheduleReassertBurst()
    }

    private func restartTimer() {
        invalidateTimer()
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            self?.reassertStop()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func invalidateTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func cancelPendingRetries() {
        retryWorkItems.forEach { $0.cancel() }
        retryWorkItems.removeAll()
    }

    private func scheduleReassertBurst() {
        guard isStarted else { return }

        cancelPendingRetries()

        for delay in [0.0, 0.5, 1.5, 4.0] {
            let workItem = DispatchWorkItem { [weak self] in
                guard let self, self.isStarted else { return }
                self.reassertStop()
            }
            retryWorkItems.append(workItem)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        }
    }
}
