import Foundation
import Observation
import UIKit

/// Holds the plans in memory, and in a JSON file when created with one.
@MainActor @Observable
final class RenewalStore {
    enum Failure: Error { case invalidEntry, missingEntry, changedEntry(Renewal), unreadableFile }

    /// Shared by every saved calendar, so a save in one window keeps the plans added in another.
    static let saved = RenewalStore(
        file: .applicationSupportDirectory.appending(path: "SubscriptionCalendar/plans.json"),
        widgetCopy: .shared
    )

    private(set) var plans: [Renewal]
    private(set) var unavailable = false
    private(set) var logos: [Renewal.ID: UIImage] = [:]
    private let file: URL?
    private let widgetCopy: WidgetCopy?

    init(plans: [Renewal]) {
        self.plans = plans
        file = nil
        widgetCopy = nil
    }

    init(file: URL, widgetCopy: WidgetCopy? = nil) {
        plans = []
        self.file = file
        self.widgetCopy = widgetCopy
        reload()
    }

    func reload() {
        guard let file else { return }
        logos = Self.readLogos(beside: file)
        do {
            plans = try Self.read(file)
            unavailable = false
        } catch {
            plans = []
            unavailable = true
            return
        }
        // The copies below can be made again at the next launch, so a failure must not affect the app.
        try? widgetCopy?.update(logos: logos, from: Self.logoFolder(beside: file))
        try? widgetCopy?.update(plans: plans)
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
        try? widgetCopy?.update(plans: updated)
    }

    private static func logoFolder(beside file: URL) -> URL {
        file.deletingLastPathComponent().appending(path: "logos")
    }

    /// Brand images are added by hand as `logos/<entry id>.png`, and never downloaded.
    private static func readLogos(beside file: URL) -> [Renewal.ID: UIImage] {
        let images = (try? FileManager.default.contentsOfDirectory(at: logoFolder(beside: file), includingPropertiesForKeys: nil)) ?? []
        return images.reduce(into: [:]) { logos, image in
            guard let id = UUID(uuidString: image.deletingPathExtension().lastPathComponent) else { return }
            logos[id] = UIImage(contentsOfFile: image.path)
        }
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
