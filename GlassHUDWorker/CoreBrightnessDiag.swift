import Foundation

enum CoreBrightnessDiag {
    static func readStatusInfo() throws -> [String: Any] {
        let data = try ProcessRunner.run("/usr/libexec/corebrightnessdiag", arguments: ["status-info"])
        let trimmed = data.trimmedPlistData()
        let plist = try PropertyListSerialization.propertyList(
            from: trimmed,
            options: [],
            format: nil
        )
        return plist as? [String: Any] ?? [:]
    }
}

private extension Data {
    func trimmedPlistData() -> Data {
        guard let endRange = range(of: Data("</plist>".utf8)) else {
            return self
        }
        return subdata(in: startIndex..<endRange.upperBound)
    }
}
