import SwiftUI

struct SpendingScreen: View {
    let month: RenewalMonth
    let week: SpendingWeek
    let ledger: PurchaseLedger
    let selectedDate: Date
    let onMonthChange: (Date) -> Void
    let onDay: (Date) -> Void
    let onBudget: () -> Void
    let onAdd: () -> Void
    let onEdit: (Purchase) -> Void

    @State private var opened = Date.now

    var body: some View {
        CalendarLayout {
            MonthHeader(month: month, name: "spending", onMonthChange: onMonthChange)
        } heading: {
            VStack(spacing: 6) {
                WeeklyBudget(week: week)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onBudget)
                    .accessibilityIdentifier("spending.total")
                    .accessibilityHint("Change the weekly budget")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, onBudget)
                    .padding(.horizontal, MonthPage.textInset)
                MonthPager(month: month, onMonthChange: onMonthChange) { start, _ in
                    grid(RenewalMonth(date: start, today: month.today, calendar: month.calendar, plans: []))
                }
            }
        } list: { pinned in
            PurchaseList(date: selectedDate, month: month, purchases: ledger.purchases(on: selectedDate),
                         totalCents: ledger.cents(on: [selectedDate]), pinned: pinned, edit: onEdit)
        } controls: {
            AddButton(action: onAdd)
                .accessibilityLabel("Add purchase")
                .accessibilityIdentifier("spending.add")
        }
        .foregroundStyle(Color.calendarInk)
        .background(Color.calendarCanvas.ignoresSafeArea())
    }

    private func grid(_ page: RenewalMonth) -> some View {
        MonthGrid(month: page, name: "spending",
                  weekTotal: { Decimal(ledger.cents(on: page.dates[$0 * 7..<$0 * 7 + 7])) / 100 }) { date in
            SpendingDay(date: date, month: page, purchases: ledger.purchases(on: date), cents: ledger.cents(on: [date]),
                        selected: date == selectedDate, opened: opened) { onDay(date) }
        }
    }
}

private struct WeeklyBudget: View {
    let week: SpendingWeek

    var body: some View {
        AmountsWithRing(
            leading: (week.spentCents, "spent this week"),
            trailing: week.isOver ? (week.overCents, "over \(budget)") : (week.leftCents, "left of \(budget)"),
            share: week.share,
            isOver: week.isOver
        )
        .accessibilityLabel("Weekly budget")
    }

    private var budget: String {
        week.budgetCents.isMultiple(of: 100)
            ? (Decimal(week.budgetCents) / 100).formatted(.dollars.precision(.fractionLength(0)))
            : Renewal.money(week.budgetCents)
    }
}

private struct SpendingDay: View {
    let date: Date
    let month: RenewalMonth
    let purchases: [Purchase]
    let cents: Int
    let selected: Bool
    let opened: Date
    let onSelect: () -> Void

    private var neighbor: Bool { !month.interval.contains(date) || date == month.interval.end }
    private var today: Bool { date == month.today }
    private var number: Int { month.calendar.component(.day, from: date) }

    var body: some View {
        if neighbor && purchases.isEmpty {
            cell.accessibilityHidden(true)
        } else {
            Button(action: onSelect) {
                cell
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TactilePressButtonStyle(pressedScale: 0.94))
            .accessibilityLabel(date.formatted(month.dateStyle.weekday(.wide).month(.wide).day()))
            .accessibilityValue((today ? "Today, " : "") + (purchases.isEmpty ? "Nothing spent" : "\(Renewal.money(cents)) spent"))
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("spending.\(neighbor ? "neighbor" : "day").\(number)")
        }
    }

    @ViewBuilder
    private var cell: some View {
        if purchases.isEmpty {
            DayNumber(number: number, today: today, selected: selected)
                .foregroundStyle(neighbor ? Color.calendarOutside : .calendarInk)
        } else {
            DaySticker(items: purchases, total: Decimal(cents) / 100, today: today, opened: opened, name: \.name) { purchase in
                SubscriptionIcon(purchase: purchase, size: 29)
                    .overlay {
                        if selected && !today {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Color.calendarHeading, lineWidth: 1.5)
                                .padding(-3)
                        }
                    }
            }
        }
    }
}
