import Foundation

enum HUDConstants {
    static let eventNotificationName = Notification.Name("com.omeriadon.GlassHUD.worker.sneakPeek")
    static let toggleNotificationName = Notification.Name("com.omeriadon.GlassHUD.worker.toggle")
    static let payloadKey = "data"
    static let toggleKey = "enabled"
    static let workerBundleId = "com.omeriadon.GlassHUDWorker"
}
