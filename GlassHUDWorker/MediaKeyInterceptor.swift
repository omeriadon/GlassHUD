import AppKit
import Foundation
import os

private let kSystemDefinedEventType = CGEventType(rawValue: 14)!

final class MediaKeyInterceptor {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private let applyQueue = DispatchQueue(label: "com.omeriadon.GlassHUDWorker.media-key-apply", qos: .userInitiated)
    private let volumeManager: VolumeManager
    private let displayManager: DisplayManager
    private let keyboardManager: KeyboardBacklightManager
    private let publish: (HUDPayload) -> Void
    private let reassertStop: () -> Void
    private let logger = Logger(subsystem: "com.omeriadon.GlassHUDWorker", category: "media-key-interceptor")
    private let step = 1.0 / 20.0
    private var volumeState: VolumeState?
    private var brightnessState: Double?
    private var backlightState: Double?
    private var pressedMediaKeys = Set<Int>()

    init(
        volumeManager: VolumeManager,
        displayManager: DisplayManager,
        keyboardManager: KeyboardBacklightManager,
        publish: @escaping (HUDPayload) -> Void,
        reassertStop: @escaping () -> Void
    ) {
        self.volumeManager = volumeManager
        self.displayManager = displayManager
        self.keyboardManager = keyboardManager
        self.publish = publish
        self.reassertStop = reassertStop
    }

