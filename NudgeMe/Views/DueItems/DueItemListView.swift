import SwiftUI
import SwiftData

struct DueItemListView: View {
    let category: DueCategory

    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [DueItem]
    @State private var showAdd = false
    @State private var editItem: DueItem?
    @State private var showCompleted = false

    private var items: [DueItem] {
        allItems
            .filter { $0.category == category }
            .sorted { $0.dueDate < $1.dueDate }
    }

    private var pendingItems: [DueItem] { items.filter { !$0.isCompleted } }
    private var completedItems: [DueItem] { items.filter { $0.isCompleted } }

    var body: some View {
        List {
            if pendingItems.isEmpty && completedItems.isEmpty {
                emptyState
            }

            if !pendingItems.isEmpty {
                Section("Pending") {
                    ForEach(pendingItems) { item in
                        DueItemRowView(item: item)
                            .contentShape(Rectangle())
                            .onTapGesture { editItem = item }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    delete(item)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    markDone(item)
                                } label: {
                                    Label("Done", systemImage: "checkmark.circle.fill")
                                }
                                .tint(.green)
                            }
                    }
                }
            }

            if !completedItems.isEmpty {
                Section {
                    ForEach(completedItems) { item in
                        DueItemRowView(item: item)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) { delete(item) } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button {
                                    markDone(item) // toggles back
                                } label: {
                                    Label("Undo", systemImage: "arrow.uturn.backward")
                                }
                                .tint(.orange)
                            }
                    }
                } header: {
                    Text("Completed (\(completedItems.count))")
                }
            }
        }
        .navigationTitle(category.rawValue)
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
            AddEditDueItemView(category: category)
        }
        .sheet(item: $editItem) { item in
            AddEditDueItemView(existingItem: item)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: category.icon)
                .font(.system(size: 48))
                .foregroundStyle(category.color)
            Text("No \(category.rawValue) items")
                .font(.headline)
            Text("Tap + to add one")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .listRowBackground(Color.clear)
    }

    private func delete(_ item: DueItem) {
        NotificationService.shared.removeAll(for: item.id.uuidString)
        modelContext.delete(item)
    }

    @MainActor
    private func markDone(_ item: DueItem) {
        item.isCompleted.toggle()
        if item.isCompleted {
            NotificationService.shared.removeAll(for: item.id.uuidString)
        } else {
            NotificationService.shared.schedule(for: item)
        }
    }
}
