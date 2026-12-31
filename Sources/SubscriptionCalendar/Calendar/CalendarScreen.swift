import SwiftUI

struct CalendarScreen: View {
    let month: RenewalMonth
    let plans: [Renewal]
    let review: SubscriptionReview
    @Binding var sort: RenewalOrder
    @Binding var sharedDate: Date?
    let onSummary: () -> Void
    let onSelect: (Date) -> Void
    let onDay: (Date) -> Void
    let onEdit: (Renewal) -> Void
    let onAdd: (Date) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        CalendarLayout {
            MonthHeader(month: month, onMonthChange: onSelect)
        } heading: {
            heading
        } list: { pinned in
            RenewalList(month: month, review: review, sort: sort, pinned: pinned, edit: onEdit, add: addToMonth)
        } controls: {
            SortMenu(sort: $sort).disabled(month.events.count < 2)
            AddButton(action: addToMonth)
                .accessibilityLabel("Add subscription")
                .accessibilityIdentifier("subscriptions.add")
        }
        .allowsHitTesting(sharedDate == nil)
        .accessibilityElement(children: sharedDate == nil ? .contain : .ignore)
        .accessibilityHidden(true, isEnabled: sharedDate != nil)
        .overlayPreferenceValue(SharedDayAnchors.self) { anchors in
            GeometryReader { proxy in
                if let sharedDate, let anchor = anchors[sharedDate] {
                    let frame = proxy[anchor]
                    let center = CGPoint(x: frame.midX, y: frame.midY)
                    SharedDayCard(date: sharedDate, month: month, review: review,
                                  center: center, size: proxy.size) { plan in
                        showSharedDay(nil)
                        if let plan { onEdit(plan) } else { onAdd(sharedDate) }
                    } dismiss: {
                        showSharedDay(nil)
                    }
                    .transition(.opacity)
                }
            }
        }
        .onChange(of: month.first) { sharedDate = nil }
        .onChange(of: plans) { sharedDate = nil }
        .foregroundStyle(Color.calendarInk)
        .background(Color.calendarCanvas.ignoresSafeArea())
    }

    private var heading: some View {
        VStack(spacing: 6) {
            PaymentProgress(month: month)
                .contentShape(Rectangle())
                .onTapGesture(perform: onSummary)
                .accessibilityIdentifier("subscriptions.total")
                .accessibilityHint("View the full month and category totals")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, onSummary)
                .padding(.horizontal, MonthPage.textInset)

            SubscriptionCalendarView(month: month, plans: plans, review: review, highlightedDate: sharedDate,
                                     onMonthChange: onSelect) { date in
                if (month.grouped[date]?.count ?? 0) > 1 { showSharedDay(date) }
                else { onDay(date) }
            }
        }
    }

    private func addToMonth() {
        onAdd(month.current ? month.today : month.first)
    }

    private func showSharedDay(_ date: Date?) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { sharedDate = date }
    }
}
