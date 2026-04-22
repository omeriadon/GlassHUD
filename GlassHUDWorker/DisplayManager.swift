import Foundation
import CoreGraphics
import IOKit

final class DisplayManager {
    func readBrightness() throws -> Double? {
        let info = try CoreBrightnessDiag.readStatusInfo()
        guard let displays = info["CBDisplays"] as? [String: Any] else {
            return nil
        }
        for (_, value) in displays {
            guard let displayInfo = value as? [String: Any],
                  let display = displayInfo["Display"] as? [String: Any],
                  let brightness = display["DisplayServicesBrightness"] as? Double
            else {
                continue
            }
            return brightness
        }
        return nil
    }

    @discardableResult
    func increase() -> Bool {
        adjust(delta: 1.0 / 16.0)
    }

    @discardableResult
    func decrease() -> Bool {
        adjust(delta: -(1.0 / 16.0))
    }

    @discardableResult
    private func adjust(delta: Double) -> Bool {
        guard let current = try? readBrightness() else {
            return false
        }
        let target = max(0.0, min(1.0, current + delta))
        return setBrightness(target)
    }

    @discardableResult
    func setBrightness(_ value: Double) -> Bool {
        setSystemBrightness(Float(max(0.0, min(1.0, value))))
    }

    private func setSystemBrightness(_ value: Float) -> Bool {
        let displayID = CGMainDisplayID()
        if displayServicesSetBrightness(displayID: displayID, value: value) {
            return true
        }
        if let io = ioServiceFor(displayID: displayID) {
            let ok = IODisplaySetFloatParameter(io, 0, kIODisplayBrightnessKey as CFString, value) == kIOReturnSuccess
            IOObjectRelease(io)
            return ok
        }
        return false
    }

    private func displayServicesSetBrightness(displayID: CGDirectDisplayID, value: Float) -> Bool {
        guard let sym = dlsym(DisplayServicesHandle.handle, "DisplayServicesSetBrightness") else {
            return false
        }
        typealias Fn = @convention(c) (CGDirectDisplayID, Float) -> Int32
        let fn = unsafeBitCast(sym, to: Fn.self)
        return fn(displayID, value) == 0
    }

    private func ioServiceFor(displayID: CGDirectDisplayID) -> io_service_t? {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("IODisplayConnect")
        let result = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
        if result != kIOReturnSuccess {
            return nil
        }

        var service: io_service_t?
        while case let current = IOIteratorNext(iterator), current != 0 {
            let info = IODisplayCreateInfoDictionary(current, 0).takeRetainedValue() as NSDictionary
            if let vendorID = info[kDisplayVendorID] as? UInt32,
               let productID = info[kDisplayProductID] as? UInt32
            {
                let vid = CGDisplayVendorNumber(displayID)
                let pid = CGDisplayModelNumber(displayID)
                if vendorID == vid, productID == pid {
                    service = current
                    break
                }
            }
            IOObjectRelease(current)
        }
        IOObjectRelease(iterator)
        return service
    }
}

private enum DisplayServicesHandle {
    static let handle: UnsafeMutableRawPointer? = {
        let paths = [
            "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
            "/System/Library/PrivateFrameworks/DisplayServices.framework/Versions/Current/DisplayServices",
        ]
        for path in paths {
            if let handle = dlopen(path, RTLD_LAZY) {
                return handle
            }
        }
        return nil
    }()
}
