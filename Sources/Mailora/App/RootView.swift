import SwiftUI

/// Top-level router: restoring splash -> welcome -> inbox.
struct RootView: View {
    @EnvironmentObject private var session: GmailSession

    var body: some View {
        Group {
            if session.isRestoringSession {
                ProgressView()
                    .controlSize(.large)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .auroraBackground()
            } else if session.accessToken == nil {
                WelcomeView()
            } else {
                InboxView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.accessToken != nil)
        .animation(.easeInOut(duration: 0.3), value: session.isRestoringSession)
        .alert("提示", isPresented: Binding(
            get: { session.errorMessage != nil },
            set: { if !$0 { session.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { session.errorMessage = nil }
        } message: {
            Text(session.errorMessage ?? "")
        }
    }
}
