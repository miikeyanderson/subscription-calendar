import Foundation
import Observation

/// Holds the plans in memory, and in a JSON file when created with one.
@MainActor @Observable
final class RenewalStore {
    enum Failure: Error { case invalidEntry, missingEntry, changedEntry(Renewal), unreadableFile }

    /// Shared by every saved calendar, so a save in one window keeps the plans added in another.
    static let saved = RenewalStore(
        file: .applicationSupportDirectory.appending(path: "SubscriptionCalendar/plans.json")
    )

    private(set) var plans: [Renewal]
    private(set) var unavailable = false
    private let file: URL?

    init(plans: [Renewal]) {
        self.plans = plans
        file = nil
    }

    init(file: URL) {
        plans = []
        self.file = file
        reload()
    }

    func reload() {
        guard let file else { return }
        do {
            plans = try Self.read(file)
            unavailable = false
        } catch {
            plans = []
            unavailable = true
        }
    }

    func add(_ plan: Renewal) throws {
        guard plan.valid, !plans.contains(where: { $0.id == plan.id }) else { throw Failure.invalidEntry }
        try save(plans + [plan])
    }

    func edit(_ opened: Renewal, to plan: Renewal) throws {
        guard plan.valid else { throw Failure.invalidEntry }
        guard let index = plans.firstIndex(where: { $0.id == opened.id }) else { throw Failure.missingEntry }
        guard [opened, plan].contains(plans[index]) else { throw Failure.changedEntry(plans[index]) }
        var updated = plans
        updated[index] = plan
        try save(updated)
    }

    func remove(_ opened: Renewal) throws {
        guard let current = plans.first(where: { $0.id == opened.id }) else { throw Failure.missingEntry }
        guard current == opened else { throw Failure.changedEntry(current) }
        try save(plans.filter { $0.id != opened.id })
    }

    private func save(_ updated: [Renewal]) throws {
        guard !unavailable else { throw Failure.unreadableFile }
        if let file {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try JSONEncoder().encode(updated).write(to: file, options: .atomic)
        }
        plans = updated
    }

    private static func read(_ file: URL) throws -> [Renewal] {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
        let plans = try JSONDecoder().decode([Renewal].self, from: data)
        guard plans.allSatisfy(\.valid), Set(plans.map(\.id)).count == plans.count else {
            throw Failure.unreadableFile
        }
        return plans
    }
}
