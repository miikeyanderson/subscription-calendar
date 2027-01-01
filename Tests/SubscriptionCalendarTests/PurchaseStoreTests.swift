import Foundation
@testable import SubscriptionCalendar
import Testing

@MainActor
final class PurchaseStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var file: URL { folder.appending(path: "purchases.json") }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    private func purchase(_ name: String, cents: Int = 1_250, category: PurchaseCategory? = nil) -> Purchase {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        return Purchase(name: name, cents: cents, day: BillingDay(day, in: calendar), category: category)
    }

    private func write(_ text: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    @Test func missingFileStartsEmptyWithTheDefaultBudget() {
        let store = PurchaseStore(file: file)
        #expect(store.purchases.isEmpty)
        #expect(store.budgetCents == 25_000)
        #expect(!store.unavailable)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func changesSurviveReopening() throws {
        let store = PurchaseStore(file: file)
        let kept = purchase("Groceries", category: .groceries)
        let dropped = purchase("Coffee")
        let opened = purchase("Gas")
        for item in [kept, dropped, opened] { try store.add(item) }
        var edited = opened
        edited.cents = 4_000
        try store.edit(opened, to: edited)
        try store.remove(dropped)
        try store.setBudget(30_000)
        let reopened = PurchaseStore(file: file)
        #expect(reopened.purchases == [kept, edited])
        #expect(reopened.budgetCents == 30_000)
    }

    @Test func purchasesNeverTouchThePlansFile() throws {
        let plans = folder.appending(path: "plans.json")
        try write("")
        try Data("[]".utf8).write(to: plans)
        try FileManager.default.removeItem(at: file)
        try PurchaseStore(file: file).add(purchase("Lunch"))
        #expect(try Data(contentsOf: plans) == Data("[]".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
            == ["plans.json", "purchases.json"])
    }

    @Test(arguments: [
        "", "{", "[]", #"{"budgetCents":0,"purchases":[]}"#, #"{"budgetCents":25000}"#,
        #"{"budgetCents":25000,"purchases":[{"id":"00000000-0000-0000-0000-000000000001","name":"Lunch","cents":5,"day":{"year":2026,"month":2,"day":30}}]}"#
    ])
    func damagedFileIsNeverReplaced(_ text: String) throws {
        try write(text)
        let store = PurchaseStore(file: file)
        #expect(store.unavailable)
        #expect(throws: PurchaseStore.Failure.self) { try store.add(purchase("Lunch")) }
        #expect(throws: PurchaseStore.Failure.self) { try store.setBudget(100) }
        #expect(try Data(contentsOf: file) == Data(text.utf8))
    }

    @Test func repairedFileOpensAgain() throws {
        try write("{")
        let store = PurchaseStore(file: file)
        try write(#"{"budgetCents":100,"purchases":[]}"#)
        store.reload()
        #expect(!store.unavailable)
        #expect(store.budgetCents == 100)
    }

    @Test func freePurchaseSurvivesReopening() throws {
        let free = purchase("Library card", cents: 0)
        try PurchaseStore(file: file).add(free)
        #expect(PurchaseStore(file: file).purchases == [free])
    }

    @Test func unknownCategoryOpensAndIsKept() throws {
        try write(#"{"budgetCents":25000,"purchases":[{"id":"00000000-0000-0000-0000-000000000001","name":"Train","cents":500,"category":"travel","day":{"year":2026,"month":12,"day":31}}]}"#)
        let store = PurchaseStore(file: file)
        #expect(!store.unavailable)
        let opened = try #require(store.purchases.first)
        #expect(opened.category == nil)
        var edited = opened
        edited.cents = 600
        try store.edit(opened, to: edited)
        try store.add(purchase("Lunch"))
        #expect(try String(contentsOf: file, encoding: .utf8).contains(#""travel""#))
        #expect(PurchaseStore(file: file).purchases.first == edited)
    }

    @Test func failedWriteChangesNothing() throws {
        let saved = purchase("Lunch")
        let store = PurchaseStore(file: file)
        try store.add(saved)
        let before = try Data(contentsOf: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }

        var edited = saved
        edited.cents = 1
        #expect(throws: (any Error).self) { try store.add(purchase("Dinner")) }
        #expect(throws: (any Error).self) { try store.edit(saved, to: edited) }
        #expect(throws: (any Error).self) { try store.remove(saved) }
        #expect(throws: (any Error).self) { try store.setBudget(100) }
        #expect(store.purchases == [saved])
        #expect(store.budgetCents == 25_000)
        #expect(try Data(contentsOf: file) == before)
    }

    @Test func invalidPurchasesAreRefused() throws {
        let store = PurchaseStore(file: file)
        #expect(throws: PurchaseStore.Failure.self) { try store.add(purchase("Lunch", cents: -1)) }
        #expect(throws: PurchaseStore.Failure.self) { try store.add(purchase("  ")) }
        #expect(throws: PurchaseStore.Failure.self) { try store.setBudget(0) }
        let once = purchase("Lunch")
        try store.add(once)
        #expect(throws: PurchaseStore.Failure.self) { try store.add(once) }
        #expect(store.purchases == [once])
    }

    @Test func staleChangesAreRefused() throws {
        let store = PurchaseStore(file: file)
        let opened = purchase("Lunch")
        try store.add(opened)
        var newer = opened
        newer.cents = 900
        try store.edit(opened, to: newer)
        var stale = opened
        stale.name = "Dinner"
        #expect(throws: PurchaseStore.Failure.self) { try store.edit(opened, to: stale) }
        #expect(throws: PurchaseStore.Failure.self) { try store.remove(opened) }
        #expect(store.purchases == [newer])
        try store.remove(newer)
        #expect(throws: PurchaseStore.Failure.self) { try store.remove(newer) }
    }
}
