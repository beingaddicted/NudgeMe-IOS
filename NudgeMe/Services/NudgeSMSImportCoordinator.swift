import Foundation
import SwiftData

struct SMSImportResult {
    var dueItemsAdded: Int = 0
    var deliveriesAdded: Int = 0
    var deliveriesUpdated: Int = 0
    var skipped: Int = 0
    var failed: Int = 0

    var totalAdded: Int { dueItemsAdded + deliveriesAdded }
}

enum NudgeSMSImportCoordinator {
    @MainActor
    static func importCombinedText(_ text: String) throws -> SMSImportResult {
        let container = try ModelContainer(for: DueItem.self, DeliveryItem.self)
        let ctx = container.mainContext
        return try importCombinedText(text, context: ctx)
    }

    @MainActor
    static func importCombinedText(_ text: String, context: ModelContext) throws -> SMSImportResult {
        let messages = BankSMSChunker.splitCombinedText(text)
        var result = SMSImportResult()

        let existingDue       = try context.fetch(FetchDescriptor<DueItem>())
        let existingDeliveries = try context.fetch(FetchDescriptor<DeliveryItem>())

        for body in messages {
            guard let parsed = NudgeSMSParser.parse(body) else {
                result.failed += 1
                continue
            }

            switch parsed.content {
            case let .dueItem(category, title, amount, dueDate, notes):
                if isDuplicateDueItem(category: category, dueDate: dueDate, amount: amount, existing: existingDue) {
                    result.skipped += 1
                    continue
                }
                let item = DueItem(title: title, category: category, dueDate: dueDate, amount: amount, notes: notes)
                context.insert(item)
                NotificationService.shared.schedule(for: item)
                result.dueItemsAdded += 1

            case let .delivery(title, trackingNumber, carrier, notes):
                if let existing = existingDeliveries.first(where: {
                    $0.trackingNumber.uppercased() == trackingNumber.uppercased()
                }) {
                    // Delivery already tracked — update carrier if we learned it
                    if existing.carrier.isEmpty && !carrier.isEmpty {
                        existing.carrier = carrier
                        result.deliveriesUpdated += 1
                    } else {
                        result.skipped += 1
                    }
                    continue
                }
                let delivery = DeliveryItem(
                    title: title,
                    trackingNumber: trackingNumber.uppercased(),
                    carrier: carrier,
                    notes: notes
                )
                context.insert(delivery)
                result.deliveriesAdded += 1
            }
        }

        if result.totalAdded > 0 || result.deliveriesUpdated > 0 {
            try context.save()
        }

        // Persist summary for home screen badge
        let ud = UserDefaults.standard
        ud.set(Date(), forKey: "nudge_lastSyncDate")
        ud.set(result.dueItemsAdded,    forKey: "nudge_lastDueAdded")
        ud.set(result.deliveriesAdded,  forKey: "nudge_lastDeliveryAdded")
        ud.set(result.skipped,          forKey: "nudge_lastSkipped")

        return result
    }

    // Two items are duplicates when they share category + date (within ±1 day) + similar amount
    private static func isDuplicateDueItem(
        category: DueCategory,
        dueDate: Date,
        amount: Double,
        existing: [DueItem]
    ) -> Bool {
        let cal = Calendar.current
        return existing.contains { item in
            guard item.category == category else { return false }
            let dayDiff = abs(cal.dateComponents([.day], from: item.dueDate, to: dueDate).day ?? 999)
            guard dayDiff <= 1 else { return false }
            if amount > 0 && item.amount > 0 {
                return abs(item.amount - amount) < 1.0
            }
            return true
        }
    }
}
