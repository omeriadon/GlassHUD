import SwiftUI

struct HUDOverlayView: View {
    @ObservedObject var state: HUDState

    var body: some View {
        if let payload = state.payload, state.isVisible {
            VStack(spacing: 12) {
                Image(systemName: iconName(for: payload))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary)
                HUDProgressBar(value: payload.value.clamped01)
            }
            .padding(12)
            .frame(width: 260)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.15), lineWidth: 1)
            )
            .shadow(radius: 12)
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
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
                Capsule()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: max(6, proxy.size.width * value))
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
