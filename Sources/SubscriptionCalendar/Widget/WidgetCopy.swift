import UIKit
import WidgetKit

/// A copy of the plans and logos for the widget, which can't read the app's own folder.
@MainActor
struct WidgetCopy {
    static let widgetKind = "UpcomingRenewals"
    /// Missing when the app has no App Group, and then there is no widget to fill.
    static let shared = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: "group.org.example.SubscriptionCalendar.Demo")
        .map { WidgetCopy(folder: $0.appending(path: "SubscriptionCalendar")) }

    private static let logoPixels = 96.0

    let folder: URL
    var file: URL { folder.appending(path: "plans.json") }

    func update(plans: [Renewal]) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(plans).write(to: file, options: .atomic)
        WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
    }

    /// Shrinks the logos, because a widget that loads them at full size can run out of memory.
    func update(logos: [Renewal.ID: UIImage], from originals: URL) throws {
        let copies = folder.appending(path: "logos")
        try FileManager.default.createDirectory(at: copies, withIntermediateDirectories: true)
        let names = Set(logos.keys.map { "\($0).png" })
        for name in try FileManager.default.contentsOfDirectory(atPath: copies.path) where !names.contains(name) {
            try FileManager.default.removeItem(at: copies.appending(path: name))
        }
        for (id, logo) in logos {
            let copy = copies.appending(path: "\(id).png")
            let changed = Self.modified(originals.appending(path: "\(id).png"))
            guard changed == nil || Self.modified(copy) != changed else { continue }
            let scale = min(1, Self.logoPixels / max(logo.size.width, logo.size.height))
            let size = CGSize(width: logo.size.width * scale, height: logo.size.height * scale)
            try logo.preparingThumbnail(of: size)?.pngData()?.write(to: copy, options: .atomic)
            if let changed {
                try FileManager.default.setAttributes([.modificationDate: changed], ofItemAtPath: copy.path)
            }
        }
    }

    /// Whole seconds, because a date loses precision on its way through the file system.
    private static func modified(_ file: URL) -> Date? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.path)
        let date = attributes?[.modificationDate] as? Date
        return date.map { Date(timeIntervalSinceReferenceDate: $0.timeIntervalSinceReferenceDate.rounded(.down)) }
    }
}
