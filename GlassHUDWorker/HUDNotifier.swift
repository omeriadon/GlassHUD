import Foundation
import os

final class HUDNotifier {
    private let center = DistributedNotificationCenter.default()
    private let logger = Logger(subsystem: "com.omeriadon.GlassHUDWorker", category: "notifier")

    func post(_ payload: HUDPayload) {
        do {
            let data = try JSONEncoder().encode(payload)
            center.postNotificationName(
                HUDConstants.eventNotificationName,
                object: nil,
                userInfo: [HUDConstants.payloadKey: data],
                deliverImmediately: true
            )
        } catch {
            logger.error("Failed to encode HUD payload: \(error.localizedDescription)")
        }
    }
}
