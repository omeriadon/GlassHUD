import SwiftUI

struct HUDOverlayView: View {
	@ObservedObject var state: HUDState

//	@Namespace var namespace

	var body: some View {
		ZStack {
			if let payload = state.payload {
				VStack {
					Spacer()

					Image(systemName: iconName(for: payload))
						.contentTransition(.symbolEffect(.replace.magic(fallback: .downUp.byLayer), options: .nonRepeating))
						.font(.largeTitle.scaled(by: 3))
						.frame(height: 120)
						.foregroundStyle(.primary)

					Spacer()

					HUDProgressBar(value: payload.value.clamped01)
				}
				.padding(20)
				.frame(width: 260, height: 260)
				.glassEffect(.clear, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
//					.glassEffectID("button", in: namespace)
//					.glassEffectTransition(.materialize)
				.blur(radius: state.isVisible ? 0 : 10)
				.opacity(state.isVisible ? 1 : 0)
				.scaleEffect(state.isVisible ? 1 : 1.05)
				.animation(.easeInOut(duration: 0.2), value: state.isVisible)
			}
		}
	}

	private func iconName(for payload: HUDPayload) -> String {
		switch payload.type {
		case .volume:
			if payload.isMuted == true || payload.value <= 0.01 {
				return "speaker.slash.fill"
			}
			if payload.value < 0.35 {
				return "speaker.wave.1.fill"
			}
			if payload.value < 0.7 {
				return "speaker.wave.2.fill"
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
					.fill(Color.white.opacity(0.2))
					.frame(height: 25)
				Capsule()
					.fill(Color.white.opacity(0.85))
					.frame(height: 25)
					.frame(width: max(6, proxy.size.width * value))
					.animation(.snappy(duration: 0.1), value: value)
			}
		}
		.frame(height: 6)
	}
}

private extension Double {
	var clamped01: Double {
		min(max(self, 0), 1)
	}
}
