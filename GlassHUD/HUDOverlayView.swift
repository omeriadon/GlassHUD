import SwiftUI
import MaterialView

enum HUDOverlayLayout {
	static let contentPadding: CGFloat = 17
	static let cardSize: CGFloat = 260
	static let outerPadding: CGFloat = 20
	static let windowSize: CGFloat = cardSize + (outerPadding * 2)
}

struct HUDOverlayView: View {
	@ObservedObject var state: HUDState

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

					HUDProgressBar(value: payload.value.clamped01)
				}
				.padding(HUDOverlayLayout.contentPadding)
				.frame(width: HUDOverlayLayout.cardSize, height: HUDOverlayLayout.cardSize)
//				.glassEffect(
//					.regular,
//					in: RoundedRectangle(cornerRadius: 29, style: .continuous)
//				)
				.background {

					MaterialView(effect: CustomBlurView, cornerRadius: 29)
				}
				.blur(radius: state.isVisible ? 0 : 10)
				.opacity(state.isVisible ? 1 : 0)
				.scaleEffect(state.isVisible ? 1 : 1.05)
				.animation(.easeInOut(duration: 0.2), value: state.isVisible)
				.padding(HUDOverlayLayout.outerPadding)
			}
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
				return "sun.max.fill"

			case .backlight:
				return "keyboard"

			case .mic:
				return "mic.fill"
		}
	}
}

private struct HUDProgressBar: View {
	let value: Double

	var body: some View {
		GeometryReader { proxy in
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.primary.opacity(0.15))
				Capsule()
					.fill(Color.primary)
					.frame(width: max(0, proxy.size.width * value))
					.animation(.snappy(duration: 0.12), value: value)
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
