import SwiftUI
import WidgetKit

/// The renewals of the next two weeks, for the Home Screen.
public struct UpcomingWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetCopy.widgetKind, provider: UpcomingProvider()) { entry in
            UpcomingWidgetView(entry: entry)
                .environment(\.colorScheme, .dark)
                .containerBackground(for: .widget) {
                    Color.calendarCanvas.environment(\.colorScheme, .dark)
                }
        }
        .configurationDisplayName("Upcoming")
        .description("Subscriptions due in the next 14 days.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

nonisolated struct UpcomingEntry: TimelineEntry {
    let date: Date
    /// Missing until the app has saved a copy the widget can read.
    let plans: [Renewal]?
    var logos: [Renewal.ID: UIImage] = [:]
}

nonisolated struct UpcomingProvider: TimelineProvider {
    private static let daysAhead = 7

    func placeholder(in context: Context) -> UpcomingEntry {
        UpcomingEntry(date: .now, plans: Sample.plans)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (UpcomingEntry) -> Void) {
        let preview = context.isPreview
        Task { @MainActor in
            completion(preview ? UpcomingEntry(date: .now, plans: Sample.plans) : Self.saved(at: .now))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<UpcomingEntry>) -> Void) {
        Task { @MainActor in
            let now = Self.saved(at: .now)
            let midnights = Self.midnights(after: now.date, calendar: .current).map {
                UpcomingEntry(date: $0, plans: now.plans, logos: now.logos)
            }
            completion(Timeline(entries: [now] + midnights, policy: .atEnd))
        }
    }

    /// One entry for each coming day, so the list moves on at midnight without the app.
    static func midnights(after date: Date, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: date)
        return (1...daysAhead).map {
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: $0, to: today)!)
        }
    }

    @MainActor
    private static func saved(at date: Date) -> UpcomingEntry {
        guard let file = WidgetCopy.shared?.file, FileManager.default.fileExists(atPath: file.path) else {
            return UpcomingEntry(date: date, plans: nil)
        }
        let store = RenewalStore(file: file)
        return UpcomingEntry(date: date, plans: store.unavailable ? nil : store.plans, logos: store.logos)
    }
}
