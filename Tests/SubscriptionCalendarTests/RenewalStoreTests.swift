import Foundation
@testable import SubscriptionCalendar
import Testing

@MainActor
final class RenewalStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var file: URL { folder.appending(path: "plans.json") }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    private func plan(_ name: String, cents: Int = 1499) -> Renewal {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let start = calendar.date(from: DateComponents(year: 2027, month: 1, day: 31))!
        return Renewal(name: name, cents: cents, start: BillingDay(start, in: calendar), cadence: .yearly, kind: .music)
    }

    private func write(_ data: Data) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file)
    }

    @Test func missingFileStartsEmpty() {
        let store = RenewalStore(file: file)
        #expect(store.plans.isEmpty)
        #expect(!store.unavailable)
    }

    @Test func changesSurviveReopening() throws {
        var kept = plan("Music lessons")
        kept.iconKey = "automatic"
        let dropped = plan("Film club")
        let store = RenewalStore(file: file)
        try store.add(kept)
        try store.add(dropped)
        #expect(RenewalStore(file: file).plans == [kept, dropped])

        kept.cents = 1999
        try store.edit(kept)
        try store.remove(dropped.id)
        #expect(RenewalStore(file: file).plans == [kept])

        try store.remove(kept.id)
        let reopened = RenewalStore(file: file)
        #expect(reopened.plans.isEmpty)
        #expect(!reopened.unavailable)
    }

    @Test func failedWriteChangesNothing() throws {
        let saved = plan("Music lessons")
        let store = RenewalStore(file: file)
        try store.add(saved)
        let before = try Data(contentsOf: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }

        var edited = saved
        edited.cents = 1
        #expect(throws: (any Error).self) { try store.add(plan("Film club")) }
        #expect(throws: (any Error).self) { try store.edit(edited) }
        #expect(throws: (any Error).self) { try store.remove(saved.id) }
        #expect(store.plans == [saved])
        #expect(try Data(contentsOf: file) == before)
    }

    @Test func damagedFileIsLeftAlone() throws {
        let saved = plan("Music lessons")
        let duplicated = try JSONEncoder().encode([saved, saved])
        let invalid = try JSONEncoder().encode([plan("Free trial", cents: 0)])
        for damaged in [Data(), Data("not a calendar".utf8), duplicated, invalid] {
            try write(damaged)
            let store = RenewalStore(file: file)
            #expect(store.unavailable)
            #expect(store.plans.isEmpty)
            #expect(throws: (any Error).self) { try store.add(plan("Film club")) }
            #expect(try Data(contentsOf: file) == damaged)

            try write(JSONEncoder().encode([saved]))
            store.reload()
            #expect(!store.unavailable)
            #expect(store.plans == [saved])
        }
    }

    @Test func sampleStoreStaysInMemory() throws {
        let store = RenewalStore(plans: [plan("Music lessons")])
        try store.add(plan("Film club"))
        store.reload()
        #expect(store.plans.count == 2)
        #expect(!store.unavailable)
    }
}
