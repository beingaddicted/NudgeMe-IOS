import SwiftUI

struct DeliveryDetailView: View {
    @Bindable var delivery: DeliveryItem
    @State private var isRefreshing = false
    @State private var errorMessage: String?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        List {
            statusSection
            infoSection
            if !delivery.trackingEvents.isEmpty {
                eventsSection
            }
        }
        .navigationTitle(delivery.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    refresh()
                } label: {
                    if isRefreshing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(isRefreshing)
            }
        }
        .onAppear {
            if delivery.isActive &&
               (delivery.lastChecked == nil || Date().timeIntervalSince(delivery.lastChecked!) > 1800) {
                refresh()
            }
        }
    }

    private var statusSection: some View {
        Section {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(delivery.status.color.opacity(0.15))
                        .frame(width: 56, height: 56)
                    Image(systemName: delivery.status.icon)
                        .font(.title2)
                        .foregroundStyle(delivery.status.color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(delivery.status.rawValue)
                        .font(.title3.bold())
                        .foregroundStyle(delivery.status.color)
                    if let est = delivery.estimatedDelivery {
                        Text("Est. \(est, style: .date)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if let last = delivery.lastChecked {
                        Text("Updated \(last, style: .relative) ago")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(.vertical, 6)

            if let err = errorMessage {
                Label(err, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .font(.caption)
            }

            if !DeliveryTrackingService.shared.isConfigured {
                Label("Add AfterShip API key in Settings to enable live tracking", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
    }

    private var infoSection: some View {
        Section("Details") {
            LabeledContent("Tracking #", value: delivery.trackingNumber)
            if !delivery.carrier.isEmpty {
                LabeledContent("Carrier", value: delivery.carrier)
            }
            if !delivery.notes.isEmpty {
                LabeledContent("Notes", value: delivery.notes)
            }
        }
    }

    private var eventsSection: some View {
        Section("Tracking History") {
            ForEach(delivery.trackingEvents) { event in
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.message)
                        .font(.subheadline)
                    HStack {
                        if !event.location.isEmpty {
                            Label(event.location, systemImage: "mappin.and.ellipse")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Self.dateFormatter.string(from: event.date))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func refresh() {
        guard DeliveryTrackingService.shared.isConfigured else { return }
        isRefreshing = true
        errorMessage = nil

        Task {
            do {
                let result = try await DeliveryTrackingService.shared.fetchTracking(for: delivery)
                await MainActor.run {
                    let oldStatus = delivery.status
                    delivery.status = result.status
                    delivery.carrier = result.carrierName.isEmpty ? delivery.carrier : result.carrierName
                    delivery.carrierSlug = result.slug.isEmpty ? delivery.carrierSlug : result.slug
                    delivery.estimatedDelivery = result.estimatedDelivery ?? delivery.estimatedDelivery
                    delivery.trackingEvents = result.events
                    delivery.lastChecked = Date()

                    if oldStatus != result.status {
                        NotificationService.shared.scheduleDeliveryUpdate(for: delivery)
                    }
                    isRefreshing = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isRefreshing = false
                }
            }
        }
    }
}
