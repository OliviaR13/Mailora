import Foundation

@MainActor
final class InboxViewModel: ObservableObject {
    @Published private(set) var messages: [GmailMessage] = []
    @Published private(set) var isRefreshing = false
    @Published var errorMessage: String?

    /// Loads the inbox list; message metadata is fetched concurrently and kept in server order.
    func refresh(using api: GmailAPIClient) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let references = try await api.inboxReferences()
            let loaded = await withTaskGroup(of: (Int, GmailMessage?).self) { group in
                for (index, reference) in references.enumerated() {
                    group.addTask { (index, try? await api.metadata(id: reference.id)) }
                }
                var results: [(Int, GmailMessage)] = []
                for await (index, message) in group {
                    if let message { results.append((index, message)) }
                }
                return results.sorted { $0.0 < $1.0 }.map(\.1)
            }
            messages = loaded
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
