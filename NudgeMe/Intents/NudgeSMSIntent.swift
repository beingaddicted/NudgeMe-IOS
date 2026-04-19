import AppIntents
import SwiftData

// MARK: - App Intent

struct NudgeSMSBatchIntent: AppIntent {
    static var title: LocalizedStringResource = "Sync NudgeMe from SMS"
    static var description = IntentDescription(
        """
        Pass the output of "Find Messages" directly — NudgeMe reads each message \
        body and automatically detects bills, EMIs, insurance premiums, interview \
        dates, and delivery trackings. No setup inside the Shortcut required.
        """
    )

    /// Each element is the body text of one SMS.
    /// In Shortcuts: connect "Find Messages" → this parameter → choose "Message Body".
    /// Shortcuts builds the array automatically; the app does all the parsing.
    @Parameter(title: "Message Bodies")
    var messageBodies: [String]

    // Run silently in the background — home screen shows results next time you open the app
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = try NudgeSMSImportCoordinator.importMessages(messageBodies)

        let dialog: String
        if result.totalAdded > 0 {
            var parts: [String] = []
            if result.dueItemsAdded  > 0 { parts.append("\(result.dueItemsAdded) due item\(result.dueItemsAdded == 1 ? "" : "s")") }
            if result.deliveriesAdded > 0 { parts.append("\(result.deliveriesAdded) delivery tracking\(result.deliveriesAdded == 1 ? "" : "s")") }
            let skip = result.skipped > 0 ? ", \(result.skipped) already tracked" : ""
            dialog = "✅ NudgeMe: added \(parts.joined(separator: " and "))\(skip)."
        } else if result.skipped > 0 {
            dialog = "✅ NudgeMe: all caught up — \(result.skipped) already tracked."
        } else {
            dialog = "ℹ️ NudgeMe: nothing new found in \(messageBodies.count) messages."
        }

        return .result(dialog: IntentDialog(stringLiteral: dialog))
    }
}

// MARK: - Shortcuts provider

struct NudgeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NudgeSMSBatchIntent(),
            phrases: [
                "Sync \(.applicationName)",
                "Sync \(.applicationName) from SMS",
                "Update \(.applicationName)",
            ],
            shortTitle: "Sync from SMS",
            systemImageName: "message.badge.filled.fill"
        )
    }
}
