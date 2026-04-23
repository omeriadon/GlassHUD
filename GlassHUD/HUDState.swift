import Combine
import SwiftUI

@MainActor
final class HUDState: ObservableObject {
    @Published var isVisible = false
    @Published var payload: HUDPayload?

    private var hideTimer: Timer?
    private let hideAnimationDuration: TimeInterval = 0.2

    func show(payload: HUDPayload) {
        if !isVisible {
            withTransaction(Transaction(animation: nil)) {
                self.payload = payload
            }
            isVisible = true
        } else {
            self.payload = payload
        }
        resetHideTimer()
    }

    func hide() {
        isVisible = false
        hideTimer?.invalidate()
        hideTimer = nil

        DispatchQueue.main.asyncAfter(deadline: .now() + hideAnimationDuration) { [weak self] in
            guard let self, !self.isVisible else { return }
            withTransaction(Transaction(animation: nil)) {
                self.payload = nil
            }
        }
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
