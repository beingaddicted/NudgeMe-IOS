import Foundation

// Integrates with AfterShip API (https://www.aftership.com)
// Free tier: 100 trackings/month. Set your API key in app Settings.
final class DeliveryTrackingService {
    static let shared = DeliveryTrackingService()
    private let baseURL = "https://api.aftership.com/v4"
    private let apiKeyStorage = "aftership_api_key"

    private init() {}

    var apiKey: String {
        get { UserDefaults.standard.string(forKey: apiKeyStorage) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: apiKeyStorage) }
    }

    var isConfigured: Bool { !apiKey.isEmpty }

    // Fetch latest tracking info for a delivery
    func fetchTracking(for delivery: DeliveryItem) async throws -> TrackingResponse {
        guard isConfigured else { throw TrackingError.noAPIKey }

        let slug = delivery.carrierSlug.isEmpty ? "_" : delivery.carrierSlug
        let urlString = "\(baseURL)/trackings/\(slug)/\(delivery.trackingNumber)"
        guard let url = URL(string: urlString) else { throw TrackingError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "aftership-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw TrackingError.serverError
        }

        let decoded = try JSONDecoder().decode(AfterShipResponse.self, from: data)
        return parsed(from: decoded)
    }

    // Auto-detect carrier and create tracking on AfterShip
    func addTracking(number: String) async throws -> TrackingResponse {
        guard isConfigured else { throw TrackingError.noAPIKey }

        let urlString = "\(baseURL)/trackings"
        guard let url = URL(string: urlString) else { throw TrackingError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "aftership-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 15
        request.httpBody = try JSONEncoder().encode(["tracking": ["tracking_number": number]])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...201).contains(http.statusCode) else {
            throw TrackingError.serverError
        }

        let decoded = try JSONDecoder().decode(AfterShipResponse.self, from: data)
        return parsed(from: decoded)
    }

    private func parsed(from response: AfterShipResponse) -> TrackingResponse {
        let tracking = response.data.tracking
        let events = (tracking.checkpoints ?? []).map { cp -> TrackingEvent in
            let date = ISO8601DateFormatter().date(from: cp.createdAt ?? "") ?? Date()
            let loc = [cp.city, cp.state, cp.countryName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
            return TrackingEvent(date: date, message: cp.message ?? "", location: loc)
        }

        return TrackingResponse(
            slug: tracking.slug ?? "",
            carrierName: tracking.courierName ?? tracking.slug ?? "",
            status: DeliveryStatus.from(afterShipTag: tracking.tag ?? ""),
            estimatedDelivery: ISO8601DateFormatter().date(from: tracking.expectedDelivery ?? ""),
            events: events.sorted { $0.date > $1.date }
        )
    }
}

struct TrackingResponse {
    let slug: String
    let carrierName: String
    let status: DeliveryStatus
    let estimatedDelivery: Date?
    let events: [TrackingEvent]
}

enum TrackingError: LocalizedError {
    case noAPIKey
    case invalidURL
    case serverError
    case decodingError

    var errorDescription: String? {
        switch self {
        case .noAPIKey:       return "No AfterShip API key configured. Add one in Settings."
        case .invalidURL:     return "Invalid tracking URL."
        case .serverError:    return "Server error. Check tracking number or try again later."
        case .decodingError:  return "Could not parse tracking response."
        }
    }
}

// MARK: - AfterShip JSON Models

private struct AfterShipResponse: Decodable {
    let data: AfterShipData
}

private struct AfterShipData: Decodable {
    let tracking: AfterShipTracking
}

private struct AfterShipTracking: Decodable {
    let slug: String?
    let tag: String?
    let courierName: String?
    let expectedDelivery: String?
    let checkpoints: [AfterShipCheckpoint]?

    enum CodingKeys: String, CodingKey {
        case slug, tag, checkpoints
        case courierName = "courier_name"
        case expectedDelivery = "expected_delivery"
    }
}

private struct AfterShipCheckpoint: Decodable {
    let createdAt: String?
    let message: String?
    let location: String?
    let city: String?
    let state: String?
    let countryName: String?

    enum CodingKeys: String, CodingKey {
        case message, location, city, state
        case createdAt = "created_at"
        case countryName = "country_name"
    }
}
