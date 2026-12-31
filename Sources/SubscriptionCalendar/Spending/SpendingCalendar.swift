import SwiftUI

struct SpendingCalendar: View {
    let store: PurchaseStore
    let referenceDay: BillingDay?

    @Environment(\.timeZone) private var zone
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type

    @State private var now = Date.now
    @State private var focus: BillingDay?
    /// Nil follows today, so the list moves on at midnight.
    @State private var selected: BillingDay?
    @State private var route: Route?

    private enum Route: Identifiable {
        case purchase(Purchase?), budget

        var id: String {
            switch self {
            case .purchase(let purchase): purchase?.id.uuidString ?? "new"
            case .budget: "budget"
            }
        }
    }

    private var calendar: Calendar { .monthGrid(firstWeekday: SpendingWeek.firstWeekday, locale: locale, zone: zone) }

    var body: some View {
        page
            .background(Color.calendarCanvas.ignoresSafeArea())
            .accessibilityHidden(true, isEnabled: route != nil)
            .sheet(item: $route) { item in
                NavigationStack {
                    switch item {
                    case .purchase(let purchase):
                        PurchaseEditor(purchase: purchase, today: now, store: store, calendar: calendar) { savedDate in
                            route = nil
                            if let savedDate {
                                showMonth(savedDate)
                                selectDay(savedDate)
                            }
                        }
                    case .budget:
                        BudgetEditor(store: store) { route = nil }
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
    private var page: some View {
        if store.unavailable {
            ContentUnavailableView {
                Label("Purchases unavailable", systemImage: "lock")
            } description: {
                Text("We couldn’t read your saved purchases. No records have been replaced.")
            } actions: {
                Button("Try again") { store.reload() }
            }
        } else {
            SpendingScreen(
                month: RenewalMonth(date: focus?.date(in: calendar) ?? now, today: now, calendar: calendar, plans: []),
                week: SpendingWeek(containing: now, calendar: calendar, purchases: store.purchases,
                                   budgetCents: store.budgetCents),
                ledger: PurchaseLedger(store.purchases, calendar: calendar),
                selectedDate: selected?.date(in: calendar) ?? calendar.startOfDay(for: now),
                onMonthChange: { date in
                    showMonth(date)
                    selected = nil
                },
                onDay: selectDay,
                onBudget: { route = .budget },
                onAdd: { route = .purchase(nil) },
                onEdit: { route = .purchase($0) }
            )
        }
    }

    private func detents(for item: Route) -> Set<PresentationDetent> {
        guard type <= .large else { return [.large] }
        return switch item {
        case .purchase(nil): [.height(470), .large]
        case .purchase: [.height(530), .large]
        case .budget: [.height(260), .large]
        }
    }

    private func refresh() {
        now = referenceDay?.date(in: calendar) ?? Date.now
        if store.unavailable { store.reload() }
    }

    private func showMonth(_ date: Date) {
        guard let first = calendar.dateInterval(of: .month, for: date)?.start else { return }
        focus = calendar.isDate(date, equalTo: now, toGranularity: .month) ? nil : BillingDay(first, in: calendar)
    }

    private func selectDay(_ date: Date) {
        selected = calendar.isDate(date, inSameDayAs: now) ? nil : BillingDay(date, in: calendar)
    }
}
