import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject private var session: GmailSession

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            Image(systemName: "envelope.open.fill")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(Color.mailoraBlue)
                .frame(width: 124, height: 124)
                .liquidGlass(in: Circle())

            VStack(spacing: 10) {
                Text("邮件，回归简单。")
                    .font(.largeTitle.bold())
                Text("连接 Gmail，在一个干净、专注的界面中处理邮件。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button(action: session.signIn) {
                Label("使用 Google 账号继续", systemImage: "envelope")
            }
            .buttonStyle(GlassButtonStyle(tint: .mailoraBlue, prominent: true))
            .disabled(session.isLoading)

            Text("Mailora 是独立第三方客户端，与 Google 无隶属关系。")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .auroraBackground()
    }
}
