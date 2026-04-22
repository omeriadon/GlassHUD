import Foundation

final class OSDUIManager {
    private let label = "com.apple.OSDUIHelper"
    private let plistPath = "/System/Library/LaunchAgents/com.apple.OSDUIHelper.plist"
    private var didBootout = false

    func stop() throws {
        let uid = getuid()

        do {
            _ = try ProcessRunner.run(
                "/bin/launchctl",
                arguments: ["bootout", "gui/\(uid)/\(label)"]
            )
            didBootout = true
            return
        } catch let error as ProcessRunner.ProcessError {
            if isExpectedBootoutFailure(error.output) {
                didBootout = true
                return
            }
        }

        // Fallback for systems where bootout is denied or behaves inconsistently.
        _ = try ProcessRunner.run(
            "/bin/launchctl",
            arguments: ["kickstart", "gui/\(uid)/\(label)"]
        )
        usleep(500_000)
        do {
            _ = try ProcessRunner.run("/usr/bin/killall", arguments: ["-STOP", "OSDUIHelper"])
        } catch {
            usleep(300_000)
            _ = try ProcessRunner.run("/usr/bin/killall", arguments: ["-STOP", "OSDUIHelper"])
        }
    }

    func start() throws {
        let uid = getuid()
        if didBootout {
            do {
                _ = try ProcessRunner.run(
                    "/bin/launchctl",
                    arguments: ["bootstrap", "gui/\(uid)", plistPath]
                )
            } catch let error as ProcessRunner.ProcessError {
                guard !isExpectedBootstrapFailure(error.output) else {
                    didBootout = false
                    _ = try ProcessRunner.run(
                        "/bin/launchctl",
                        arguments: ["kickstart", "gui/\(uid)/\(label)"]
                    )
                    return
                }
                throw error
            }

            didBootout = false
            _ = try ProcessRunner.run(
                "/bin/launchctl",
                arguments: ["kickstart", "gui/\(uid)/\(label)"]
            )
            return
        }

        _ = try ProcessRunner.run("/usr/bin/killall", arguments: ["-9", "OSDUIHelper"])
    }

    private func isExpectedBootoutFailure(_ output: String) -> Bool {
        let lower = output.lowercased()
        return lower.contains("could not find service")
            || lower.contains("no such process")
            || lower.contains("service not found")
    }

    private func isExpectedBootstrapFailure(_ output: String) -> Bool {
        let lower = output.lowercased()
        return lower.contains("service already loaded")
            || lower.contains("already loaded")
    }
}
