import SwiftUI

enum RenewalOrder: String, CaseIterable {
    case date = "By date"
    case price = "By price"
    case name = "By name"

    func sorted(_ month: RenewalMonth) -> [RenewalOccurrence] {
        let paid = month.events.filter { month.timing(of: $0.date) == .paid }
        let unpaid = month.events.filter { month.timing(of: $0.date) != .paid }
        return sorted(unpaid) + sorted(paid)
    }

    private func sorted(_ items: [RenewalOccurrence]) -> [RenewalOccurrence] {
        switch self {
        case .date: items
        case .price: items.sorted { $0.renewal.price > $1.renewal.price }
        case .name: items.sorted { $0.renewal.name.localizedStandardCompare($1.renewal.name) == .orderedAscending }
        }
    }
}

struct RenewalList: View {
    let month: RenewalMonth
    let review: SubscriptionReview
    let sort: RenewalOrder
    let pinned: Bool
    let edit: (Renewal) -> Void
    let add: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var items: [RenewalOccurrence] {
        sort.sorted(month)
    }

    var body: some View {
        Group {
            if pinned {
                ScrollView { content }
                    .padding(.top, 16)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicators(.hidden)
                    .id(month.first)
                    .transition(.opacity)
                    .accessibilityIdentifier("subscriptions.upcoming")
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: reduceMotion ? 0.12 : 0.26), value: month.first)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(month.past ? "Scheduled" : "Upcoming")
                .fontSemibold(size: 20)
                .tracking(-0.35)
                .foregroundStyle(Color.calendarHeading)
                .accessibilityAddTraits(.isHeader)
                .frame(minHeight: 34, alignment: .top)
            entries(items)
        }
        .padding(.top, pinned ? 0 : 16)
    }

    private func entries(_ rows: [RenewalOccurrence]) -> some View {
        LazyVStack(spacing: 0) {
            if month.outstanding.isEmpty {
                if !month.events.isEmpty {
                    Text("No more renewals this month")
                        .fontRegular(size: 15)
                        .foregroundStyle(Color.calendarDetail)
                        .padding(.vertical, 8)
                }
                Button(action: add) {
                    Label("Add a subscription", systemImage: "plus.circle.fill")
                        .fontSemibold(size: 16)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.calendarMenu, in: .capsule)
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityIdentifier("subscriptions.addEmpty")
            }
            ForEach(rows) { item in
                SubscriptionRow(plan: item.renewal, date: dateDescription(item.date),
                                timing: month.timing(of: item.date), review: review) {
                    edit(item.renewal)
                }
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.32), value: sort)
    }

    private func dateDescription(_ date: Date) -> String {
        let calendar = month.calendar
        let style = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
        if date == month.today { return "Today, \(date.formatted(style))" }
        if calendar.date(byAdding: .day, value: 1, to: month.today) == date {
            return "Tomorrow, \(date.formatted(style))"
        }
        return date.formatted(style.weekday(.wide))
    }
}

struct SortMenu: View {
    @Binding var sort: RenewalOrder

    var body: some View {
        Menu {
            Picker("Sort by", selection: $sort) {
                ForEach(RenewalOrder.allCases, id: \.self) { order in
                    Text(order.rawValue).tag(order)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(sort.rawValue)
                    .fontSemibold(size: 16)
                    .tracking(-0.2)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .bold))
            }
            .padding(.horizontal, 18)
            .frame(height: 48)
            .glass(in: .capsule)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityIdentifier("subscriptions.sort")
    }
}

struct SubscriptionRow: View {
    let plan: Renewal
    let date: String
    let timing: RenewalTiming
    let review: SubscriptionReview
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SubscriptionRowLabel(plan: plan, date: date, timing: timing, review: review)
                .frame(minHeight: 47)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityValue(timing == .paid ? "Paid" : "")
        .accessibilityHint("Edit subscription")
        .accessibilityIdentifier("subscriptions.renewal")
    }
}

struct SubscriptionRowLabel: View {
    let plan: Renewal
    var date: String?
    var timing = RenewalTiming.later
    var detail: String?
    let review: SubscriptionReview
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 11) {
            SubscriptionIcon(name: plan.name, size: 32, category: review.icon(for: plan), logo: review.logo(for: plan))
                .opacity(timing == .paid ? 0.3 : 1)
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: detail == nil ? .lastTextBaseline : .center))
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    if let date {
                        Text(date)
                            .fontSemibold(size: 12)
                            .tracking(-0.05)
                            .foregroundStyle(dateColor)
                    }
                    Text(plan.name)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                        .fontSemibold(size: 15)
                        .tracking(-0.15)
                    if let detail {
                        Text(detail)
                            .fontRegular(size: 12)
                            .tracking(-0.05)
                            .foregroundStyle(Color.calendarDetail)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(plan.price, format: .currency(code: "USD"))
                    .fontSemibold(size: 15)
                    .tracking(-0.35)
                    .offset(y: detail == nil ? 0 : -1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .foregroundStyle(timing == .paid ? Color.calendarPaid : .calendarInk)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
    }

    private var dateColor: Color {
        switch timing {
        case .paid: .calendarPaid
        case .thisWeek: .calendarDate
        case .later: .calendarLaterDate
        }
    }
}
