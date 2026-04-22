import AudioToolbox
import Foundation

struct VolumeState: Equatable {
    let value: Double
    let isMuted: Bool
}

final class VolumeManager {
    private let step = 1.0 / 20.0

    func read() throws -> VolumeState {
        if let state = try readFromCoreAudio() {
            return state
        }
        return try readFromAppleScript()
    }

    func increase() throws {
        try adjust(delta: step)
    }

    func decrease() throws {
        try adjust(delta: -step)
    }

    func toggleMute() throws {
        if let current = try readFromCoreAudio(), try setMuteCoreAudio(!current.isMuted) {
            return
        }
        let state = try readFromAppleScript()
        let script = """
        set volume output muted \(state.isMuted ? "false" : "true")
        """
        _ = try ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script])
    }

    func setVolume(_ value: Double, unmute: Bool = true) throws {
        let target = max(0.0, min(1.0, value))
        if try setVolumeCoreAudio(target) {
            if unmute {
                _ = try setMuteCoreAudio(false)
            }
            return
        }
        let targetPercent = Int((target * 100.0).rounded())
        let script = """
        set volume output volume \(targetPercent)
        \(unmute ? "set volume output muted false" : "")
        """
        _ = try ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script])
    }

    private func adjust(delta: Double) throws {
        let state = try read()
        let current = state.isMuted ? 0.0 : state.value
        let target = max(0.0, min(1.0, current + delta))
        try setVolume(target, unmute: true)
    }

    private func readFromAppleScript() throws -> VolumeState {
        let script = """
        set o to output volume of (get volume settings)
        set m to output muted of (get volume settings)
        return (o as string) & "," & (m as string)
        """
        let data = try ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script])
        let output = String(decoding: data, as: UTF8.self)
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ",", maxSplits: 1).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let volumeString = parts.first, let volumeValue = Double(volumeString) else {
            throw ProcessRunner.ProcessError(terminationStatus: -1, output: output)
        }
        let muted = parts.count > 1 ? parts[1].lowercased().contains("true") : false
        return VolumeState(value: volumeValue / 100.0, isMuted: muted)
    }

    private func readFromCoreAudio() throws -> VolumeState? {
        let deviceID = try defaultOutputDeviceID()
        guard let volume = try readScalarVolume(deviceID: deviceID) else {
            return nil
        }
        let muted = (try readMute(deviceID: deviceID)) ?? false
        return VolumeState(value: Double(volume), isMuted: muted)
    }

    private func defaultOutputDeviceID() throws -> AudioDeviceID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr, deviceID != 0 else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return deviceID
    }

    private func readScalarVolume(deviceID: AudioDeviceID) throws -> Float32? {
        try readPropertyFloat32(
            deviceID: deviceID,
            selector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume
        )
    }

    private func setVolumeCoreAudio(_ value: Double) throws -> Bool {
        let deviceID = try defaultOutputDeviceID()
        let scalar = Float32(max(0.0, min(1.0, value)))
        return try setPropertyFloat32(
            deviceID: deviceID,
            selector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            value: scalar
        )
    }

    private func readMute(deviceID: AudioDeviceID) throws -> Bool? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return nil }

        var mute: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &mute)
        guard status == noErr else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return mute != 0
    }

    private func setMuteCoreAudio(_ muted: Bool) throws -> Bool {
        let deviceID = try defaultOutputDeviceID()
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return false }

        var value: UInt32 = muted ? 1 : 0
        let status = AudioObjectSetPropertyData(
            deviceID,
            &address,
            0,
            nil,
            UInt32(MemoryLayout<UInt32>.size),
            &value
        )
        guard status == noErr else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return true
    }

    private func readPropertyFloat32(deviceID: AudioDeviceID, selector: AudioObjectPropertySelector) throws -> Float32? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return nil }

        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &value)
        guard status == noErr else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return value
    }

    private func setPropertyFloat32(deviceID: AudioDeviceID, selector: AudioObjectPropertySelector, value: Float32) throws -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return false }

        var writable = DarwinBoolean(false)
        let writableStatus = AudioObjectIsPropertySettable(deviceID, &address, &writable)
        guard writableStatus == noErr, writable.boolValue else { return false }

        var mutableValue = value
        let status = AudioObjectSetPropertyData(
            deviceID,
            &address,
            0,
            nil,
            UInt32(MemoryLayout<Float32>.size),
            &mutableValue
        )
        guard status == noErr else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return true
    }
}
