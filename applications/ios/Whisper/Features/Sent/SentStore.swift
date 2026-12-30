import Foundation
import WhisperCore

/// A secret sent from this device. Holds only the status token, which can read
/// whether the secret was opened — never the link, its id or its `#k=` key.
struct SentSecret: Codable, Identifiable, Equatable, Sendable {
    let token: StatusToken
    /// The server it was created on: changing servers in Settings must not
    /// break older entries.
    let server: URL
    let createdAt: Date
    let expiresAt: Date
    let selfDestruct: Bool
    /// What the sender called it. Kept on this device only, never sent to the
    /// server. Optional, so entries saved before names existed still decode.
    var name: String?

    var id: StatusToken { token }

    static let maxNameLength = 60

    /// Trimmed and capped like the web field; empty means no name.
    static func cleanName(_ raw: String) -> String? {
        let trimmed = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// The "Sent" list, kept in `UserDefaults` like the web keeps it in
/// `localStorage`. Statuses are fetched live and never persisted.
@MainActor
@Observable
final class SentStore {
    enum RowStatus: Equatable {
        case checking
        case unavailable
        case known(DeliveryStatus)
    }

    static let maxEntries = 20
    private static let key = "sent_secrets"
    private static let settledKey = "sent_settled"

    private(set) var entries: [SentSecret]
    /// Secrets whose outcome this device has already seen (opened or expired).
    /// The background check skips them, so no secret is announced twice and
    /// nothing is announced that the sender already watched happen.
    private(set) var settled: Set<StatusToken>
    private(set) var statuses: [StatusToken: RowStatus] = [:]
    private let defaults: UserDefaults
    private let dependencies: Dependencies

    init(defaults: UserDefaults = .standard, dependencies: Dependencies = .live) {
        self.defaults = defaults
        self.dependencies = dependencies
        entries = Self.savedEntries(in: defaults)
        settled = Self.savedSettled(in: defaults)
    }

    private static func savedEntries(in defaults: UserDefaults) -> [SentSecret] {
        defaults.data(forKey: key)
            .flatMap { try? JSONDecoder().decode([SentSecret].self, from: $0) } ?? []
    }

    private static func savedSettled(in defaults: UserDefaults) -> Set<StatusToken> {
        Set(
            defaults.data(forKey: settledKey)
                .flatMap { try? JSONDecoder().decode([StatusToken].self, from: $0) } ?? [])
    }

    /// Still out there: not opened yet as far as this device knows, and not expired.
    func awaitingOutcome(now: Date = Date()) -> [SentSecret] {
        entries.filter { !settled.contains($0.token) && $0.expiresAt > now }
    }

    func add(_ entry: SentSecret) {
        update { $0 = Array(([entry] + $0).prefix(Self.maxEntries)) }
    }

    func remove(token: StatusToken) {
        statuses[token] = nil
        settled.remove(token)
        update { $0.removeAll { $0.token == token } }
    }

    /// Naming after the fact. Stays on this device like the rest of the entry.
    func rename(token: StatusToken, to raw: String) {
        update { entries in
            guard let index = entries.firstIndex(where: { $0.token == token }) else { return }
            entries[index].name = SentSecret.cleanName(raw)
        }
    }

    /// The live entry, so screens holding an older copy show the latest name.
    func entry(for token: StatusToken) -> SentSecret? {
        entries.first { $0.token == token }
    }

    func refreshAll() async {
        for entry in entries {
            await refresh(entry)
        }
    }

    /// A token the server no longer knows (purged 7 days after expiry) drops
    /// out of the list; a network failure keeps it and says so.
    func refresh(_ entry: SentSecret) async {
        if statuses[entry.token] == nil { statuses[entry.token] = .checking }
        do {
            guard
                let status = try await GetDeliveryStatus(token: entry.token)
                    .handle(repository: dependencies.repository(entry.server))
            else {
                remove(token: entry.token)
                return
            }
            statuses[entry.token] = .known(status)
            if status.state != .waiting, settled.insert(entry.token).inserted {
                update { _ in }
            }
        } catch {
            // Cancelled because the screen went away, which says nothing about the server.
            guard !Task.isCancelled else { return }
            statuses[entry.token] = .unavailable
        }
    }

    /// Always starts from what's saved, never from this copy: the background
    /// check holds a store of its own, and either one writing back a stale list
    /// would drop secrets, names or deletions the other just saved.
    private func update(_ change: (inout [SentSecret]) -> Void) {
        var latest = Self.savedEntries(in: defaults)
        change(&latest)
        entries = latest
        defaults.set(try? JSONEncoder().encode(entries), forKey: Self.key)
        // Merged with what's saved: a background check may have settled some
        // while this copy sat suspended in memory, and dropping those would
        // announce them again. Only tokens still in the list are kept, since
        // older ones are never asked about again.
        settled.formUnion(Self.savedSettled(in: defaults))
        let kept = entries.map(\.token).filter(settled.contains)
        settled = Set(kept)
        defaults.set(try? JSONEncoder().encode(kept), forKey: Self.settledKey)
    }
}
