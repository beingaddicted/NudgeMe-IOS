import SwiftUI
import SwiftData

struct AddEditDueItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    // Pass either a preset category (new item) or an existing item to edit
    var category: DueCategory?
    var existingItem: DueItem?

    @State private var title = ""
    @State private var selectedCategory: DueCategory = .electricity
    @State private var dueDate = Date()
    @State private var amount = ""
    @State private var notes = ""

    private var isEditing: Bool { existingItem != nil }
    private var isValid: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Details") {
                    TextField("Title", text: $title)
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(DueCategory.allCases) { cat in
                            Label(cat.rawValue, systemImage: cat.icon).tag(cat)
                        }
                    }
                }

                Section("Due Date") {
                    DatePicker("Date", selection: $dueDate, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                }

                Section("Amount (optional)") {
                    HStack {
                        Text("₹")
                            .foregroundStyle(.secondary)
                        TextField("0", text: $amount)
                            .keyboardType(.decimalPad)
                    }
                }

                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                }
            }
            .navigationTitle(isEditing ? "Edit Item" : "Add Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Add") { save() }
                        .disabled(!isValid)
                }
            }
            .onAppear(perform: populateIfEditing)
        }
    }

    private func populateIfEditing() {
        if let item = existingItem {
            title = item.title
            selectedCategory = item.category
            dueDate = item.dueDate
            amount = item.amount > 0 ? String(format: "%.0f", item.amount) : ""
            notes = item.notes
        } else if let cat = category {
            selectedCategory = cat
        }
    }

    private func save() {
        let amountValue = Double(amount) ?? 0

        if let item = existingItem {
            item.title = title.trimmingCharacters(in: .whitespaces)
            item.category = selectedCategory
            item.dueDate = dueDate
            item.amount = amountValue
            item.notes = notes
            NotificationService.shared.schedule(for: item)
        } else {
            let item = DueItem(
                title: title.trimmingCharacters(in: .whitespaces),
                category: selectedCategory,
                dueDate: dueDate,
                amount: amountValue,
                notes: notes
            )
            modelContext.insert(item)
            NotificationService.shared.schedule(for: item)
        }

        dismiss()
    }
}
