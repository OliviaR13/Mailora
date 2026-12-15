import SwiftUI

struct InboxView: View {
    @EnvironmentObject private var session: GmailSession
    @StateObject private var viewModel = InboxViewModel()
    @State private var selectedMessage: GmailMessage?
    @State private var showingCompose = false

    private var api: GmailAPIClient { GmailAPIClient(session: session) }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                content
                GlassFloatingButton(systemName: "square.and.pencil", accessibilityLabel: "写邮件") {
                    showingCompose = true
                }
                .padding(20)
            }
            .auroraBackground()
            .navigationTitle("Mailora")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { accountMenu }
            }
            .sheet(isPresented: $showingCompose) {
                ComposeView { recipient, subject, body in
                    try await api.send(to: recipient, subject: subject, body: body)
                }
            }
            .sheet(item: $selectedMessage) { message in
                MessageDetailView(summary: message)
            }
            .alert("提示", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("好", role: .cancel) { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .task { await viewModel.refresh(using: api) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.messages.isEmpty && viewModel.isRefreshing {
            ProgressView("正在同步收件箱…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.messages.isEmpty {
            ScrollView {
                ContentUnavailableView("收件箱为空", systemImage: "tray", description: Text("下拉刷新，或稍后再试。"))
                    .padding(.top, 120)
            }
            .refreshable { await viewModel.refresh(using: api) }
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    summaryPill
                    ForEach(viewModel.messages) { message in
                        Button { selectedMessage = message } label: {
                            MessageRow(message: message)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .refreshable { await viewModel.refresh(using: api) }
        }
    }

    @ViewBuilder
    private var summaryPill: some View {
        if let email = session.emailAddress {
            HStack {
                Text(email)
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(viewModel.messages.count) 封邮件")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .liquidGlass(in: Capsule())
            .padding(.bottom, 4)
        }
    }

    private var accountMenu: some View {
        Menu {
            if let email = session.emailAddress {
                Text(email)
            }
            Button(role: .destructive) {
                session.signOut()
            } label: {
                Label("退出 Gmail", systemImage: "rectangle.portrait.and.arrow.right")
            }
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("账户")
    }
}
