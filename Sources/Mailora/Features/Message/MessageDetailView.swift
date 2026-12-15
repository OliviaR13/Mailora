import SwiftUI

struct MessageDetailView: View {
    let summary: GmailMessage

    @EnvironmentObject private var session: GmailSession
    @Environment(\.dismiss) private var dismiss
    @State private var fullMessage: GmailMessage?
    @State private var isLoading = true

    private var message: GmailMessage { fullMessage ?? summary }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(message.subject)
                            .font(.title3.bold())
                        HStack(spacing: 12) {
                            AvatarView(initial: message.senderInitial)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(message.senderName)
                                    .font(.subheadline.weight(.semibold))
                                if !message.recipient.isEmpty {
                                    Text("收件人：\(message.recipient)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                if let date = message.date {
                                    Text(date.formatted(date: .long, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .liquidGlass(in: RoundedRectangle(cornerRadius: 26, style: .continuous))

                    VStack(alignment: .leading, spacing: 10) {
                        if isLoading && fullMessage == nil {
                            ProgressView()
                        }
                        Text(bodyText)
                            .font(.body)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .liquidGlass(in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                }
                .padding(16)
            }
            .auroraBackground()
            .navigationTitle("邮件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .task { await loadFullMessage() }
        }
    }

    private var bodyText: String {
        let text = message.bodyText
        return text.isEmpty ? "此邮件没有可显示的纯文本内容。" : text
    }

    private func loadFullMessage() async {
        defer { isLoading = false }
        fullMessage = try? await GmailAPIClient(session: session).message(id: summary.id)
    }
}
