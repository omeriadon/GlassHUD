import MaterialView
import SwiftUI

enum HUDOverlayLayout {
	static let contentPadding: CGFloat = 17
	static let cardSize: CGFloat = 260
	static let outerPadding: CGFloat = 20
	static let windowSize: CGFloat = cardSize + (outerPadding * 2)
	static let visibilityAnimationDuration: TimeInterval = 0.2
}

struct HUDOverlayView: View {
	let state: HUDState

	var body: some View {
		ZStack {
			if let payload = state.payload {
				VStack {
					Spacer()

					// Use the value directly from the payload to avoid @State latency
					Image(systemName: iconName(for: payload), variableValue: payload.value.clamped01)
						.symbolRenderingMode(.hierarchical)
						.contentTransition(.symbolEffect(.replace.magic(fallback: .downUp.byLayer)))
						.font(.system(size: 80))
						.frame(height: 190)
						.foregroundStyle(.primary)

					Spacer()

					HUDProgressBar(
						value: payload.value.clamped01, // Bind directly to the source of truth
						animateValueChanges: state.animateSymbolChanges
					)
				}
				.padding(HUDOverlayLayout.contentPadding)
				.frame(width: HUDOverlayLayout.cardSize, height: HUDOverlayLayout.cardSize)
				.background {
					MaterialView(
						effect: HUDMaterialConfiguration.effect,
						state: HUDMaterialConfiguration.state,
						isWindowContentView: HUDMaterialConfiguration.isWindowContentView,
						blendingMode: HUDMaterialConfiguration.blendingMode,
						blendGroup: HUDMaterialConfiguration.blendGroup,
						cornerRadius: HUDMaterialConfiguration.cornerRadius,
						cornerMask: HUDMaterialConfiguration.cornerMask,
						isEmphasized: HUDMaterialConfiguration.isEmphasized,
						maskImage: HUDMaterialConfiguration.maskImage,
						usesContinuousCorners: HUDMaterialConfiguration.usesContinuousCorners,
						scale: HUDMaterialConfiguration.scale,
						reduceTransparencyOverride: HUDMaterialConfiguration.reduceTransparencyOverride,
						increaseContrastOverride: HUDMaterialConfiguration.increaseContrastOverride
					)
				}
				.opacity(state.isVisible ? 1 : 0)
				.blur(radius: state.isVisible ? 0 : 10)
				.scaleEffect(state.isVisible ? 1 : 1.1)
				// Use a tighter animation for visibility to make it feel snappier
				.animation(.spring(duration: 0.15, bounce: 0, blendDuration: 0), value: state.isVisible)
				.padding(HUDOverlayLayout.outerPadding)
			}
		}
	}

	private func iconName(for payload: HUDPayload) -> String {
		switch payload.type {
			case .volume:
				if payload.isMuted == true || payload.value <= 0.01 { return "speaker.slash.fill" }
				if payload.value == 1 { return "horn.blast" }
				return "speaker.wave.3.fill"
			case .brightness:
				if payload.value == 1 { return "sun.max.fill" }
				return payload.value >= 0.5 ? "sun.max" : "sun.min"
			case .backlight:
				return payload.value == 0 ? "minus" : (payload.value < 0.5 ? "light.min" : "light.max")
			case .mic:
				return "mic.fill"
		}
	}
}

private struct HUDProgressBar: View {
	let value: Double
	let animateValueChanges: Bool

	var body: some View {
		ZStack(alignment: .leading) {
			Capsule()
				.fill(Color.primary.opacity(0.15))

			// We use GeometryReader ONLY for the width calculation
			GeometryReader { proxy in
				Capsule()
					.fill(Color.primary)
					.frame(width: max(0, proxy.size.width * value))
				// .snappy is good, but .interactiveSpring is faster for volume sliders
					.animation(animateValueChanges ? .interactiveSpring(response: 0.15, dampingFraction: 0.8) : nil, value: value)
			}
		}
		.frame(height: 22)
	}
}

private extension Double {
	var clamped01: Double {
		min(max(self, 0), 1)
	}
}
