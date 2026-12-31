import SwiftUI

/// Months sit side by side and follow the finger, one page at a time.
struct SubscriptionCalendarView: View {
    let month: RenewalMonth
    let plans: [Renewal]
    let review: SubscriptionReview
    let highlightedDate: Date?
    let onMonthChange: (Date) -> Void
    let onDay: (Date) -> Void

    private static let pages = 1900 * 12..<2200 * 12

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Self.pages, id: \.self) { page in
                    MonthPage(month: RenewalMonth(date: start(of: page), today: month.today,
                                                  calendar: month.calendar, plans: plans),
                              review: review, highlightedDate: highlightedDate, onDay: onDay)
                        // A date can also show on the page beside this one, which must not take over its card.
                        .transformPreference(SharedDayAnchors.self) { if page != shownPage { $0 = [:] } }
                        .containerRelativeFrame(.horizontal)
                        // Without a container, days on a page that was hidden can stay unreachable once it shows.
                        .accessibilityElement(children: .contain)
                        .accessibilityHidden(page != shownPage)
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

/// The month above the calendar. It stays in place while the pages slide.
struct MonthHeader: View {
    let month: RenewalMonth
    let onMonthChange: (Date) -> Void

    var body: some View {
        HStack(spacing: 12) {
            title.frame(maxWidth: .infinity, alignment: .leading)
            MonthArrows(month: month, onMonthChange: onMonthChange)
        }
        .padding(.horizontal, MonthPage.textInset)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var title: some View {
        Button {
            onMonthChange(month.today)
        } label: {
            Text("\(Text(month.first, format: month.dateStyle.month(.wide)).fontWeight(.semibold)) \(Text(month.first, format: month.dateStyle.year()).foregroundStyle(Color.calendarDate))")
                .fontRegular(size: 32)
                .tracking(-0.5)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(Text(month.first, format: month.dateStyle.month(.wide).year()))
        .accessibilityAddTraits(.isHeader)
        .accessibilityHint("Return to the current month")
        .accessibilityAction(named: "Previous month") { onMonthChange(month.first(offsetBy: -1)) }
        .accessibilityAction(named: "Next month") { onMonthChange(month.first(offsetBy: 1)) }
        .accessibilityIdentifier("subscriptions.month")
    }
}

private struct MonthArrows: View {
    let month: RenewalMonth
    let onMonthChange: (Date) -> Void

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.backward", label: "Previous month", offset: -1)
                .accessibilityIdentifier("subscriptions.previousMonth")
            arrow("chevron.forward", label: "Next month", offset: 1)
                .accessibilityIdentifier("subscriptions.nextMonth")
        }
        .glass(in: .capsule)
    }

    private func arrow(_ symbol: String, label: LocalizedStringKey, offset: Int) -> some View {
        Button {
            onMonthChange(month.first(offsetBy: offset))
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(label)
    }
}

private extension RenewalMonth {
    func first(offsetBy months: Int) -> Date {
        calendar.date(byAdding: .month, value: months, to: first)!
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

struct MonthPage: View {
    let month: RenewalMonth
    let review: SubscriptionReview
    let highlightedDate: Date?
    let onDay: (Date) -> Void

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opened = Date.now

    /// The month and the payments start this far from the edge.
    static let textInset: CGFloat = 16
    private static let margin: CGFloat = 6
    private static let weekTotalWidth: CGFloat = 40
    /// Lines a three-digit total up with the month above it.
    private static let weekTotalInset: CGFloat = 4
    private static let secondsPerSubscription = 4.0
    private static let weekdayHeight: CGFloat = 26
    private static let weeksHeight: CGFloat = 5 * 52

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
                        .frame(maxWidth: .infinity, minHeight: Self.weekdayHeight)
                        .accessibilityHidden(true)
                }
            }

            // A sixth week makes the rows shorter, so nothing below the calendar moves between months.
            let weeks = month.dates.count / 7
            ForEach(0..<weeks, id: \.self) { row in
                let week = month.dates[row * 7..<row * 7 + 7]
                HStack(spacing: 0) {
                    weekTotalColumn { weekTotal(row, current: week.contains(month.today)) }
                    ForEach(week, id: \.self) { date in
                        day(date).frame(maxWidth: .infinity)
                    }
                }
                .frame(height: Self.weeksHeight / CGFloat(weeks))
                .background {
                    if week.contains(month.today) {
                        Color.calendarInk.opacity(0.09).clipShape(.rect(cornerRadius: 8)).padding(.vertical, 1)
                    }
                }
            }
        }
        .background(alignment: .leading) {
            Color.calendarInk.opacity(0.045).frame(width: Self.weekTotalWidth)
        }
        .padding(.horizontal, Self.margin)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .foregroundStyle(Color.calendarInk)
    }

    private func weekTotalColumn(@ViewBuilder content: () -> some View) -> some View {
        content()
            .padding(.trailing, Self.weekTotalInset)
            .frame(width: Self.weekTotalWidth, alignment: .trailing)
    }

    @ViewBuilder
    private func weekTotal(_ row: Int, current: Bool) -> some View {
        let total = month.total(ofWeek: row)
        if total > 0 {
            let amount = Text(total, format: .currency(code: "USD").precision(.fractionLength(0))
                .rounded(rule: .toNearestOrAwayFromZero))
            amount
                .fontMedium(size: 10)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(current ? Color.calendarHeading : Color.calendarMuted)
                .accessibilityLabel("Total for the week of \(month.dates[row * 7].formatted(month.dateStyle.month(.wide).day()))")
                .accessibilityValue(amount)
                .accessibilityIdentifier("subscriptions.week.\(row + 1)")
        } else {
            Color.clear
        }
    }

    private func isTodaysColumn(_ date: Date) -> Bool {
        month.dates.contains(month.today)
            && month.calendar.component(.weekday, from: date) == month.calendar.component(.weekday, from: month.today)
    }

    @ViewBuilder
    private func day(_ date: Date) -> some View {
        let number = month.calendar.component(.day, from: date)
        let today = date == month.today
        let outside = date < month.first || date >= month.interval.end
        let renewals = month.grouped[date] ?? []
        if outside && renewals.isEmpty {
            plainDay(number, today: today)
                .foregroundStyle(Color.calendarOutside)
                .accessibilityHidden(true)
        } else {
            Button {
                onDay(date)
            } label: {
                ZStack {
                    if renewals.count > 1 {
                        TimelineView(.periodic(from: opened, by: Self.secondsPerSubscription)) { context in
                            let turn = max(0, Int((context.date.timeIntervalSince(opened) / Self.secondsPerSubscription).rounded()))
                            sticker(plan: renewals[turn % renewals.count].renewal, count: renewals.count,
                                    total: month.total(on: date), today: today)
                                .animation(.easeInOut(duration: 0.45), value: turn)
                        }
                    } else if let only = renewals.first {
                        sticker(plan: only.renewal, count: 1, total: only.renewal.price, today: today)
                    } else {
                        plainDay(number, today: today)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(TactilePressButtonStyle(pressedScale: 0.94))
            .opacity(highlightedDate == date ? 0 : 1)
            .anchorPreference(key: SharedDayAnchors.self, value: .bounds) { anchor in
                renewals.count > 1 ? [date: anchor] : [:]
            }
            .accessibilityIdentifier("subscriptions.\(outside ? "neighbor" : "day").\(number)")
            .accessibilityLabel(date.formatted(month.dateStyle.weekday(.wide).month(.wide).day()))
            .accessibilityValue(([today ? "Today" : ""] + renewals.map { item in
                "\(item.renewal.name), \(item.renewal.price.formatted(.currency(code: "USD")))"
            }).filter { !$0.isEmpty }.joined(separator: ", "))
            .accessibilityHint(renewals.isEmpty ? "Add a subscription on this date" : "View subscriptions on this date")
        }
    }

    @ViewBuilder
    private func plainDay(_ number: Int, today: Bool) -> some View {
        let label = Text(verbatim: "\(number)")
        if today {
            label
                .fontSemibold(size: 17)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.calendarHeading, in: .circle)
        } else {
            label.fontRegular(size: 17)
        }
    }

    private func sticker(plan: Renewal, count: Int, total: Decimal, today: Bool) -> some View {
        let strong = contrast == .increased
        return VStack(spacing: -5) {
            ZStack {
                SubscriptionIcon(name: plan.name, size: 29, category: review.icon(for: plan), logo: review.logo(for: plan))
                    .rotationEffect(SubscriptionIcon.tilt(for: plan.name))
                    .shadow(color: .black.opacity(0.13), radius: 2.5, y: 2)
                    .id(plan.id)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.8).combined(with: .opacity))
            }
            .overlay(alignment: .topLeading) {
                if count > 1 {
                    Text("+\(count - 1)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .padding(.horizontal, 3)
                        .frame(minHeight: 13)
                        .foregroundStyle(Color.calendarPaper)
                        .background(Color.calendarInk, in: Capsule())
                        .offset(x: -10, y: -4)
                }
            }
            Text(total, format: .currency(code: "USD"))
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
}

private extension RenewalMonth {
    var dateStyle: Date.FormatStyle {
        Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
    }
}
