import SwiftData
import Foundation
import SwiftUI

enum DueCategory: String, Codable, CaseIterable, Identifiable {
    case electricity = "Electricity"
    case phone = "Phone Bill"
    case emi = "EMI"
    case fees = "Fees"
    case insurance = "Insurance"
    case interview = "Interview"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .electricity: return "bolt.fill"
        case .phone:       return "phone.fill"
        case .emi:         return "banknote.fill"
        case .fees:        return "graduationcap.fill"
        case .insurance:   return "shield.fill"
        case .interview:   return "person.fill.checkmark"
        case .other:       return "calendar.badge.clock"
        }
    }

    var color: Color {
        switch self {
        case .electricity: return .yellow
        case .phone:       return .blue
        case .emi:         return .green
        case .fees:        return .purple
        case .insurance:   return .orange
        case .interview:   return .pink
        case .other:       return .gray
        }
    }

    var gradientColors: [Color] {
        switch self {
        case .electricity: return [Color(hex: "F7971E"), Color(hex: "FFD200")]
        case .phone:       return [Color(hex: "2193b0"), Color(hex: "6dd5ed")]
        case .emi:         return [Color(hex: "11998e"), Color(hex: "38ef7d")]
        case .fees:        return [Color(hex: "8E2DE2"), Color(hex: "4A00E0")]
        case .insurance:   return [Color(hex: "f7971e"), Color(hex: "ffd200")]
        case .interview:   return [Color(hex: "f953c6"), Color(hex: "b91d73")]
        case .other:       return [Color(hex: "636e72"), Color(hex: "b2bec3")]
        }
    }
}

@Model
final class DueItem {
    var id: UUID
    var title: String
    var categoryRaw: String
    var dueDate: Date
    var amount: Double
    var notes: String
    var isCompleted: Bool
    var createdAt: Date

    var category: DueCategory {
        get { DueCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    init(
        title: String,
        category: DueCategory,
        dueDate: Date,
        amount: Double = 0,
        notes: String = ""
    ) {
        self.id = UUID()
        self.title = title
        self.categoryRaw = category.rawValue
        self.dueDate = dueDate
        self.amount = amount
        self.notes = notes
        self.isCompleted = false
        self.createdAt = Date()
    }

    var daysUntilDue: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let due = calendar.startOfDay(for: dueDate)
        return calendar.dateComponents([.day], from: today, to: due).day ?? 0
    }

    var isDueToday: Bool { daysUntilDue == 0 }
    var isDueTomorrow: Bool { daysUntilDue == 1 }
    var isOverdue: Bool { daysUntilDue < 0 && !isCompleted }

    var urgencyLabel: String {
        if isOverdue { return "Overdue" }
        if isDueToday { return "Due Today" }
        if isDueTomorrow { return "Due Tomorrow" }
        return "In \(daysUntilDue) days"
    }

    var urgencyColor: Color {
        if isOverdue { return .red }
        if isDueToday { return .orange }
        if isDueTomorrow { return .yellow }
        return .green
    }
}
