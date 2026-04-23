import SwiftUI
import MaterialView

enum HUDOverlayLayout {
	static let contentPadding: CGFloat = 17
	static let cardSize: CGFloat = 260
	static let outerPadding: CGFloat = 20
	static let windowSize: CGFloat = cardSize + (outerPadding * 2)
	static let visibilityAnimationDuration: TimeInterval = 0.2
}

struct HUDOverlayView: View {
	@ObservedObject var state: HUDState
	@State private var displayedProgress: Double = 0

	var body: some View {
		ZStack {
			if let payload = state.payload {
				VStack {
					Spacer()

					Image(systemName: iconName(for: payload), variableValue: payload.value.clamped01)
						.symbolRenderingMode(.hierarchical)
						.contentTransition(.symbolEffect(.replace.magic(fallback: .downUp.byLayer)))
						.font(.system(size: 80))
						.frame(height: 190)
						.foregroundStyle(.primary)

					Spacer()

					HUDProgressBar(
						value: displayedProgress,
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
				.animation(.easeInOut(duration: HUDOverlayLayout.visibilityAnimationDuration), value: state.isVisible)
				.padding(HUDOverlayLayout.outerPadding)
			}
		}
		.onAppear {
			if let payload = state.payload {
				displayedProgress = payload.value.clamped01
			}
		}
		.onChange(of: state.payload?.value) { _, newValue in
			guard let newValue else { return }
			displayedProgress = newValue.clamped01
		}
	}

	private func iconName(for payload: HUDPayload) -> String {
		switch payload.type {
			case .volume:
				if payload.isMuted == true || payload.value <= 0.01 {
					return "speaker.slash.fill"
				} else if payload.value == 1 {
					return "horn.blast"
				}
				return "speaker.wave.3.fill"

			case .brightness:
				if payload.value  == 1 {
					return "sun.max.fill"
				} else if payload.value >= 0.5 {
					return "sun.max"
				} else if payload.value == 0 {
					return "circle"
				}
				return "sun.min"

			case .backlight:
				if payload.value == 0 {
					return "minus"
				} else if payload.value < 0.5 {
					return "light.min"
				}
				return "light.max"

			case .mic:
				return "mic.fill"
		}
	}
}

private struct HUDProgressBar: View {
	let value: Double
	let animateValueChanges: Bool

	var body: some View {
		GeometryReader { proxy in
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.primary.opacity(0.15))
				Capsule()
					.fill(Color.primary)
					.frame(width: max(0, proxy.size.width * value))
					.animation(animateValueChanges ? .snappy(duration: 0.12) : nil, value: value)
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
