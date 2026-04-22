import Foundation

struct VolumeState: Equatable {
    let value: Double
    let isMuted: Bool
}

final class VolumeManager {
    private let step = 1.0 / 16.0

    func read() throws -> VolumeState {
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

    func increase() throws {
        try adjust(delta: step)
    }

    func decrease() throws {
        try adjust(delta: -step)
    }

    func toggleMute() throws {
        let state = try read()
        let script = """
        set volume output muted \(state.isMuted ? "false" : "true")
        """
        _ = try ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script])
    }

    private func adjust(delta: Double) throws {
        let state = try read()
        let current = state.isMuted ? 0.0 : state.value
        let target = max(0.0, min(1.0, current + delta))
        let targetPercent = Int((target * 100.0).rounded())
        let script = """
        set volume output volume \(targetPercent)
        set volume output muted false
        """
        _ = try ProcessRunner.run("/usr/bin/osascript", arguments: ["-e", script])
    }
}