    @discardableResult
    func start() -> Bool {
        guard eventTap == nil else { return true }

        guard AXIsProcessTrusted() else {
            let options: CFDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
            logger.error("Accessibility permission not granted; media key interception disabled.")
            return false
        }

        let mask = (1 << kSystemDefinedEventType.rawValue)
        eventTap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, userInfo in
                guard let userInfo else {
                    return Unmanaged.passUnretained(event)
                }
                let interceptor = Unmanaged<MediaKeyInterceptor>.fromOpaque(userInfo).takeUnretainedValue()
                return interceptor.handleTapEvent(type: type, event: event)
            },
            userInfo: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        )

        guard eventTap != nil else {
            logger.error("Failed to create CGEvent tap for media keys.")
            return false
        }

        if let eventTap {
            runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
            if let runLoopSource {
                CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
            CGEvent.tapEnable(tap: eventTap, enable: true)
            logger.info("Media key interception started.")
        }
        seedState()
        return true
    }

    func stop() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        runLoopSource = nil
        eventTap = nil
        logger.info("Media key interception stopped.")
    }

    private func handleTapEvent(type: CGEventType, event cgEvent: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return nil
        }
        return handleSystemDefined(event: cgEvent)
    }

    private func handleSystemDefined(event cgEvent: CGEvent) -> Unmanaged<CGEvent>? {
        guard let event = NSEvent(cgEvent: cgEvent),
              event.type == .systemDefined,
              event.subtype.rawValue == 8
        else {
            return Unmanaged.passUnretained(cgEvent)
        }

        let data1 = event.data1
        let keyCode = (data1 & 0xFFFF_0000) >> 16
        let keyFlags = (data1 & 0x0000_FFFF)
        let stateByte = (keyFlags & 0xFF00) >> 8
        let isPress = (stateByte == 0xA)
        let isRelease = (stateByte == 0xB)

        enum NXKeyType: Int {
            case soundUp = 0
            case soundDown = 1
            case brightnessUp = 2
            case brightnessDown = 3
            case mute = 7
            case illuminationUp = 17
            case illuminationDown = 18
        }

        guard let key = NXKeyType(rawValue: keyCode) else {
            return Unmanaged.passUnretained(cgEvent)
        }

        let shouldConsume: Bool = {
            switch key {
            case .soundUp, .soundDown, .brightnessUp, .brightnessDown, .mute:
                return true
            case .illuminationUp, .illuminationDown:
                return false
            }
        }()

        if isRelease {
            pressedMediaKeys.remove(keyCode)
            return shouldConsume ? nil : Unmanaged.passUnretained(cgEvent)
        }

        guard isPress else {
            return shouldConsume ? nil : Unmanaged.passUnretained(cgEvent)
        }

        // Handle only the first key-down for each key; ignore duplicate down packets.
        if pressedMediaKeys.contains(keyCode) {
            return shouldConsume ? nil : Unmanaged.passUnretained(cgEvent)
        }
        pressedMediaKeys.insert(keyCode)

        // Keep event-tap callback fast; long work disables the tap and system HUD reappears.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.reassertStop()
            switch key {
            case .soundUp:
                self.bumpVolume(direction: .up)
            case .soundDown:
                self.bumpVolume(direction: .down)
            case .mute:
                if isPress {
                    self.toggleMute()
                }
            case .brightnessUp:
                self.bumpBrightness(direction: .up)
            case .brightnessDown:
                self.bumpBrightness(direction: .down)
            case .illuminationUp:
                self.bumpBacklight(direction: .up)
            case .illuminationDown:
                self.bumpBacklight(direction: .down)
            }
        }

        return shouldConsume ? nil : Unmanaged.passUnretained(cgEvent)
    }

    private func seedState() {
        if let volume = try? volumeManager.read() {
            volumeState = volume
        }
        if let brightness = try? displayManager.readBrightness() {
            brightnessState = brightness
        }
        if let backlight = try? keyboardManager.readBrightness() {
            backlightState = backlight
        }
    }

    private enum StepDirection {
        case up
        case down
    }

    private func bumpVolume(direction: StepDirection) {
        var current = volumeState ?? (try? volumeManager.read()) ?? VolumeState(value: 0.5, isMuted: false)
        let base = current.isMuted ? 0.0 : current.value
        let target = snappedStep(from: base, direction: direction)
        current = VolumeState(value: target, isMuted: false)
        volumeState = current
        publish(
            HUDPayload(
                show: true,
                type: .volume,
                value: current.isMuted ? 0 : current.value,
                icon: nil,
                isMuted: current.isMuted
            )
        )
        applyQueue.async { [volumeManager] in
            try? volumeManager.setVolume(target, unmute: true)
        }
    }

    private func toggleMute() {
        var current = volumeState ?? (try? volumeManager.read()) ?? VolumeState(value: 0.5, isMuted: false)
        current = VolumeState(value: current.value, isMuted: !current.isMuted)
        volumeState = current
        publish(
            HUDPayload(
                show: true,
                type: .volume,
                value: current.isMuted ? 0 : current.value,
                icon: nil,
                isMuted: current.isMuted
            )
        )
        applyQueue.async { [volumeManager] in
            try? volumeManager.toggleMute()
        }
    }

    private func bumpBrightness(direction: StepDirection) {
        let base = brightnessState ?? (try? displayManager.readBrightness()) ?? 0.5
        let target = snappedStep(from: base, direction: direction)
        brightnessState = target
        publish(
            HUDPayload(
                show: true,
                type: .brightness,
                value: target,
                icon: nil,
                isMuted: nil
            )
        )
        applyQueue.async { [displayManager] in
            _ = displayManager.setBrightness(target)
        }
    }

    private func bumpBacklight(direction: StepDirection) {
        let base = backlightState ?? (try? keyboardManager.readBrightness()) ?? 0.5
        let target = snappedStep(from: base, direction: direction)
        backlightState = target
        publish(
            HUDPayload(
                show: true,
                type: .backlight,
                value: target,
                icon: nil,
                isMuted: nil
            )
        )
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    private func snappedStep(from value: Double, direction: StepDirection) -> Double {
        let clamped = clamp(value)
        let scaled = clamped / step
        let nearest = round(scaled)
        let epsilon = 0.0001
        let isOnStep = abs(scaled - nearest) < epsilon

        let stepped: Double
        switch direction {
        case .up:
            stepped = isOnStep ? (nearest + 1.0) * step : ceil(scaled) * step
        case .down:
            stepped = isOnStep ? (nearest - 1.0) * step : floor(scaled) * step
        }
        return clamp(stepped)
    }
}
