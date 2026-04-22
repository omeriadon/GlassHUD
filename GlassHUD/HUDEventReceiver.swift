import Foundation
import os

@MainActor
final class HUDEventReceiver {
    private let state: HUDState
    private let center = DistributedNotificationCenter.default()
    private var token: NSObjectProtocol?
    private let logger = Logger(subsystem: "com.omeriadon.GlassHUD", category: "event-receiver")

    init(state: HUDState) {
        self.state = state
    }

    func start() {
        token = center.addObserver(
            forName: HUDConstants.eventNotificationName,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            guard let data = notification.userInfo?[HUDConstants.payloadKey] as? Data else {
                self.logger.error("Missing HUD payload data.")
                return
            }

            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let payload = try JSONDecoder().decode(HUDPayload.self, from: data)
                    if payload.show {
                        self.state.show(payload: payload)
                    } else {
                        self.state.hide()
                    }
                } catch {
                    self.logger.error("Failed to decode HUD payload: \(error.localizedDescription)")
                }
            }
        }
    }

    func stop() {
        if let token {
            center.removeObserver(token)
        }
        token = nil
    }
}
