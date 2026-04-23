import AppKit
import Observation
import SwiftUI

final class HUDWindowController {
	private enum Layout {
		static let width: CGFloat = HUDOverlayLayout.windowSize
		static let height: CGFloat = HUDOverlayLayout.windowSize
		static let hideAnimationDuration: TimeInterval = HUDOverlayLayout.visibilityAnimationDuration
	}

	private let state: HUDState
	private let panel: NSPanel
	private let hostingView: NSHostingView<HUDOverlayView>
	private var screenObserver: NSObjectProtocol?
	private var pinnedScreen: NSScreen?
	private var hideWorkItem: DispatchWorkItem?

	init(state: HUDState) {
		self.state = state

		final class KeyablePanel: NSPanel {
			override var canBecomeKey: Bool {
				true
			}

			override var canBecomeMain: Bool {
				true
			}
		}

		panel = KeyablePanel(
			contentRect: NSRect(x: 0, y: 0, width: Layout.width, height: Layout.height),
			styleMask: [.borderless, .nonactivatingPanel],
			backing: .buffered,
			defer: false
		)

		panel.isFloatingPanel = true
		panel.level = NSWindow.Level(rawValue: 10000)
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

		applyVisibilityState(isVisible: state.isVisible)
		startVisibilityObservation()

		screenObserver = NotificationCenter.default.addObserver(
			forName: NSApplication.didChangeScreenParametersNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			self?.repositionIfVisible()
		}
	}

	deinit {
		hideWorkItem?.cancel()
		if let screenObserver {
			NotificationCenter.default.removeObserver(screenObserver)
		}
	}

	private func reposition() {
		let frame = targetFrame(for: pinnedScreen ?? currentScreen())
		panel.setFrame(frame, display: true)
	}

	private func startVisibilityObservation() {
		withObservationTracking {
			_ = state.isVisible
		} onChange: { [weak self] in
			DispatchQueue.main.async { [weak self] in
				guard let self else { return }
				self.applyVisibilityState(isVisible: self.state.isVisible)
				self.startVisibilityObservation()
			}
		}
	}

	private func applyVisibilityState(isVisible: Bool) {
		if isVisible {
			hideWorkItem?.cancel()
			hideWorkItem = nil

			if pinnedScreen == nil {
				pinnedScreen = currentScreen()
			}

			DispatchQueue.main.async {
				self.reposition()
				self.panel.orderFrontRegardless()
			}
		} else {
			pinnedScreen = nil
			let hideWorkItem = DispatchWorkItem { [weak self] in
				guard let self, !self.state.isVisible else { return }
				self.panel.orderOut(nil)
			}
			self.hideWorkItem = hideWorkItem
			DispatchQueue.main.asyncAfter(
				deadline: .now() + Layout.hideAnimationDuration,
				execute: hideWorkItem
			)
		}
	}

	private func repositionIfVisible() {
		guard panel.isVisible else { return }
		reposition()
	}

	private func targetFrame(for screen: NSScreen?) -> NSRect {
		guard let screen else { return panel.frame }
		let visibleFrame = screen.visibleFrame
		let x = floor(visibleFrame.midX - (Layout.width / 2))
		let y = floor(visibleFrame.midY - (Layout.height / 2))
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
