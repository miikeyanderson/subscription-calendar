import Foundation
import Observation

enum PurchaseCategory: String, Codable, CaseIterable, Identifiable {
    case groceries, eatingOut, gas, shopping, fun, health, other
    var id: Self { self }
    var name: String { self == .eatingOut ? "Eating out" : rawValue.capitalized }
    var symbol: String {
        switch self {
        case .groceries: "cart"
        case .eatingOut: "fork.knife"
        case .gas: "fuelpump"
        case .shopping: "bag"
        case .fun: "party.popper"
        case .health: "heart"
        case .other: "ellipsis"
        }
    }
}

struct Purchase: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var cents: Int
    var day: BillingDay
    private var categoryKey: String?

    /// Nil also stands for a category this version does not know. Saving keeps its name in the file.
    var category: PurchaseCategory? {
        get { categoryKey.flatMap(PurchaseCategory.init) }
        set { categoryKey = newValue?.rawValue }
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, cents, day
        case categoryKey = "category"
    }

    init(id: UUID = UUID(), name: String, cents: Int, day: BillingDay, category: PurchaseCategory? = nil) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.cents = cents
        self.day = day
        categoryKey = category?.rawValue
    }

    var valid: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return day.date(in: calendar) != nil && Renewal.cleanName(name) == name && Self.validCents.contains(cents)
    }

    static let validCents = 0...9_999_999_999
}

/// Holds the purchases and the weekly budget in memory, and in their own JSON file when created with one.
@MainActor @Observable
final class PurchaseStore {
    enum Failure: Error { case invalidEntry, missingEntry, changedEntry(Purchase), unreadableFile }

    /// Shared by every saved calendar, so a save in one window keeps the purchases added in another.
    static let saved = PurchaseStore(
        file: .applicationSupportDirectory.appending(path: "SubscriptionCalendar/purchases.json")
    )

    private struct Contents: Codable {
        var budgetCents = 25_000
        var purchases: [Purchase] = []

        var valid: Bool {
            PurchaseStore.validBudget.contains(budgetCents) && purchases.allSatisfy(\.valid)
                && Set(purchases.map(\.id)).count == purchases.count
        }
    }

    /// Above zero, since the ring divides by it.
    static let validBudget = 1...9_999_999_999

    private var contents = Contents()
    private(set) var unavailable = false
    private let file: URL?

    var purchases: [Purchase] { contents.purchases }
    var budgetCents: Int { contents.budgetCents }

    init(purchases: [Purchase]) {
        file = nil
        contents.purchases = purchases
    }

    init(file: URL) {
        self.file = file
        reload()
    }

    func reload() {
        guard let file else { return }
        do {
            contents = try Self.read(file)
            unavailable = false
        } catch {
            contents = Contents()
            unavailable = true
        }
    }

    func add(_ purchase: Purchase) throws {
        var updated = contents
        updated.purchases.append(purchase)
        try save(updated)
    }

    func edit(_ opened: Purchase, to purchase: Purchase) throws {
        guard let index = purchases.firstIndex(where: { $0.id == opened.id }) else { throw Failure.missingEntry }
        guard [opened, purchase].contains(purchases[index]) else { throw Failure.changedEntry(purchases[index]) }
        var updated = contents
        updated.purchases[index] = purchase
        try save(updated)
    }

    func remove(_ opened: Purchase) throws {
        guard let index = purchases.firstIndex(where: { $0.id == opened.id }) else { throw Failure.missingEntry }
        guard purchases[index] == opened else { throw Failure.changedEntry(purchases[index]) }
        var updated = contents
        updated.purchases.remove(at: index)
        try save(updated)
    }

    func setBudget(_ cents: Int) throws {
        var updated = contents
        updated.budgetCents = cents
        try save(updated)
    }

    private func save(_ updated: Contents) throws {
        guard !unavailable else { throw Failure.unreadableFile }
        guard updated.valid else { throw Failure.invalidEntry }
        if let file {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try JSONEncoder().encode(updated).write(to: file, options: .atomic)
        }
        contents = updated
    }

    private static func read(_ file: URL) throws -> Contents {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return Contents()
        }
        let contents = try JSONDecoder().decode(Contents.self, from: data)
        guard contents.valid else { throw Failure.unreadableFile }
        return contents
    }
}
