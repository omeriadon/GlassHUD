import Foundation
import Observation

@MainActor
@Observable
final class HUDState {
    var isVisible = false
    var payload: HUDPayload?
    var animateSymbolChanges = true

    private var hideTimer: Timer?
    private var showWorkItem: DispatchWorkItem?
    private var clearPayloadWorkItem: DispatchWorkItem?
    private let clearPayloadDelay: TimeInterval = HUDOverlayLayout.visibilityAnimationDuration + 0.03

	func show(payload: HUDPayload) {
		// ... cancel logic ...
		let wasVisible = isVisible
		self.payload = payload

		if !wasVisible {
			self.isVisible = true // Set immediately
			self.animateSymbolChanges = false
			// Then flip animation back on after this frame
			DispatchQueue.main.async { self.animateSymbolChanges = true }
		}
		resetHideTimer()
	}

    func hide() {
        showWorkItem?.cancel()
        showWorkItem = nil
        isVisible = false
        hideTimer?.invalidate()
        hideTimer = nil

        let clearPayloadWorkItem = DispatchWorkItem { [weak self] in
            guard let self, !self.isVisible else { return }
            self.payload = nil
        }
        self.clearPayloadWorkItem = clearPayloadWorkItem
        DispatchQueue.main.asyncAfter(deadline: .now() + clearPayloadDelay, execute: clearPayloadWorkItem)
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
