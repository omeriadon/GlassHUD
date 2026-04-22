import AppKit
import Combine
import SwiftUI

final class HUDWindowController {
    private let panel: NSPanel
    private var cancellables = Set<AnyCancellable>()
    private var screenObserver: NSObjectProtocol?

    init(state: HUDState) {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 76),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false

        panel.contentView = NSHostingView(rootView: HUDOverlayView(state: state))
        panel.orderOut(nil)

        state.$isVisible
            .receive(on: RunLoop.main)
            .sink { [weak self] isVisible in
                guard let self else { return }
                if isVisible {
                    self.updatePosition()
                    self.panel.orderFrontRegardless()
                } else {
                    self.panel.orderOut(nil)
                }
            }
            .store(in: &cancellables)

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updatePosition()
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    private func updatePosition() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let padding: CGFloat = 28
        let size = panel.frame.size
        let x = screen.frame.midX - (size.width / 2)
        let y = screen.frame.maxY - size.height - padding
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
