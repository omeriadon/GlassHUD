import Combine
import SwiftUI

@MainActor
final class HUDState: ObservableObject {
    @Published var isVisible = false
    @Published var payload: HUDPayload?
    @Published var animateSymbolChanges = true

    private var hideTimer: Timer?

    func show(payload: HUDPayload) {
        let wasVisible = isVisible
        if !wasVisible {
            animateSymbolChanges = false
        }

        self.payload = payload

        if !wasVisible {
            isVisible = true
            DispatchQueue.main.async { [weak self] in
                self?.animateSymbolChanges = true
            }
        }

        resetHideTimer()
    }

    func hide() {
        isVisible = false
        hideTimer?.invalidate()
        hideTimer = nil
    }

    private func resetHideTimer() {
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 1.3, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.hide()
            }
        }
    }
}
