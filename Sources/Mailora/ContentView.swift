import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var session: GmailSession
    @State private var messages: [GmailMessage] = []
    @State private var selectedMessage: GmailMessage?
    @State private var isRefreshing = false
    @State private var showingCompose = false
    @State private var errorMessage: String?

    private var api: GmailAPIClient { GmailAPIClient(session: session) }

    var body: some View {
        NavigationStack {
            Group {
                if session.accessToken == nil {
                    welcomeView
                } else {
                    inboxView
                }
            }
            .navigationTitle("Mailora")
            .toolbar {
                if session.accessToken != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { session.signOut(); messages = [] } label: {
                            Image(systemName: "person.crop.circle")
                        }
                        .accessibilityLabel("退出 Gmail")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showingCompose = true } label: {
                            Image(systemName: "square.and.pencil")
                        }
                        .accessibilityLabel("写邮件")
                    }
                }
            }
            .sheet(isPresented: $showingCompose) {
                ComposeView { recipient, subject, body in
                    try await api.send(to: recipient, subject: subject, body: body)
                }
            }
            .sheet(item: $selectedMessage) { message in
                MessageDetailView(message: message)
            }
            .alert("提示", isPresented: Binding(
                get: { errorMessage != nil || session.errorMessage != nil },
                set: { if !$0 { errorMessage = nil; session.errorMessage = nil } }
            )) {
                Button("好", role: .cancel) { errorMessage = nil; session.errorMessage = nil }
            } message: {
                Text(errorMessage ?? session.errorMessage ?? "")
            }
            .task {
                if session.accessToken != nil { await loadInbox() }
            }
        }
    }

    private var welcomeView: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "envelope.badge")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(Color.mailoraBlue)
            VStack(spacing: 8) {
                Text("邮件，回归简单。").font(.largeTitle.bold())
                Text("连接 Gmail，在一个干净、专注的界面中处理邮件。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button(action: session.signIn) {
                HStack {
                    Image(systemName: "envelope")
                    Text("使用 Google 账号继续")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.mailoraBlue, in: RoundedRectangle(cornerRadius: 16))
                .foregroundStyle(.white)
            }
            .disabled(session.isLoading)
            Text("Mailora 是独立第三方客户端，与 Google 无隶属关系。")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(24)
    }

    private var inboxView: some View {
        VStack(spacing: 0) {
            if let email = session.emailAddress {
                HStack {
                    Text(email).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(messages.count) 封邮件").font(.caption).foregroundStyle(.tertiary)
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
            }
            if messages.isEmpty && isRefreshing {
                ProgressView("正在同步收件箱…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if messages.isEmpty {
                ContentUnavailableView("收件箱为空", systemImage: "tray", description: Text("下拉刷新，或稍后再试。"))
            } else {
                List(messages) { message in
                    Button { selectedMessage = message } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(message.sender)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if let date = message.date {
                                    Text(date, style: .date).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                            Text(message.subject).font(.subheadline).foregroundStyle(.primary).lineLimit(1)
                            Text(message.snippet ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
                .refreshable { await loadInbox() }
            }
        }
        .task { if messages.isEmpty { await loadInbox() } }
    }

    @MainActor
    private func loadInbox() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let list: GmailMessageList = try await api.get(
                "messages",
                query: [URLQueryItem(name: "maxResults", value: "30"),
                        URLQueryItem(name: "labelIds", value: "INBOX")]
            )
            var loaded: [GmailMessage] = []
            for reference in list.messages ?? [] {
                if let message: GmailMessage = try? await api.get("messages/\(reference.id)", query: [
                    URLQueryItem(name: "format", value: "full")
                ]) {
                    loaded.append(message)
                }
            }
            messages = loaded
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct MessageDetailView: View {
    let message: GmailMessage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(message.subject).font(.title2.bold())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(message.sender).font(.subheadline.weight(.semibold))
                        Text("收件人：\(message.recipient)").font(.caption).foregroundStyle(.secondary)
                        if let date = message.date {
                            Text(date.formatted(date: .long, time: .shortened))
                                .font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    Divider()
                    Text(message.bodyText.isEmpty ? (message.snippet ?? "此邮件没有可显示的纯文本内容。") : message.bodyText)
                        .font(.body)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding()
            }
            .navigationTitle("邮件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

private struct ComposeView: View {
    let onSend: (String, String, String) async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var recipient = ""
    @State private var subject = ""
    @State private var bodyText = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("收件人", text: $recipient)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    TextField("主题", text: $subject)
                }
                Section {
                    TextEditor(text: $bodyText).frame(minHeight: 220)
                } header: {
                    Text("邮件正文")
                }
            }
            .navigationTitle("新邮件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await send() }
                    } label: {
                        if isSending { ProgressView() } else { Text("发送") }
                    }
                    .disabled(isSending || recipient.isEmpty)
                }
            }
            .alert("发送失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("好", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    @MainActor
    private func send() async {
        isSending = true
        defer { isSending = false }
        do {
            try await onSend(recipient, subject, bodyText)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
