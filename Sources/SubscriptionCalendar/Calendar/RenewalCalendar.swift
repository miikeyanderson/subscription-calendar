import SwiftUI

struct RenewalCalendar: View {
    let store: RenewalStore
    @Binding private var sharedDate: Date?
    private let referenceDay: BillingDay?

    init(store: RenewalStore, sharedDate: Binding<Date?>, referenceDay: BillingDay? = nil, initialMonth: BillingDay? = nil) {
        self.store = store
        _sharedDate = sharedDate
        self.referenceDay = referenceDay
        _focus = State(initialValue: initialMonth)
    }

    private var review: SubscriptionReview { SubscriptionReview(logos: store.logos) }

    @Environment(\.timeZone) private var zone
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    @State private var now = Date.now
    @State private var focus: BillingDay?
    @State private var route: Route?
    @State private var order = RenewalOrder.date

    private enum Route: Identifiable {
        case day(Date), editor(Renewal), summary

        var id: String {
            switch self {
            case .day(let date): "day-\(date)"
            case .editor(let renewal): renewal.id.uuidString
            case .summary: "summary"
            }
        }
    }

    private var calendar: Calendar { .monthGrid(firstWeekday: 2, locale: locale, zone: zone) }

    private var model: RenewalMonth {
        RenewalMonth(date: focus?.date(in: calendar) ?? now, today: now, calendar: calendar, plans: store.plans)
    }

    var body: some View {
        let page = model
        calendarPage(page)
            .background(Color.calendarCanvas.ignoresSafeArea())
            .accessibilityHidden(true, isEnabled: route != nil)
            .sheet(item: $route) { item in
                NavigationStack {
                    switch item {
                    case .editor(let plan):
                        editor(plan, pushed: false)
                    case .day(let date):
                        SubscriptionDaySheet(date: date, month: page, review: review) { renewal in
                            editor(renewal ?? draft(date), pushed: true)
                        }
                    case .summary:
                        MonthDetail(page: page, review: review)
                    }
                }
                .presentationDetents(detents(for: item))
                .presentationDragIndicator(.visible)
                .fontDesign(.rounded)
                .tint(.calendarInk)
            }
            .onAppear(perform: refresh)
            .onChange(of: zone) { refresh() }
            .onChange(of: phase) { if phase == .active { refresh() } }
            .task {
                for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
                    refresh()
                }
            }
    }

    @ViewBuilder
    private func calendarPage(_ page: RenewalMonth) -> some View {
        if store.unavailable {
            ContentUnavailableView {
                Label("Calendar unavailable", systemImage: "lock")
            } description: {
                Text("We couldn’t read your saved subscriptions. No records have been replaced.")
            } actions: {
                Button("Try again") { store.reload() }
            }
        } else {
            CalendarScreen(
                month: page, plans: store.plans, review: review, sort: $order, sharedDate: $sharedDate,
                onSummary: { route = .summary },
                onSelect: select,
                onDay: { date in
                    route = page.grouped[date] == nil ? .editor(draft(date)) : .day(date)
                },
                onEdit: { route = .editor($0) },
                onAdd: { route = .editor(draft($0)) }
            )
        }
    }

    private func detents(for item: Route) -> Set<PresentationDetent> {
        switch item {
        case .editor(let plan) where type <= .large:
            let editing = store.plans.contains { $0.id == plan.id }
            return [.height(editing ? 510 : 450), .large]
        default:
            return [.large]
        }
    }

    private func refresh() {
        now = referenceDay?.date(in: calendar) ?? Date.now
        if store.unavailable { store.reload() }
    }

    private func draft(_ date: Date) -> Renewal {
        var plan = Renewal(name: "", cents: 0, start: BillingDay(date, in: calendar))
        plan.iconKey = "automatic"
        return plan
    }

    private func editor(_ plan: Renewal, pushed: Bool) -> some View {
        SubscriptionEditor(plan: plan, store: store, calendar: calendar, review: review, pushed: pushed) { newDate in
            route = nil
            if let newDate { select(newDate) }
        }
    }

    private func select(_ date: Date) {
        guard let first = calendar.dateInterval(of: .month, for: date)?.start else { return }
        focus = calendar.isDate(date, equalTo: now, toGranularity: .month) ? nil : BillingDay(first, in: calendar)
    }
}
