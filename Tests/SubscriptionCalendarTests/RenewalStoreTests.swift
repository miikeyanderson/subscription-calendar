import Foundation
@testable import SubscriptionCalendar
import Testing
import UIKit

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

        let opened = kept
        kept.cents = 1999
        try store.edit(opened, to: kept)
        try store.remove(dropped)
        #expect(RenewalStore(file: file).plans == [kept])

        try store.remove(kept)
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
        #expect(throws: (any Error).self) { try store.edit(saved, to: edited) }
        #expect(throws: (any Error).self) { try store.remove(saved) }
        #expect(store.plans == [saved])
        #expect(try Data(contentsOf: file) == before)
    }

    @Test func newerChangeIsNotOverwritten() throws {
        let opened = plan("Music lessons")
        let store = RenewalStore(file: file)
        try store.add(opened)
        var repriced = opened
        repriced.cents = 1999
        try store.edit(opened, to: repriced)

        var renamed = opened
        renamed.name = "Piano lessons"
        for change in [{ try store.edit(opened, to: renamed) }, { try store.remove(opened) }] {
            #expect {
                try change()
            } throws: { error in
                guard case RenewalStore.Failure.changedEntry(let latest) = error else { return false }
                return latest == repriced
            }
        }
        #expect(RenewalStore(file: file).plans == [repriced])

        renamed.cents = repriced.cents
        try store.edit(repriced, to: renamed)
        #expect(RenewalStore(file: file).plans == [renamed])
    }

    @Test func savingTheSameChangeTwiceIsNotAConflict() throws {
        let opened = plan("Music lessons")
        let store = RenewalStore(plans: [opened])
        var edited = opened
        edited.cents = 1999
        try store.edit(opened, to: edited)
        try store.edit(opened, to: edited)
        #expect(store.plans == [edited])
    }

    @Test func removedEntryIsNotRestored() throws {
        let opened = plan("Music lessons")
        let store = RenewalStore(plans: [opened])
        try store.remove(opened)
        for change in [{ try store.edit(opened, to: opened) }, { try store.remove(opened) }] {
            #expect {
                try change()
            } throws: { error in
                guard case RenewalStore.Failure.missingEntry = error else { return false }
                return true
            }
        }
        #expect(store.plans.isEmpty)
    }

    @Test func freeEntryIsReadBack() throws {
        let free = plan("Free trial", cents: 0)
        try RenewalStore(file: file).add(free)
        let store = RenewalStore(file: file)
        #expect(!store.unavailable)
        #expect(store.plans == [free])
    }

    @Test func damagedFileIsLeftAlone() throws {
        let saved = plan("Music lessons")
        let duplicated = try JSONEncoder().encode([saved, saved])
        let invalid = try JSONEncoder().encode([plan("Refund", cents: -1)])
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

    @Test func logoComesFromTheImageNamedForTheEntry() throws {
        let branded = plan("Music lessons")
        let plain = plan("Film club")
        try write(JSONEncoder().encode([branded, plain]))
        let logos = folder.appending(path: "logos")
        try FileManager.default.createDirectory(at: logos, withIntermediateDirectories: true)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).pngData { $0.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        try image.write(to: logos.appending(path: "\(branded.id).png"))
        try Data("not an image".utf8).write(to: logos.appending(path: "\(plain.id).png"))
        try image.write(to: logos.appending(path: "notes.png"))

        let store = RenewalStore(file: file)
        #expect(Array(store.logos.keys) == [branded.id])
        let review = SubscriptionReview(logos: store.logos)
        #expect(review.logo(for: branded) != nil)
        #expect(review.logo(for: plain) == nil)

        var symbol = branded
        symbol.hidesLogo = true
        try store.edit(branded, to: symbol)
        let reopened = try #require(RenewalStore(file: file).plans.first)
        #expect(review.logo(for: reopened) == nil)
        #expect(review.icon(for: reopened) == .music)
    }
}
