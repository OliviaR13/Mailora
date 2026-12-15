import SwiftUI

@main
struct MailoraApp: App {
    @StateObject private var session = GmailSession()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
                .tint(Color.mailoraBlue)
        }
    }
}

extension Color {
    static let mailoraBlue = Color(red: 0.16, green: 0.43, blue: 0.88)
}
