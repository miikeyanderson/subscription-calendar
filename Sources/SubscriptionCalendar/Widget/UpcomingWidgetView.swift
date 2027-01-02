import SwiftUI
import WidgetKit

struct UpcomingWidgetView: View {
    let entry: UpcomingEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var zone

    private static let days = 14

    private var mostRows: Int { family == .systemLarge ? 7 : 3 }
    private var rowSpacing: CGFloat { family == .systemLarge ? 11 : 6 }

    private var month: RenewalMonth {
        RenewalMonth(date: entry.date, today: entry.date,
                     calendar: .monthGrid(firstWeekday: 2, locale: locale, zone: zone), plans: entry.plans ?? [])
    }

    var body: some View {
        let month = month
        let upcoming = month.upcoming(days: Self.days)
        Group {
            if entry.plans == nil {
                message("Open the app once to show your subscriptions here")
            } else if upcoming.isEmpty {
                message("Nothing due in the next \(Self.days) days")
            } else {
                // Smaller phones and larger text leave room for fewer rows.
                ViewThatFits(in: .vertical) {
                    ForEach((1...min(mostRows, upcoming.count)).reversed(), id: \.self) { shown in
                        list(upcoming, shown: shown, month: month)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(Color.calendarInk)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func list(_ upcoming: [RenewalOccurrence], shown: Int, month: RenewalMonth) -> some View {
        VStack(spacing: rowSpacing) {
            header(cents: upcoming.reduce(0) { $0 + $1.renewal.cents }, hidden: upcoming.count - shown)
            ForEach(upcoming.prefix(shown)) { item in
                UpcomingWidgetRow(item: item, month: month, review: SubscriptionReview(logos: entry.logos),
                                  iconSize: family == .systemLarge ? 32 : 28)
            }
        }
    }

    private func header(cents: Int, hidden: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Next \(Self.days) days")
                .fontSemibold(size: 15)
                .foregroundStyle(Color.calendarHeading)
            if hidden > 0 {
                Text("+\(hidden) more")
                    .fontMedium(size: 11)
                    .foregroundStyle(Color.calendarDetail)
            }
            Spacer(minLength: 4)
            Text(verbatim: Renewal.money(cents, locale: locale))
                .fontSemibold(size: 15)
                .minimumScaleFactor(0.6)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func message(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .fontMedium(size: 14)
            .foregroundStyle(Color.calendarDetail)
            .multilineTextAlignment(.center)
            .frame(maxHeight: .infinity)
    }
}

private struct UpcomingWidgetRow: View {
    let item: RenewalOccurrence
    let month: RenewalMonth
    let review: SubscriptionReview
    let iconSize: CGFloat

    var body: some View {
        let plan = item.renewal
        HStack(spacing: 10) {
            SubscriptionIcon(name: plan.name, size: iconSize, category: review.icon(for: plan), logo: review.logo(for: plan))
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(month.dateDescription(item.date))
                        .fontSemibold(size: 11)
                        .foregroundStyle(month.timing(of: item.date) == .thisWeek ? Color.calendarDate : .calendarLaterDate)
                    Text(plan.name)
                        .fontSemibold(size: 14)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(plan.price, format: .dollars)
                    .fontSemibold(size: 14)
                    .layoutPriority(1)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
