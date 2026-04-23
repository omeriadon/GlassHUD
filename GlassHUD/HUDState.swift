import Combine
import SwiftUI

@MainActor
final class HUDState: ObservableObject {
    @Published var isVisible = false
    @Published var payload: HUDPayload?
    @Published var animateSymbolChanges = true

    private var hideTimer: Timer?
    private var showWorkItem: DispatchWorkItem?
    private var clearPayloadWorkItem: DispatchWorkItem?
    private let clearPayloadDelay: TimeInterval = HUDOverlayLayout.visibilityAnimationDuration + 0.03

    func show(payload: HUDPayload) {
        showWorkItem?.cancel()
        showWorkItem = nil
        clearPayloadWorkItem?.cancel()
        clearPayloadWorkItem = nil

        let wasVisible = isVisible
        if !wasVisible {
            animateSymbolChanges = false
        }
        self.payload = payload

        if !wasVisible {
            let showWorkItem = DispatchWorkItem { [weak self] in
                guard let self, self.payload != nil else { return }
                self.isVisible = true
                DispatchQueue.main.async { [weak self] in
                    self?.animateSymbolChanges = true
                }
            }
            self.showWorkItem = showWorkItem
            DispatchQueue.main.async(execute: showWorkItem)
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
