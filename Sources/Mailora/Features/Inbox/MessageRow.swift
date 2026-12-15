import SwiftUI

struct MessageRow: View {
    let message: GmailMessage

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(initial: message.senderInitial, isUnread: message.isUnread)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(message.senderName)
                        .font(.subheadline.weight(message.isUnread ? .bold : .semibold))
                        .lineLimit(1)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    if let date = message.date {
                        Text(Self.shortDate(date))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(message.subject)
                    .font(.subheadline)
                    .lineLimit(1)
                    .foregroundStyle(.primary)
                Text(message.snippet ?? "")
                    .font(.caption)
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private static func shortDate(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return date.formatted(.dateTime.hour().minute())
        }
        return date.formatted(.dateTime.month().day())
    }
}

struct AvatarView: View {
    let initial: String
    var isUnread = false

    var body: some View {
        Text(initial)
            .font(.headline)
            .foregroundStyle(.white)
            .frame(width: 42, height: 42)
            .background(
                LinearGradient(
                    colors: [.mailoraBlue, .mailoraViolet],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Circle()
            )
            .overlay(alignment: .topTrailing) {
                if isUnread {
                    Circle()
                        .fill(Color.mailoraTeal)
                        .frame(width: 11, height: 11)
                        .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.5))
                        .offset(x: 2, y: -2)
                }
            }
    }
}
