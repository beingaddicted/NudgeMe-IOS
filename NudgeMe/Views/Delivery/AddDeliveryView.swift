import SwiftUI
import SwiftData

struct AddDeliveryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title = ""
    @State private var trackingNumber = ""
    @State private var carrier = ""
    @State private var notes = ""
    @State private var isTracking = false
    @State private var errorMessage: String?

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty &&
        !trackingNumber.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Package Info") {
                    TextField("Package name / description", text: $title)
                    TextField("Tracking number", text: $trackingNumber)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }

                Section {
                    TextField("Carrier (optional — auto-detected)", text: $carrier)
                } footer: {
                    Text("Leave blank to auto-detect via AfterShip.")
                }

                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 60)
                }

                if let err = errorMessage {
                    Section {
                        Label(err, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Track Package")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isTracking {
                        ProgressView()
                    } else {
                        Button("Add") { addDelivery() }
                            .disabled(!isValid)
                    }
                }
            }
        }
    }

    private func addDelivery() {
        let item = DeliveryItem(
            title: title.trimmingCharacters(in: .whitespaces),
            trackingNumber: trackingNumber.trimmingCharacters(in: .whitespaces).uppercased(),
            carrier: carrier,
            notes: notes
        )
        modelContext.insert(item)

        guard DeliveryTrackingService.shared.isConfigured else {
            dismiss()
            return
        }

        isTracking = true
        errorMessage = nil

        Task {
            do {
                let result = try await DeliveryTrackingService.shared.addTracking(number: item.trackingNumber)
                await MainActor.run {
                    item.status = result.status
                    item.carrier = result.carrierName
                    item.carrierSlug = result.slug
                    item.estimatedDelivery = result.estimatedDelivery
                    item.trackingEvents = result.events
                    item.lastChecked = Date()
                    isTracking = false
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isTracking = false
                    dismiss()
                }
            }
        }
    }
}
