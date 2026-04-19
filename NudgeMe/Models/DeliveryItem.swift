import SwiftData
import Foundation
import SwiftUI

enum DeliveryStatus: String, Codable, CaseIterable {
    case pending         = "Pending"
    case infoReceived    = "Info Received"
    case inTransit       = "In Transit"
    case outForDelivery  = "Out for Delivery"
    case delivered       = "Delivered"
    case failed          = "Attempt Failed"
    case returned        = "Returned"
    case exception       = "Exception"

    var icon: String {
        switch self {
        case .pending:        return "clock.fill"
        case .infoReceived:   return "info.circle.fill"
        case .inTransit:      return "shippingbox.fill"
        case .outForDelivery: return "bicycle"
        case .delivered:      return "checkmark.circle.fill"
        case .failed:         return "xmark.circle.fill"
        case .returned:       return "arrow.uturn.left.circle.fill"
        case .exception:      return "exclamationmark.triangle.fill"
        }
    }

    var color: Color {
        switch self {
        case .pending:        return .gray
        case .infoReceived:   return .blue
        case .inTransit:      return .orange
        case .outForDelivery: return Color(hex: "00b894")
        case .delivered:      return .green
        case .failed:         return .red
        case .returned:       return .purple
        case .exception:      return .red
        }
    }

    static func from(afterShipTag tag: String) -> DeliveryStatus {
        switch tag {
        case "Pending":         return .pending
        case "InfoReceived":    return .infoReceived
        case "InTransit":       return .inTransit
        case "OutForDelivery":  return .outForDelivery
        case "Delivered":       return .delivered
        case "AttemptFail":     return .failed
        case "Exception":       return .exception
        case "Expired":         return .returned
        default:                return .inTransit
        }
    }
}

struct TrackingEvent: Codable, Identifiable {
    var id: UUID
    let date: Date
    let message: String
    let location: String

    init(date: Date, message: String, location: String) {
        self.id = UUID()
        self.date = date
        self.message = message
        self.location = location
    }
}

@Model
final class DeliveryItem {
    var id: UUID
    var title: String
    var trackingNumber: String
    var carrier: String
    var carrierSlug: String
    var statusRaw: String
    var estimatedDelivery: Date?
    var lastChecked: Date?
    var eventsData: Data
    var createdAt: Date
    var notes: String

    var status: DeliveryStatus {
        get { DeliveryStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }

    var trackingEvents: [TrackingEvent] {
        get { (try? JSONDecoder().decode([TrackingEvent].self, from: eventsData)) ?? [] }
        set { eventsData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    init(title: String, trackingNumber: String, carrier: String = "", carrierSlug: String = "", notes: String = "") {
        self.id = UUID()
        self.title = title
        self.trackingNumber = trackingNumber
        self.carrier = carrier
        self.carrierSlug = carrierSlug
        self.statusRaw = DeliveryStatus.pending.rawValue
        self.eventsData = Data()
        self.createdAt = Date()
        self.notes = notes
    }

    var isActive: Bool {
        switch status {
        case .delivered, .returned: return false
        default: return true
        }
    }
}
