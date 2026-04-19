import SwiftUI

struct DueItemRowView: View {
    let item: DueItem

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(item.isCompleted ? Color.green.opacity(0.2) : item.urgencyColor.opacity(0.15))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : item.category.icon)
                        .foregroundStyle(item.isCompleted ? .green : item.urgencyColor)
                }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.headline)
                    .strikethrough(item.isCompleted)
                    .foregroundStyle(item.isCompleted ? .secondary : .primary)

                HStack(spacing: 6) {
                    Text(Self.dateFormatter.string(from: item.dueDate))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if item.amount > 0 {
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text(String(format: "₹%.0f", item.amount))
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                    }
                }

                if !item.isCompleted {
                    Text(item.urgencyLabel)
                        .font(.caption2.bold())
                        .foregroundStyle(item.urgencyColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(item.urgencyColor.opacity(0.12), in: Capsule())
                }
            }

            Spacer()

            if !item.notes.isEmpty {
                Image(systemName: "note.text")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}
