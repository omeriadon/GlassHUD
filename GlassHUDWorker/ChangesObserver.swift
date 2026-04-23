import Foundation
import os
import CoreAudio

final class ChangesObserver {
	private let notifier: HUDNotifier
	private let volumeManager: VolumeManager
	private let displayManager: DisplayManager
	private let keyboardManager: KeyboardBacklightManager

	private let logger = Logger(subsystem: "com.omeriadon.GlassHUDWorker", category: "changes")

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
		setupVolumeListener()
		setupBrightnessListeners()

		// Grab current state so we don't trigger on a "zero" diff later
		syncInitialState()

		logger.info("Observers active.")
	}

	/// Stops all distributed notifications.
	/// Note: CoreAudio blocks are generally cleaned up by the OS on process termination,
	/// but we clear the notification observers here to prevent ghost triggers.
	func stop() {
		DistributedNotificationCenter.default().removeObserver(self)
		logger.info("Observers stopped.")
	}

	private func syncInitialState() {
		lastVolume = try? volumeManager.read()
		lastBrightness = try? displayManager.readBrightness()
		lastBacklight = try? keyboardManager.readBrightness()
	}

	// MARK: - Volume (CoreAudio)
	private func setupVolumeListener() {
		var address = AudioObjectPropertyAddress(
			mSelector: kAudioHardwarePropertyDefaultOutputDevice,
			mScope: kAudioObjectPropertyScopeGlobal,
			mElement: kAudioObjectPropertyElementMain
		)

		AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, nil) { [weak self] _, _ in
			// userInteractive QoS ensures this jumps to the front of the CPU line
			DispatchQueue.global(qos: .userInteractive).async {
				self?.handleVolumeChange()
			}
		}
	}

	private func handleVolumeChange() {
		guard let volume = try? volumeManager.read() else { return }

		let payload = HUDPayload(
			show: true,
			type: .volume,
			value: volume.isMuted ? 0 : volume.value,
			icon: nil,
			isMuted: volume.isMuted
		)

		DispatchQueue.main.async {
			self.notifier.post(payload)
			self.lastVolume = volume
		}
	}

	// MARK: - Brightness & Backlight
	private func setupBrightnessListeners() {
		let dist = DistributedNotificationCenter.default()

		// Listen for internal macOS BezelServices events
		dist.addObserver(
			forName: NSNotification.Name("com.apple.BezelServices.BM_BrightnessChanged"),
			object: nil,
			queue: .main
		) { [weak self] _ in
			self?.handleBrightnessChange()
		}

		dist.addObserver(
			forName: NSNotification.Name("com.apple.BezelServices.BM_KbdBrightnessChanged"),
			object: nil,
			queue: .main
		) { [weak self] _ in
			self?.handleBacklightChange()
		}
	}

	private func handleBrightnessChange() {
		guard let val = try? displayManager.readBrightness() else { return }
		let payload = HUDPayload(show: true, type: .brightness, value: val, icon: nil, isMuted: nil)
		notifier.post(payload)
		lastBrightness = val
	}

	private func handleBacklightChange() {
		guard let val = try? keyboardManager.readBrightness() else { return }
		let payload = HUDPayload(show: true, type: .backlight, value: val, icon: nil, isMuted: nil)
		notifier.post(payload)
		lastBacklight = val
	}
}
