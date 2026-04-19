import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey: String = DeliveryTrackingService.shared.apiKey
    @State private var showKeySaved = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("AfterShip API Key", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button("Save API Key") {
                        DeliveryTrackingService.shared.apiKey = apiKey
                        showKeySaved = true
                    }
                    .disabled(apiKey == DeliveryTrackingService.shared.apiKey)
                } header: {
                    Text("Delivery Tracking")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Required for live delivery status updates.")
                        Text("Free tier: aftership.com — 100 trackings/month.")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                }

                Section("SMS Auto-Sync") {
                    Label("Bills & due dates read from SMS", systemImage: "message.fill")
                    Label("Delivery trackings extracted automatically", systemImage: "shippingbox.fill")
                    Label("Runs via iOS Shortcuts automation", systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
                    Text("See the SMS sync card on the home screen for full setup instructions.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Notifications") {
                    Label("Due-day alerts at 9:00 AM", systemImage: "bell.fill")
                    Label("1-day-before alerts at 9:00 AM", systemImage: "bell.badge.fill")

                    Button("Open System Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }

                Section("About") {
                    LabeledContent("App", value: "NudgeMe")
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("API Key Saved", isPresented: $showKeySaved) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}
