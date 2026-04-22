import Combine
import Foundation

@MainActor
final class HUDSettings: ObservableObject {
    @Published var hudReplacementEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hudReplacementEnabled, forKey: storageKey)
            onToggle?(hudReplacementEnabled)
        }
    }

    var onToggle: ((Bool) -> Void)?
    private let storageKey = "hudReplacementEnabled"

    init() {
        if UserDefaults.standard.object(forKey: storageKey) == nil {
            hudReplacementEnabled = true
        } else {
            hudReplacementEnabled = UserDefaults.standard.bool(forKey: storageKey)
        }
    }
}
