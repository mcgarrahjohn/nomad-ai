import Foundation
import Network
import SwiftUI

/// Tracks whether the phone currently has a usable connection, so the web
/// tools are only offered when they can actually work, and so the chat can say
/// plainly that it is offline rather than sounding permanently incapable.
@MainActor
final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    // Optimistic until proven otherwise: the first path callback can arrive
    // after the first question, and wrongly reporting "offline" withholds the
    // web tools on a connected phone. If we are in fact offline the tool call
    // just fails gracefully, which is the cheaper mistake.
    @Published private(set) var isOnline = true

    private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let up = path.status == .satisfied
            Task { @MainActor in
                guard let self, self.isOnline != up else { return }
                self.isOnline = up
            }
        }
        monitor.start(queue: DispatchQueue(label: "nomad.network", qos: .utility))
        if monitor.currentPath.status == .unsatisfied { isOnline = false }
    }

    /// Called at launch so the first path update lands before any question.
    func start() {}
}
