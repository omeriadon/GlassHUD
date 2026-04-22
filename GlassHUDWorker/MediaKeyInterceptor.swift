import AppKit
import Foundation
import os

private let kSystemDefinedEventType = CGEventType(rawValue: 14)!

final class MediaKeyInterceptor {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private let volumeManager: VolumeManager
    private let displayManager: DisplayManager
    private let reassertStop: () -> Void
    private let logger = Logger(subsystem: "com.omeriadon.GlassHUDWorker", category: "media-key-interceptor")

    init(volumeManager: VolumeManager, displayManager: DisplayManager, reassertStop: @escaping () -> Void) {
        self.volumeManager = volumeManager
        self.displayManager = displayManager
        self.reassertStop = reassertStop
    }

    func start() {
        guard eventTap == nil else { return }

        guard AXIsProcessTrusted() else {
            let options: CFDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
            logger.error("Accessibility permission not granted; media key interception disabled.")
            return
        }

        let mask = (1 << kSystemDefinedEventType.rawValue)
        eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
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
            return
        }

        if let eventTap {
            runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
            if let runLoopSource {
                CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
            CGEvent.tapEnable(tap: eventTap, enable: true)
            logger.info("Media key interception started.")
        }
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
        let isRepeat = (stateByte == 0xB)
        guard isPress || isRepeat else {
            return Unmanaged.passUnretained(cgEvent)
        }

        enum NXKeyType: Int {
            case soundUp = 0
            case soundDown = 1
            case brightnessUp = 2
            case brightnessDown = 3
            case mute = 7
        }

        guard let key = NXKeyType(rawValue: keyCode) else {
            return Unmanaged.passUnretained(cgEvent)
        }

        // Keep event-tap callback fast; long work disables the tap and system HUD reappears.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.reassertStop()
            switch key {
            case .soundUp:
                try? self.volumeManager.increase()
            case .soundDown:
                try? self.volumeManager.decrease()
            case .mute:
                if isPress {
                    try? self.volumeManager.toggleMute()
                }
            case .brightnessUp:
                _ = self.displayManager.increase()
            case .brightnessDown:
                _ = self.displayManager.decrease()
            }
        }

        return nil
    }
}
