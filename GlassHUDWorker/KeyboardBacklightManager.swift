import Foundation

final class KeyboardBacklightManager {
    func readBrightness() throws -> Double? {
        let info = try CoreBrightnessDiag.readStatusInfo()
        guard let keyboards = info["CBKeyboards"] as? [String: Any] else {
            return nil
        }
        for (_, value) in keyboards {
            guard let keyboardInfo = value as? [String: Any],
                  let container = keyboardInfo["CBKeyboardBacklightContainer"] as? [String: Any],
                  let brightness = container["KeyboardBacklightBrightness"] as? Double
            else {
                continue
            }
            return brightness
        }
        return nil
    }
}
