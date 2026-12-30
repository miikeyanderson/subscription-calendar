import SwiftUI

struct SubscriptionDaySheet<Editor: View>: View {
    let date: Date
    let month: RenewalMonth
    let review: SubscriptionReview
    @ViewBuilder let editor: (Renewal?) -> Editor

    private var title: String {
        if date == month.today { return "Today" }
        let calendar = month.calendar
        let style = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.wide).day()
        return date.formatted(calendar.isDate(date, equalTo: month.today, toGranularity: .year) ? style : style.year())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(month.grouped[date] ?? []) { item in
                    NavigationLink {
                        editor(item.renewal)
                    } label: {
                        HStack(spacing: 12) {
                            SubscriptionRowLabel(plan: item.renewal, detail: item.renewal.cadence.name,
                                                 review: review)
                            Image(systemName: "chevron.forward")
                                .fontSemibold(size: 12)
                                .foregroundStyle(Color.calendarMuted)
                        }
                        .padding(16)
                        .calendarSurface()
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("subscriptions.schedule")
                }
            }
            .padding(20)
        }
        .background(Color.calendarCanvas.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { editor(nil) } label: {
                    Label("Add on this date", systemImage: "plus")
                }
                .accessibilityIdentifier("subscriptions.addOnDay")
            }
            ToolbarItem(placement: .topBarTrailing) { CloseButton() }
        }
    }
}
