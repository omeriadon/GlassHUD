import Foundation

enum ProcessRunner {
    struct ProcessError: LocalizedError {
        let terminationStatus: Int32
        let output: String

        var errorDescription: String? {
            "Process failed (\(terminationStatus)): \(output)"
        }
    }

    @discardableResult
    static func run(_ executable: String, arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        try process.run()
        process.waitUntilExit()

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        if process.terminationStatus != 0 {
            let output = String(decoding: data, as: UTF8.self)
            throw ProcessError(terminationStatus: process.terminationStatus, output: output)
        }
        return data
    }
}
