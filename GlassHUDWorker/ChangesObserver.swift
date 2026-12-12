import Foundation
import os
import CoreAudio
import AudioToolbox // Essential for audio property constants
import ApplicationServices
import IOKit
import CoreGraphics

final class ChangesObserver {
	private let notifier: HUDNotifier
	private let logger = Logger(subsystem: "com.omeriadon.GlassHUDWorker", category: "changes")

	// Internal hardware clients
	private let keyboardClient = KeyboardBrightnessClient()

	init(notifier: HUDNotifier) {
		self.notifier = notifier
	}

	func start() {
		setupVolumeListener()
		setupBrightnessListeners()
		logger.info("Hardware observers started using low-level APIs.")
	}

	func stop() {
		DistributedNotificationCenter.default().removeObserver(self)
	}

	// MARK: - Volume (CoreAudio)
	private func setupVolumeListener() {
		var address = AudioObjectPropertyAddress(
			mSelector: kAudioHardwarePropertyDefaultOutputDevice,
			mScope: kAudioObjectPropertyScopeGlobal,
			mElement: kAudioObjectPropertyElementMain
		)

		AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, nil) { [weak self] _, _ in
			DispatchQueue.global(qos: .userInteractive).async {
				self?.handleVolumeChange()
			}
		}
	}

	private func handleVolumeChange() {
		let volumeData = getSystemVolume()
		let payload = HUDPayload(
			show: true,
			type: .volume,
			value: Double(volumeData.value),
			icon: nil,
			isMuted: volumeData.isMuted
		)

		DispatchQueue.main.async {
			self.notifier.post(payload)
		}
	}

	// MARK: - Brightness & Backlight Listeners
	private func setupBrightnessListeners() {
		let dist = DistributedNotificationCenter.default()

		// Screen Brightness
		dist.addObserver(forName: NSNotification.Name("com.apple.BezelServices.BM_BrightnessChanged"), object: nil, queue: .main) { [weak self] _ in
			guard let self = self else { return }
			if let val = self.getCurrentScreenBrightness() {
				self.sendPayload(type: .brightness, value: val.doubleValue)
			}
		}

		// Keyboard Backlight
		dist.addObserver(forName: NSNotification.Name("com.apple.BezelServices.BM_KbdBrightnessChanged"), object: nil, queue: .main) { [weak self] _ in
			guard let self = self else { return }
			if let val = self.keyboardClient.currentBrightness() {
				self.sendPayload(type: .backlight, value: Double(val))
			}
		}
	}

	private func sendPayload(type: HUDPayload.EventType, value: Double) {
		let payload = HUDPayload(show: true, type: type, value: value, icon: nil, isMuted: nil)
		DispatchQueue.main.async {
			self.notifier.post(payload)
		}
	}

	// MARK: - Private Hardware Logic

	private func getCurrentScreenBrightness() -> NSNumber? {
		var b: Float = 0
		if displayServicesGetBrightness(displayID: CGMainDisplayID(), out: &b) {
			return NSNumber(value: b)
		}
		if let io = ioServiceFor(displayID: CGMainDisplayID()) {
			var level: Float = 0
			if IODisplayGetFloatParameter(io, 0, kIODisplayBrightnessKey as CFString, &level) == kIOReturnSuccess {
				IOObjectRelease(io)
				return NSNumber(value: level)
			}
			IOObjectRelease(io)
		}
		return nil
	}

	private func getSystemVolume() -> (value: Float, isMuted: Bool) {
		var defaultDeviceID = AudioObjectID(0)
		var address = AudioObjectPropertyAddress(
			mSelector: kAudioHardwarePropertyDefaultOutputDevice,
			mScope: kAudioObjectPropertyScopeGlobal,
			mElement: kAudioObjectPropertyElementMain
		)
		var size = UInt32(MemoryLayout<AudioObjectID>.size)
		AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &defaultDeviceID)

		var volume: Float = 0
		// FIXED: Using kAudioDevicePropertyVolumeScalar from CoreAudio
		var volumeAddress = AudioObjectPropertyAddress(
			mSelector: kAudioDevicePropertyVolumeScalar,
			mScope: kAudioObjectPropertyScopeOutput,
			mElement: kAudioObjectPropertyElementMain
		)
		size = UInt32(MemoryLayout<Float>.size)
		AudioObjectGetPropertyData(defaultDeviceID, &volumeAddress, 0, nil, &size, &volume)

		var muted: UInt32 = 0
		var muteAddress = AudioObjectPropertyAddress(
			mSelector: kAudioDevicePropertyMute,
			mScope: kAudioObjectPropertyScopeOutput,
			mElement: kAudioObjectPropertyElementMain
		)
		size = UInt32(MemoryLayout<UInt32>.size)
		AudioObjectGetPropertyData(defaultDeviceID, &muteAddress, 0, nil, &size, &muted)

		return (volume, muted != 0)
	}

	// MARK: - DisplayServices Bridging
	private func displayServicesGetBrightness(displayID: CGDirectDisplayID, out: inout Float) -> Bool {
		guard let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
			  let sym = dlsym(handle, "DisplayServicesGetBrightness") else { return false }

		typealias Fn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
		let fn = unsafeBitCast(sym, to: Fn.self)
		var tmp: Float = 0
		let r = fn(displayID, &tmp)
		if r == 0 { out = tmp; return true }
		return false
	}

	private func ioServiceFor(displayID: CGDirectDisplayID) -> io_service_t? {
		var iterator: io_iterator_t = 0
		guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == kIOReturnSuccess else { return nil }
		defer { IOObjectRelease(iterator) }

		while case let service = IOIteratorNext(iterator), service != 0 {
			let info = IODisplayCreateInfoDictionary(service, 0).takeRetainedValue() as NSDictionary
			if let vendorID = info[kDisplayVendorID] as? UInt32,
			   let productID = info[kDisplayProductID] as? UInt32,
			   vendorID == CGDisplayVendorNumber(displayID),
			   productID == CGDisplayModelNumber(displayID) {
				return service
			}
			IOObjectRelease(service)
		}
		return nil
	}

	// MARK: - Keyboard Backlight Implementation
	private class KeyboardBrightnessClient {
		private var clientInstance: NSObject?
		private let getSelector = NSSelectorFromString("brightnessForKeyboard:")

		init() {
			let path = "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"
			if let bundle = Bundle(path: path), bundle.load() {
				if let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type {
					clientInstance = cls.init()
				}
			}
		}

		func currentBrightness() -> Float? {
			guard let clientInstance = clientInstance,
				  let cls = object_getClass(clientInstance),
				  let method = class_getInstanceMethod(cls, getSelector) else { return nil }

			let imp = method_getImplementation(method)
			typealias Fn = @convention(c) (NSObject, Selector, UInt64) -> Float
			let fn = unsafeBitCast(imp, to: Fn.self)
			return fn(clientInstance, getSelector, 1)
		}
	}
}
