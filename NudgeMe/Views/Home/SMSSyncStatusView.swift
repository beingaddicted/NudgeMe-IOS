import SwiftUI

/// Shows last SMS sync result + instructions to set up the Shortcut.
struct SMSSyncStatusView: View {
    @State private var lastSync: Date?       = UserDefaults.standard.object(forKey: "nudge_lastSyncDate") as? Date
    @State private var dueAdded: Int         = UserDefaults.standard.integer(forKey: "nudge_lastDueAdded")
    @State private var deliveryAdded: Int    = UserDefaults.standard.integer(forKey: "nudge_lastDeliveryAdded")
    @State private var showSetupSheet        = false

    private var hasSynced: Bool { lastSync != nil }

    var body: some View {
        Button { showSetupSheet = true } label {
            HStack(spacing: 12) {
                Image(systemName: hasSynced ? "checkmark.circle.fill" : "message.badge.filled.fill")
                    .font(.title3)
                    .foregroundStyle(hasSynced ? .green : .blue)

                VStack(alignment: .leading, spacing: 2) {
                    if let last = lastSync {
                        Text("SMS synced \(last, style: .relative) ago")
                            .font(.subheadline.bold())
                        Text("\(dueAdded) due item\(dueAdded == 1 ? "" : "s") · \(deliveryAdded) delivery tracking\(deliveryAdded == 1 ? "" : "s") added last run")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Set up SMS Auto-Sync")
                            .font(.subheadline.bold())
                        Text("Tap to see Shortcut setup instructions")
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
        .sheet(isPresented: $showSetupSheet) {
            SMSShortcutSetupView()
        }
        .onAppear { refreshFromDefaults() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            refreshFromDefaults()
        }
    }

    private func refreshFromDefaults() {
        lastSync        = UserDefaults.standard.object(forKey: "nudge_lastSyncDate") as? Date
        dueAdded        = UserDefaults.standard.integer(forKey: "nudge_lastDueAdded")
        deliveryAdded   = UserDefaults.standard.integer(forKey: "nudge_lastDeliveryAdded")
    }
}

// MARK: - Setup instructions sheet

struct SMSShortcutSetupView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("How SMS Auto-Sync Works", systemImage: "info.circle.fill")
                        .font(.headline)
                        .listRowBackground(Color.clear)
                }

                Section("Step 1 — Create the Shortcut") {
                    step(n: 1, text: "Open the **Shortcuts** app on your iPhone")
                    step(n: 2, text: "Tap **＋** to create a new Shortcut")
                    step(n: 3, text: "Add action: **Find Messages** — filter where message contains any of:\n`bill`, `EMI`, `premium`, `due`, `shipped`, `dispatched`, `AWB`, `interview`, `tracking`")
                    step(n: 4, text: "Add action: **Repeat with each item** from the message list")
                    step(n: 5, text: "Inside the repeat: **Get Text from Message** → **Combine Text** (separator = `===SMS===`)")
                    step(n: 6, text: "Add action: **Sync NudgeMe from SMS** → pass the combined text as input")
                }

                Section("Step 2 — Run it Now") {
                    step(n: 7, text: "Run the Shortcut once manually — it reads all matching SMS")
                }

                Section("Step 3 — Automate Daily") {
                    step(n: 8, text: "Shortcuts → **Automation** → **＋** → **Time of Day**")
                    step(n: 9, text: "Set time to **11:00 PM · Daily**")
                    step(n: 10, text: "Run the same Shortcut · turn off \"Ask Before Running\"")
                    Text("NudgeMe will receive new bills, EMIs, insurance renewals, interview dates, and delivery trackings automatically every night.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("What gets detected") {
                    Label("Electricity, phone & broadband bills", systemImage: "bolt.fill")
                    Label("EMIs and loan auto-debits", systemImage: "banknote.fill")
                    Label("Insurance premium due dates", systemImage: "shield.fill")
                    Label("School / college fees", systemImage: "graduationcap.fill")
                    Label("Interview schedule confirmations", systemImage: "person.fill.checkmark")
                    Label("Package dispatch & tracking numbers", systemImage: "shippingbox.fill")
                }
            }
            .navigationTitle("SMS Auto-Sync Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func step(n: Int, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.accentColor, in: Circle())
            Text(text)
                .font(.subheadline)
            Spacer()
        }
        .padding(.vertical, 2)
    }
}
