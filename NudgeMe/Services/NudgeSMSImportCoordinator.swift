import Foundation
import SwiftData

struct SMSImportResult {
    var dueItemsAdded: Int = 0
    var deliveriesAdded: Int = 0
    var deliveriesUpdated: Int = 0
    var skipped: Int = 0

    var totalAdded: Int { dueItemsAdded + deliveriesAdded }
}

enum NudgeSMSImportCoordinator {

    /// Primary entry point — called by the App Intent with each SMS body as a separate string.
    /// No joining or splitting needed: Shortcuts already delivers one element per message.
    @MainActor
    static func importMessages(_ bodies: [String]) throws -> SMSImportResult {
        let container = try ModelContainer(for: DueItem.self, DeliveryItem.self)
        return try processMessages(bodies, context: container.mainContext)
    }

    /// Convenience overload for in-app manual import (e.g. paste combined text).
    @MainActor
    static func importCombinedText(_ text: String, context: ModelContext) throws -> SMSImportResult {
        let bodies = BankSMSChunker.splitCombinedText(text)
        return try processMessages(bodies, context: context)
    }

    // MARK: - Core processing

    @MainActor
    private static func processMessages(_ bodies: [String], context: ModelContext) throws -> SMSImportResult {
        let existingDue        = try context.fetch(FetchDescriptor<DueItem>())
        let existingDeliveries = try context.fetch(FetchDescriptor<DeliveryItem>())
        var result = SMSImportResult()

        for body in bodies where !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard let parsed = NudgeSMSParser.parse(body) else { continue }

            switch parsed.content {
            case let .dueItem(category, title, amount, dueDate, notes):
                guard !isDuplicateDueItem(category: category, dueDate: dueDate, amount: amount, existing: existingDue)
                else { result.skipped += 1; continue }

                let item = DueItem(title: title, category: category, dueDate: dueDate, amount: amount, notes: notes)
                context.insert(item)
                NotificationService.shared.schedule(for: item)
                result.dueItemsAdded += 1

            case let .delivery(title, trackingNumber, carrier, notes):
                let upperTN = trackingNumber.uppercased()
                if let existing = existingDeliveries.first(where: { $0.trackingNumber == upperTN }) {
                    if existing.carrier.isEmpty && !carrier.isEmpty {
                        existing.carrier = carrier
                        result.deliveriesUpdated += 1
                    } else {
                        result.skipped += 1
                    }
                    continue
                }
                context.insert(DeliveryItem(
                    title: title, trackingNumber: upperTN, carrier: carrier, notes: notes
                ))
                result.deliveriesAdded += 1
            }
        }

        if result.totalAdded > 0 || result.deliveriesUpdated > 0 {
            try context.save()
        }

        let ud = UserDefaults.standard
        ud.set(Date(),                  forKey: "nudge_lastSyncDate")
        ud.set(result.dueItemsAdded,    forKey: "nudge_lastDueAdded")
        ud.set(result.deliveriesAdded,  forKey: "nudge_lastDeliveryAdded")
        ud.set(result.skipped,          forKey: "nudge_lastSkipped")

        return result
    }

    private static func isDuplicateDueItem(
        category: DueCategory, dueDate: Date, amount: Double, existing: [DueItem]
    ) -> Bool {
        existing.contains { item in
            guard item.category == category else { return false }
            let dayDiff = abs(Calendar.current.dateComponents([.day], from: item.dueDate, to: dueDate).day ?? 999)
            guard dayDiff <= 1 else { return false }
            return (amount > 0 && item.amount > 0) ? abs(item.amount - amount) < 1 : true
        }
    }
}
