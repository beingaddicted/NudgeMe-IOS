import SwiftUI
import SwiftData

struct DeliveryListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DeliveryItem.createdAt, order: .reverse) private var deliveries: [DeliveryItem]
    @State private var showAdd = false
    @State private var showCompleted = false

    private var activeDeliveries: [DeliveryItem] { deliveries.filter { $0.isActive } }
    private var completedDeliveries: [DeliveryItem] { deliveries.filter { !$0.isActive } }

    var body: some View {
        List {
            if deliveries.isEmpty {
                emptyState
            }

            if !activeDeliveries.isEmpty {
                Section("Active") {
                    ForEach(activeDeliveries) { delivery in
                        NavigationLink(destination: DeliveryDetailView(delivery: delivery)) {
                            DeliveryRowView(delivery: delivery)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                modelContext.delete(delivery)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }

            if !completedDeliveries.isEmpty {
                Section("Delivered / Returned (\(completedDeliveries.count))") {
                    ForEach(completedDeliveries) { delivery in
                        NavigationLink(destination: DeliveryDetailView(delivery: delivery)) {
                            DeliveryRowView(delivery: delivery)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                modelContext.delete(delivery)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Deliveries")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showAdd = true } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddDeliveryView()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "shippingbox")
                .font(.system(size: 52))
                .foregroundStyle(.secondary)
            Text("No Deliveries")
                .font(.headline)
            Text("Tap + to track a package")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .listRowBackground(Color.clear)
    }
}

struct DeliveryRowView: View {
    let delivery: DeliveryItem

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(delivery.status.color.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: delivery.status.icon)
                    .foregroundStyle(delivery.status.color)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(delivery.title)
                    .font(.headline)
                    .lineLimit(1)
                Text(delivery.trackingNumber)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(delivery.status.rawValue)
                        .font(.caption2.bold())
                        .foregroundStyle(delivery.status.color)
                    if !delivery.carrier.isEmpty {
                        Text("· \(delivery.carrier)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Spacer()

            if let est = delivery.estimatedDelivery {
                VStack(alignment: .trailing) {
                    Text("ETA")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(est, style: .date)
                        .font(.caption2.bold())
                }
            }
        }
        .padding(.vertical, 4)
    }
}
