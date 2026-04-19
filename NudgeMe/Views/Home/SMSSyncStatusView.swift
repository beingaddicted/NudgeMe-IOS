import SwiftUI

struct SMSSyncStatusView: View {
    @State private var lastSync: Date?    = UserDefaults.standard.object(forKey: "nudge_lastSyncDate") as? Date
    @State private var dueAdded: Int      = UserDefaults.standard.integer(forKey: "nudge_lastDueAdded")
    @State private var deliveryAdded: Int = UserDefaults.standard.integer(forKey: "nudge_lastDeliveryAdded")
    @State private var showSetup          = false

    var body: some View {
        Button { showSetup = true } label: {
            HStack(spacing: 12) {
                Image(systemName: hasSynced ? "checkmark.circle.fill" : "message.badge.filled.fill")
                    .font(.title3)
                    .foregroundStyle(hasSynced ? .green : .blue)

                VStack(alignment: .leading, spacing: 2) {
                    if let last = lastSync {
                        Text("SMS synced \(last, style: .relative) ago")
                            .font(.subheadline.bold())
                        Text(summaryLine)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Set up SMS Auto-Sync")
                            .font(.subheadline.bold())
                        Text("2 steps in Shortcuts — tap to see how")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showSetup) { SMSShortcutSetupView() }
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in refresh() }
    }

    private var hasSynced: Bool { lastSync != nil }
    private var summaryLine: String {
        if dueAdded == 0 && deliveryAdded == 0 { return "Nothing new last run" }
        var parts: [String] = []
        if dueAdded      > 0 { parts.append("\(dueAdded) due item\(dueAdded == 1 ? "" : "s")") }
        if deliveryAdded > 0 { parts.append("\(deliveryAdded) delivery\(deliveryAdded == 1 ? "" : " trackings")") }
        return parts.joined(separator: " · ") + " added"
    }

    private func refresh() {
        lastSync      = UserDefaults.standard.object(forKey: "nudge_lastSyncDate") as? Date
        dueAdded      = UserDefaults.standard.integer(forKey: "nudge_lastDueAdded")
        deliveryAdded = UserDefaults.standard.integer(forKey: "nudge_lastDeliveryAdded")
    }
}

// MARK: - Setup sheet

struct SMSShortcutSetupView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // Hero
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "2.circle.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.blue)
                        Text("2 steps in Shortcuts")
                            .font(.title2.bold())
                        Text("That's all. NudgeMe does the rest.")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .listRowBackground(Color.clear)
                }

                // The shortcut steps
                Section("Create the Shortcut") {
                    ShortcutStepRow(
                        number: 1,
                        icon: "message.fill",
                        color: .green,
                        title: "Find Messages",
                        detail: "Add the built-in \"Find Messages\" action. You can optionally set a date filter like \"received after 90 days ago\" to limit results."
                    )
                    ShortcutStepRow(
                        number: 2,
                        icon: "app.badge.fill",
                        color: .blue,
                        title: "Sync NudgeMe from SMS",
                        detail: "Add the \"Sync NudgeMe from SMS\" action. Set its \"Message Bodies\" input to the Messages from Step 1 → choose \"Message Body\". Done."
                    )
                }

                // Automate
                Section("Automate (set and forget)") {
                    Label("Shortcuts → Automation → ＋ → Time of Day", systemImage: "clock.fill")
                    Label("Set time: 11:00 PM · Daily", systemImage: "calendar.badge.clock")
                    Label("Run the shortcut · turn off Ask Before Running", systemImage: "bell.slash.fill")
                    Text("NudgeMe quietly updates in the background every night. Open the app any time to see what's new.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // What gets detected
                Section("What NudgeMe detects automatically") {
                    detectedRow("bolt.fill",              .yellow,  "Electricity bills")
                    detectedRow("phone.fill",             .blue,    "Phone & broadband bills")
                    detectedRow("banknote.fill",          .green,   "EMI / loan auto-debits")
                    detectedRow("shield.fill",            .orange,  "Insurance premium due dates")
                    detectedRow("graduationcap.fill",     .purple,  "School / college fees")
                    detectedRow("person.fill.checkmark",  .pink,    "Interview confirmations")
                    detectedRow("shippingbox.fill",       .teal,    "Package dispatch & tracking numbers")
                }
            }
            .navigationTitle("SMS Auto-Sync")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func detectedRow(_ icon: String, _ color: Color, _ label: String) -> some View {
        Label(label, systemImage: icon).foregroundStyle(color)
    }
}

private struct ShortcutStepRow: View {
    let number: Int
    let icon: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(color.opacity(0.15)).frame(width: 40, height: 40)
                Image(systemName: icon).foregroundStyle(color)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("Step \(number)").font(.caption.bold()).foregroundStyle(.secondary)
                    Text(title).font(.subheadline.bold())
                }
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
