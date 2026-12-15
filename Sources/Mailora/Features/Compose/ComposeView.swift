import SwiftUI

struct ComposeView: View {
    let onSend: (String, String, String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var recipient = ""
    @State private var subject = ""
    @State private var bodyText = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field { case recipient, subject, body }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    fieldRow("收件人") {
                        TextField("name@example.com", text: $recipient)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .focused($focusedField, equals: .recipient)
                    }
                    fieldRow("主题") {
                        TextField("邮件主题", text: $subject)
                            .focused($focusedField, equals: .subject)
                    }
                    TextEditor(text: $bodyText)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 280)
                        .padding(12)
                        .liquidGlass(in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .focused($focusedField, equals: .body)
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .auroraBackground()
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
                        if isSending { ProgressView() } else { Text("发送").bold() }
                    }
                    .disabled(isSending || recipient.trimmingCharacters(in: .whitespaces).isEmpty)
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
            .onAppear { focusedField = .recipient }
        }
    }

    private func fieldRow<Field: View>(_ title: String, @ViewBuilder content: () -> Field) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .leading)
            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .liquidGlass(in: Capsule())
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
