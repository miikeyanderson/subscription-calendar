import SwiftUI

/// Subscriptions and purchases saved in the app's Application Support folder. Sample calendars stay in memory.
public struct SubscriptionCalendar: View {
    @AppStorage("calendarSection") private var savedSection = CalendarSection.subscriptions
    @State private var sampleSection = CalendarSection.subscriptions
    @State private var sampleStore = RenewalStore(plans: Sample.plans)
    @State private var sharedDate: Date?
    @State private var samplePurchases = PurchaseStore(purchases: Sample.purchases)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let sample: Bool

    /// With sample data, subscriptions open January 2027 from a fixed December reference day.
    public init(sampleData: Bool = false) {
        sample = sampleData
    }

    public var body: some View {
        ZStack {
            RenewalCalendar(
                store: renewals,
                sharedDate: $sharedDate,
                referenceDay: referenceDay,
                initialMonth: sample ? Sample.day(2027, 1, 1) : nil
            )
            .shown(section == .subscriptions)
            SpendingCalendar(
                store: sample ? samplePurchases : .saved,
                referenceDay: referenceDay
            )
            .shown(section == .spending)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("Calendar", selection: sample ? $sampleSection : $savedSection) {
                ForEach(CalendarSection.allCases, id: \.self) { section in
                    Text(section.rawValue).tag(section)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityHidden(true, isEnabled: sharedDate != nil)
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
            .background(Color.calendarPaper)
            .overlay {
                if sharedDate != nil {
                    DayCardScrim {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { sharedDate = nil }
                    }
                    .transition(.opacity)
                }
            }
        }
        .id(sample)
        .fontDesign(.rounded)
        .tint(.calendarInk)
    }

    private var section: CalendarSection { sample ? sampleSection : savedSection }
    private var renewals: RenewalStore { sample ? sampleStore : .saved }
    private var referenceDay: BillingDay? { sample ? Sample.day(2026, 12, 29) : nil }
}

private enum CalendarSection: String, CaseIterable {
    case subscriptions = "Subscriptions"
    case spending = "Spending"
}

private extension View {
    /// Both calendars stay loaded, so switching keeps the month and day each one had open.
    func shown(_ visible: Bool) -> some View {
        opacity(visible ? 1 : 0)
            .allowsHitTesting(visible)
            .accessibilityHidden(!visible)
    }
}

nonisolated enum Sample {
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

    static var purchases: [Purchase] {
        [
            Purchase(name: "Groceries", cents: 4218, day: day(2026, 12, 26), category: .groceries),
            Purchase(name: "Coffee", cents: 575, day: day(2026, 12, 28), category: .eatingOut),
            Purchase(name: "Gas", cents: 3140, day: day(2026, 12, 28), category: .gas),
            Purchase(name: "Lunch", cents: 1290, day: day(2026, 12, 29), category: .eatingOut)
        ]
    }
}

/// The package describes its own data handling in the summary's privacy destination.
struct LocalPrivacy: View {
    var body: some View {
        List {
            Text("Subscriptions and purchases you add are saved in files on this device. Device backups may include them.")
            Text("Changes to the sample calendar are not saved.")
            Text("The calendar does not connect to a bank, process payments or cancel services.")
        }
        .navigationTitle("Privacy")
    }
}
