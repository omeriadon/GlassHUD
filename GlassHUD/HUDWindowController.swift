import AppKit
import Combine
import SwiftUI

final class HUDWindowController {
    private enum Layout {
        static let width: CGFloat = 280
        static let height: CGFloat = 82
        static let topPadding: CGFloat = 18
    }

    private let panel: NSPanel
    private let hostingView: NSHostingView<HUDOverlayView>
    private var cancellables = Set<AnyCancellable>()
    private var screenObserver: NSObjectProtocol?
    private var pinnedScreen: NSScreen?

    init(state: HUDState) {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: Layout.width, height: Layout.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false

        hostingView = NSHostingView(rootView: HUDOverlayView(state: state))
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView
        panel.setContentSize(NSSize(width: Layout.width, height: Layout.height))
        panel.isMovableByWindowBackground = false
        panel.setFrame(targetFrame(for: currentScreen()), display: false)
        panel.orderFrontRegardless()

        state.$isVisible
            .receive(on: RunLoop.main)
            .sink { [weak self] isVisible in
                guard let self else { return }
                if isVisible {
                    if self.pinnedScreen == nil {
                        self.pinnedScreen = self.currentScreen()
                    }
                    self.repositionIfVisible()
                } else {
                    self.pinnedScreen = nil
                }
            }
            .store(in: &cancellables)

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.repositionIfVisible()
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    private func repositionIfVisible() {
        guard panel.isVisible else { return }
        let frame = targetFrame(for: pinnedScreen ?? currentScreen())
        panel.setFrame(frame, display: true)
    }

    private func targetFrame(for screen: NSScreen?) -> NSRect {
        guard let screen else { return panel.frame }
        let x = floor(screen.frame.midX - (Layout.width / 2))
        let y = floor(screen.visibleFrame.maxY - Layout.height - Layout.topPadding)
        return NSRect(x: x, y: y, width: Layout.width, height: Layout.height)
    }

    private func currentScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        if let underMouse = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) }) {
            return underMouse
        }
        return NSScreen.main ?? NSScreen.screens.first
    }
}
