import SwiftUI

/// A renewal calendar saved in the app's Application Support folder. Sample calendars stay in memory.
public struct SubscriptionCalendar: View {
    @State private var sampleStore = RenewalStore(plans: Sample.plans)
    private let sample: Bool

    /// With sample data, the calendar opens January 2027 from a fixed December reference day.
    public init(sampleData: Bool = false) {
        sample = sampleData
    }

    public var body: some View {
        RenewalCalendar(
            store: sample ? sampleStore : .saved,
            referenceDay: sample ? Sample.day(2026, 12, 29) : nil,
            initialMonth: sample ? Sample.day(2027, 1, 1) : nil
        )
        .id(sample)
        .fontDesign(.rounded)
        .tint(.calendarInk)
    }
}

private enum Sample {
    static func day(_ year: Int, _ month: Int, _ day: Int) -> BillingDay {
        let calendar = Calendar(identifier: .gregorian)
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day))!
        return BillingDay(date, in: calendar)
    }

    static var plans: [Renewal] {
        let entries: [(Int, String, Int, RenewalKind)] = [
            (2, "Pool pass", 2800, .fitness),
            (5, "Music lessons", 1800, .music),
            (9, "Cloud backup", 349, .cloud),
            (12, "Film club", 999, .film),
            (12, "Book circle", 750, .books),
            (12, "Studio tools", 1400, .tools),
            (18, "Yoga class", 1600, .fitness),
            (22, "Piano practice", 899, .music),
            (27, "Photo storage", 450, .cloud)
        ]
        return entries.map { number, name, cents, kind in
            Renewal(name: name, cents: cents, start: day(2026, 11, number), kind: kind)
        }
    }
}

/// The package describes its own data handling in the summary's privacy destination.
struct LocalPrivacy: View {
    var body: some View {
        List {
            Text("Subscriptions you add are saved in a file on this device. Device backups may include it.")
            Text("Changes to the sample calendar are not saved.")
            Text("The calendar does not connect to a bank, process payments or cancel services.")
        }
        .navigationTitle("Privacy")
    }
}
