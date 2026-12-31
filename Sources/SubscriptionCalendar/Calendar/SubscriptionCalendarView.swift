import SwiftUI

struct SubscriptionCalendarView: View {
    let month: RenewalMonth
    let plans: [Renewal]
    let review: SubscriptionReview
    let highlightedDate: Date?
    let onMonthChange: (Date) -> Void
    let onDay: (Date) -> Void

    var body: some View {
        MonthPager(month: month, onMonthChange: onMonthChange) { start, shown in
            MonthPage(month: RenewalMonth(date: start, today: month.today, calendar: month.calendar, plans: plans),
                      review: review, highlightedDate: highlightedDate, onDay: onDay)
                // A date can also show on the page beside this one, which must not take over its card.
                .transformPreference(SharedDayAnchors.self) { if !shown { $0 = [:] } }
        }
    }
}

/// The month above the calendar. It stays in place while the pages slide.
struct MonthHeader: View {
    let month: RenewalMonth
    var name = "subscriptions"
    let onMonthChange: (Date) -> Void

    var body: some View {
        HStack(spacing: 12) {
            title.frame(maxWidth: .infinity, alignment: .leading)
            MonthArrows(month: month, name: name, onMonthChange: onMonthChange)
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
        .accessibilityIdentifier("\(name).month")
    }
}

private struct MonthArrows: View {
    let month: RenewalMonth
    let name: String
    let onMonthChange: (Date) -> Void

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.backward", label: "Previous month", offset: -1)
                .accessibilityIdentifier("\(name).previousMonth")
            arrow("chevron.forward", label: "Next month", offset: 1)
                .accessibilityIdentifier("\(name).nextMonth")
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

struct MonthPage: View {
    let month: RenewalMonth
    let review: SubscriptionReview
    let highlightedDate: Date?
    let onDay: (Date) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opened = Date.now

    /// The month and the payments start this far from the edge.
    static let textInset: CGFloat = 16
    private static let secondsPerSubscription = 4.0

    var body: some View {
        MonthGrid(month: month, name: "subscriptions", weekTotal: month.total(ofWeek:), day: day)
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
        VStack(spacing: -5) {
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
            PriceTag(total: total, today: today)
        }
    }
}
