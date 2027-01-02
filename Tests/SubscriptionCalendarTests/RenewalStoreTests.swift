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

    private var widgetCopy: WidgetCopy { WidgetCopy(folder: folder.appending(path: "widget")) }

    private func writeLogo(for plan: Renewal, color: UIColor, width: Double = 400, height: Double = 200) throws {
        let logos = folder.appending(path: "logos")
        try FileManager.default.createDirectory(at: logos, withIntermediateDirectories: true)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).pngData {
            color.setFill()
            $0.fill(bounds)
        }
        try image.write(to: logos.appending(path: "\(plan.id).png"))
    }

    @Test func widgetCopyFollowsEveryChange() throws {
        let store = RenewalStore(file: file, widgetCopy: widgetCopy)
        #expect(RenewalStore(file: widgetCopy.file).plans.isEmpty)
        let first = plan("Music lessons")
        try store.add(first)
        #expect(RenewalStore(file: widgetCopy.file).plans == [first])
        var edited = first
        edited.cents = 1999
        try store.edit(first, to: edited)
        #expect(RenewalStore(file: widgetCopy.file).plans == [edited])
        try store.remove(edited)
        #expect(RenewalStore(file: widgetCopy.file).plans.isEmpty)
        #expect(!RenewalStore(file: widgetCopy.file).unavailable)
    }

    @Test func openingTheAppCopiesPlansAndSmallLogos() throws {
        let branded = plan("Music lessons")
        let saved = try JSONEncoder().encode([branded])
        try write(saved)
        try writeLogo(for: branded, color: .red)
        let original = try Data(contentsOf: folder.appending(path: "logos/\(branded.id).png"))

        _ = RenewalStore(file: file, widgetCopy: widgetCopy)
        let copied = RenewalStore(file: widgetCopy.file)
        #expect(copied.plans == [branded])
        #expect(copied.logos[branded.id]?.size == CGSize(width: 96, height: 48))
        #expect(try Data(contentsOf: file) == saved)
        #expect(try Data(contentsOf: folder.appending(path: "logos/\(branded.id).png")) == original)
    }

    @Test func widgetLogosAreReplacedAndRemovedWithTheOriginals() throws {
        let branded = plan("Music lessons")
        try write(JSONEncoder().encode([branded]))
        try writeLogo(for: branded, color: .red)
        _ = RenewalStore(file: file, widgetCopy: widgetCopy)
        let small = widgetCopy.folder.appending(path: "logos/\(branded.id).png")
        let red = try Data(contentsOf: small)

        try writeLogo(for: branded, color: .blue)
        let original = folder.appending(path: "logos/\(branded.id).png")
        try FileManager.default.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: original.path)
        _ = RenewalStore(file: file, widgetCopy: widgetCopy)
        #expect(try Data(contentsOf: small) != red)

        try FileManager.default.removeItem(at: original)
        _ = RenewalStore(file: file, widgetCopy: widgetCopy)
        #expect(!FileManager.default.fileExists(atPath: small.path))
    }

    @Test func unchangedLogosAreNotCopiedAgain() throws {
        let branded = plan("Music lessons")
        try write(JSONEncoder().encode([branded]))
        try writeLogo(for: branded, color: .red)
        _ = RenewalStore(file: file, widgetCopy: widgetCopy)
        let small = widgetCopy.folder.appending(path: "logos/\(branded.id).png")
        let inode = try FileManager.default.attributesOfItem(atPath: small.path)[.systemFileNumber] as? Int
        _ = RenewalStore(file: file, widgetCopy: widgetCopy)
        #expect(try FileManager.default.attributesOfItem(atPath: small.path)[.systemFileNumber] as? Int == inode)
    }

    @Test func unreadableFileLeavesTheWidgetCopyAlone() throws {
        let kept = plan("Music lessons")
        try RenewalStore(file: file, widgetCopy: widgetCopy).add(kept)
        try write(Data("damaged".utf8))
        #expect(RenewalStore(file: file, widgetCopy: widgetCopy).unavailable)
        #expect(RenewalStore(file: widgetCopy.file).plans == [kept])
    }

    @Test func failedWidgetCopyNeverStopsASave() throws {
        try write(JSONEncoder().encode([Renewal]()))
        try Data().write(to: widgetCopy.folder)
        let added = plan("Music lessons")
        try RenewalStore(file: file, widgetCopy: widgetCopy).add(added)
        #expect(RenewalStore(file: file).plans == [added])
    }
}
