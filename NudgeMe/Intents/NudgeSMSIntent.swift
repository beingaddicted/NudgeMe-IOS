import AppIntents
import SwiftData

// MARK: - App Intent

struct NudgeSMSBatchIntent: AppIntent {
    static var title: LocalizedStringResource = "Sync NudgeMe from SMS"
    static var description = IntentDescription(
        """
        Paste your combined SMS text (messages joined by ===SMS=== between each one).
        Run from a Shortcuts automation after the "Find Messages" action to automatically
        detect bills, EMIs, insurance premiums, interview dates and delivery trackings.
        """
    )

    @Parameter(title: "Combined SMS text")
    var combinedText: String

    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = try NudgeSMSImportCoordinator.importCombinedText(combinedText)

        let dialog: String
        if result.totalAdded > 0 {
            var parts: [String] = []
            if result.dueItemsAdded > 0  { parts.append("\(result.dueItemsAdded) due item\(result.dueItemsAdded == 1 ? "" : "s")") }
            if result.deliveriesAdded > 0 { parts.append("\(result.deliveriesAdded) delivery tracking\(result.deliveriesAdded == 1 ? "" : "s")") }
            let added = parts.joined(separator: " and ")
            let skip  = result.skipped > 0 ? ", \(result.skipped) already tracked" : ""
            dialog = "✅ Added \(added)\(skip)."
        } else if result.skipped > 0 {
            dialog = "✅ All caught up — \(result.skipped) item\(result.skipped == 1 ? "" : "s") already tracked."
        } else {
            dialog = "⚠️ No bills, due dates, or deliveries found in the provided messages."
        }

        return .result(dialog: IntentDialog(stringLiteral: dialog))
    }
}

// MARK: - Shortcuts provider (makes "Sync NudgeMe" appear in Shortcuts app)

struct NudgeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NudgeSMSBatchIntent(),
            phrases: [
                "Sync NudgeMe from SMS",
                "Import SMS in \(.applicationName)",
                "Sync \(.applicationName)",
            ],
            shortTitle: "Sync from SMS",
            systemImageName: "message.badge.filled.fill"
        )
    }
}
