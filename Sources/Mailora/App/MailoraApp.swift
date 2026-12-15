import SwiftUI

@main
struct MailoraApp: App {
    @StateObject private var session = GmailSession()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .tint(.mailoraBlue)
        }
    }
}
