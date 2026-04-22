import Foundation

struct HUDPayload: Codable, Equatable {
    enum EventType: String, Codable {
        case volume
        case brightness
        case backlight
        case mic
    }

    var show: Bool
    var type: EventType
    var value: Double
    var icon: String?
    var isMuted: Bool?
}
