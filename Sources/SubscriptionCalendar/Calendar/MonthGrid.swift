import SwiftUI

/// Months side by side that follow the finger, one page at a time.
struct MonthPager<Page: View>: View {
    let month: RenewalMonth
    let onMonthChange: (Date) -> Void
    @ViewBuilder let page: (_ start: Date, _ shown: Bool) -> Page

    private let pages = Calendar.shownYears.lowerBound * 12..<Calendar.shownYears.upperBound * 12

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(pages, id: \.self) { number in
                    page(start(of: number), number == shownPage)
                        .containerRelativeFrame(.horizontal)
                        // Without a container, days on a page that was hidden can stay unreachable once it shows.
                        .accessibilityElement(children: .contain)
                        .accessibilityHidden(number != shownPage)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: Binding {
            shownPage
        } set: { page in
            if let page, page != shownPage { onMonthChange(start(of: page)) }
        }, anchor: .center)
        .sensoryFeedback(.selection, trigger: month.first)
    }

    private var shownPage: Int? {
        month.calendar.component(.year, from: month.first) * 12 + month.calendar.component(.month, from: month.first) - 1
    }

    private func start(of page: Int) -> Date {
        month.calendar.date(from: DateComponents(year: page / 12, month: page % 12 + 1))!
    }
}

/// The weeks of one month, with each week's total on the left.
struct MonthGrid<Day: View>: View {
    let month: RenewalMonth
    /// The start of the accessibility identifiers.
    let name: String
    let weekTotal: (Int) -> Decimal
    @ViewBuilder let day: (Date) -> Day

    @Environment(\.locale) private var locale

    private let margin: CGFloat = 6
    private let weekTotalWidth: CGFloat = 40
    private let weekdayHeight: CGFloat = 26
    private let weeksHeight: CGFloat = 5 * 52

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                weekTotalColumn {
                    Text("WT")
                        .fontMedium(size: 11)
                        .foregroundStyle(Color.calendarMuted)
                        .accessibilityHidden(true)
                }
                ForEach(month.dates.prefix(7), id: \.self) { date in
                    WeekdayLabel(date: date, month: month)
                        .foregroundStyle(isTodaysColumn(date) ? Color.calendarHeading : Color.calendarMuted)
                        .frame(maxWidth: .infinity, minHeight: weekdayHeight)
                        .accessibilityHidden(true)
                }
            }

            // A sixth week makes the rows shorter, so nothing below the calendar moves between months.
            let weeks = month.dates.count / 7
            ForEach(0..<weeks, id: \.self) { row in
                let week = month.dates[row * 7..<row * 7 + 7]
                HStack(spacing: 0) {
                    weekTotalColumn { total(ofWeek: row, current: week.contains(month.today)) }
                    ForEach(week, id: \.self) { date in
                        day(date).frame(maxWidth: .infinity)
                    }
                }
                .frame(height: weeksHeight / CGFloat(weeks))
                .background {
                    if week.contains(month.today) {
                        Color.calendarInk.opacity(0.09).clipShape(.rect(cornerRadius: 8)).padding(.vertical, 1)
                    }
                }
            }
        }
        .background(alignment: .leading) {
            Color.calendarInk.opacity(0.045).frame(width: weekTotalWidth)
        }
        .padding(.horizontal, margin)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .foregroundStyle(Color.calendarInk)
    }

    private func weekTotalColumn(@ViewBuilder content: () -> some View) -> some View {
        content()
            .padding(.horizontal, 4)
            .frame(width: weekTotalWidth)
    }

    @ViewBuilder
    private func total(ofWeek row: Int, current: Bool) -> some View {
        let total = weekTotal(row)
        if total > 0 {
            let amount = Renewal.wholeDollars(total, locale: locale)
            Text(amount)
                .fontMedium(size: 10)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(current ? Color.calendarHeading : Color.calendarMuted)
                .accessibilityLabel("Total for the week of \(month.dates[row * 7].formatted(month.dateStyle.month(.wide).day()))")
                .accessibilityValue(amount)
                .accessibilityIdentifier("\(name).week.\(row + 1)")
        } else {
            Color.clear
        }
    }

    private func isTodaysColumn(_ date: Date) -> Bool {
        month.dates.contains(month.today)
            && month.calendar.component(.weekday, from: date) == month.calendar.component(.weekday, from: month.today)
    }
}

private struct WeekdayLabel: View {
    let date: Date
    let month: RenewalMonth

    var body: some View {
        Text(date, format: month.dateStyle.weekday(.abbreviated))
            .textCase(.uppercase)
            .fontMedium(size: 11)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// The amount on a day, blue for today.
struct PriceTag: View {
    let total: Decimal
    let today: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let strong = contrast == .increased
        Text(total, format: .dollars)
            .font(.system(size: strong ? 12 : 11, weight: strong ? .bold : .semibold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 3)
            .frame(minHeight: strong ? 18 : 16)
            .foregroundStyle(today ? .white : Color.calendarInk)
            .background(today ? Color.calendarHeading : Color.calendarPaper, in: .rect(cornerRadius: 5))
            .shadow(color: .black.opacity(strong ? 0 : 0.17), radius: 1.5, y: 1)
    }
}

extension RenewalMonth {
    var dateStyle: Date.FormatStyle {
        Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
    }
}
