import Foundation
import os

final class ChangesObserver {
    private let notifier: HUDNotifier
    private let volumeManager: VolumeManager
    private let displayManager: DisplayManager
    private let keyboardManager: KeyboardBacklightManager
    private let queue = DispatchQueue(label: "com.omeriadon.GlassHUDWorker.poller", qos: .background)
    private let logger = Logger(subsystem: "com.omeriadon.GlassHUDWorker", category: "changes")

    private var timer: DispatchSourceTimer?
    private var lastVolume: VolumeState?
    private var lastBrightness: Double?
    private var lastBacklight: Double?

    init(
        notifier: HUDNotifier,
        volumeManager: VolumeManager = VolumeManager(),
        displayManager: DisplayManager = DisplayManager(),
        keyboardManager: KeyboardBacklightManager = KeyboardBacklightManager()
    ) {
        self.notifier = notifier
        self.volumeManager = volumeManager
        self.displayManager = displayManager
        self.keyboardManager = keyboardManager
    }

    func start() {
        guard timer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(200))
        timer.setEventHandler { [weak self] in
            self?.poll()
        }
        timer.resume()
        self.timer = timer
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }

    private func poll() {
        do {
            let volume = try volumeManager.read()
            if shouldEmitVolume(volume) {
                let payload = HUDPayload(
                    show: true,
                    type: .volume,
                    value: volume.isMuted ? 0 : volume.value,
                    icon: nil,
                    isMuted: volume.isMuted
                )
                notifier.post(payload)
                lastVolume = volume
            }
        } catch {
            logger.error("Volume read failed: \(error.localizedDescription)")
        }

        do {
            if let brightness = try displayManager.readBrightness(),
               shouldEmitValue(brightness, lastValue: lastBrightness) {
                let payload = HUDPayload(
                    show: true,
                    type: .brightness,
                    value: brightness,
                    icon: nil,
                    isMuted: nil
                )
                notifier.post(payload)
                lastBrightness = brightness
            }
        } catch {
            logger.error("Display brightness read failed: \(error.localizedDescription)")
        }

        do {
            if let backlight = try keyboardManager.readBrightness(),
               shouldEmitValue(backlight, lastValue: lastBacklight) {
                let payload = HUDPayload(
                    show: true,
                    type: .backlight,
                    value: backlight,
                    icon: nil,
                    isMuted: nil
                )
                notifier.post(payload)
                lastBacklight = backlight
            }
        } catch {
            logger.error("Keyboard backlight read failed: \(error.localizedDescription)")
        }
    }

    private func shouldEmitVolume(_ newValue: VolumeState) -> Bool {
        guard let lastVolume else {
            return true
        }
        if lastVolume.isMuted != newValue.isMuted {
            return true
        }
        return abs(lastVolume.value - newValue.value) >= 0.05
    }

    private func shouldEmitValue(_ newValue: Double, lastValue: Double?) -> Bool {
        guard let lastValue else {
            return true
        }
        return abs(lastValue - newValue) >= 0.05
    }
}
