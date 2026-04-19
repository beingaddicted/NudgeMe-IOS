import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var dueItems: [DueItem]
    @Query private var deliveries: [DeliveryItem]
    @State private var showSettings = false
    @State private var showAddDelivery = false
    @State private var showAddDue = false
    @State private var selectedCategory: DueCategory?

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        summaryBanner
                        categoryGrid
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 100)
                }
            }
            .navigationTitle("NudgeMe")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gear")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showAddDue = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showAddDue) {
                AddEditDueItemView(category: nil)
            }
            .navigationDestination(item: $selectedCategory) { cat in
                DueItemListView(category: cat)
            }
            .navigationDestination(for: String.self) { dest in
                if dest == "deliveries" {
                    DeliveryListView()
                }
            }
        }
    }

    private var summaryBanner: some View {
        let overdueCount = dueItems.filter { $0.isOverdue }.count
        let todayCount   = dueItems.filter { $0.isDueToday && !$0.isCompleted }.count

        return Group {
            if overdueCount > 0 || todayCount > 0 {
                HStack(spacing: 16) {
                    if overdueCount > 0 {
                        BannerChip(count: overdueCount, label: "Overdue", color: .red)
                    }
                    if todayCount > 0 {
                        BannerChip(count: todayCount, label: "Due Today", color: .orange)
                    }
                    Spacer()
                }
                .padding(.top, 8)
            }
        }
    }

    private var categoryGrid: some View {
        LazyVGrid(columns: columns, spacing: 16) {
            // Due-item categories
            ForEach(DueCategory.allCases) { cat in
                let pending = dueItems.filter { $0.category == cat && !$0.isCompleted }
                CategoryCardView(
                    icon: cat.icon,
                    title: cat.rawValue,
                    count: pending.count,
                    gradient: cat.gradientColors,
                    badge: urgencyBadge(for: pending)
                ) {
                    selectedCategory = cat
                }
            }

            // Delivery card
            let activeDeliveries = deliveries.filter { $0.isActive }
            DeliveryCardView(count: activeDeliveries.count)
        }
    }

    private func urgencyBadge(for items: [DueItem]) -> String? {
        if items.contains(where: { $0.isOverdue }) { return "!" }
        if items.contains(where: { $0.isDueToday }) { return "Today" }
        if items.contains(where: { $0.isDueTomorrow }) { return "Tomorrow" }
        return nil
    }
}

// MARK: - Subviews

struct BannerChip: View {
    let count: Int
    let label: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Text("\(count)")
                .fontWeight(.bold)
            Text(label)
        }
        .font(.caption)
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(color.gradient, in: Capsule())
    }
}

struct DeliveryCardView: View {
    let count: Int

    var body: some View {
        NavigationLink(value: "deliveries") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "shippingbox.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                    Spacer()
                    if count > 0 {
                        Text("\(count)")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(6)
                            .background(.white.opacity(0.3), in: Circle())
                    }
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Deliveries")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(count == 0 ? "Nothing active" : "\(count) active")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .padding()
            .frame(height: 130)
            .background(
                LinearGradient(colors: [Color(hex: "0f2027"), Color(hex: "2c5364")],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }
}
