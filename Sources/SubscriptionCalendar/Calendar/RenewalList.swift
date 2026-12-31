import SwiftUI

enum RenewalOrder: String, CaseIterable {
    case date = "By date"
    case price = "By price"
    case name = "By name"

    func sorted(_ items: [RenewalOccurrence]) -> [RenewalOccurrence] {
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
    @Binding var sort: RenewalOrder
    let pinned: Bool
    let edit: (Renewal) -> Void
    let add: () -> Void

    @State private var scrolled = false
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var items: [RenewalOccurrence] {
        sort.sorted(month.outstanding)
    }

    var body: some View {
        let rows = items
        VStack(alignment: .leading, spacing: 2) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
            layout {
                Text(month.past ? "Scheduled" : "Upcoming")
                    .fontSemibold(size: 20)
                    .tracking(-0.35)
                    .foregroundStyle(Color.calendarHeading)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if rows.count > 1 { sortMenu }
            }
            .frame(minHeight: 44)

            if pinned {
                ScrollView {
                    entries(rows)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.visibleRect.minY > 1
                } action: { _, scrolled in
                    self.scrolled = scrolled
                }
                .overlay(alignment: .top) {
                    if contrast != .increased && scrolled { listFade }
                }
                .id(month.first)
                .transition(.opacity)
                .accessibilityIdentifier("subscriptions.upcoming")
            } else {
                entries(rows)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: reduceMotion ? 0.12 : 0.26), value: month.first)
    }

    private var listFade: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(Color.calendarCanvas.opacity(0.75))
            .mask(LinearGradient(colors: [.clear, .black], startPoint: .bottom, endPoint: .top))
            .frame(height: 14)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort by", selection: $sort) {
                ForEach(RenewalOrder.allCases, id: \.self) { order in
                    Text(order.rawValue).tag(order)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(sort.rawValue)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
            }
            .fontSemibold(size: 13)
            .tracking(-0.14)
            .foregroundStyle(Color.calendarMenuText)
            .padding(.horizontal, 10)
            .frame(minHeight: 29)
            .background(Color.calendarMenu, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("subscriptions.sort")
    }

    private func entries(_ rows: [RenewalOccurrence]) -> some View {
        LazyVStack(spacing: 0) {
            if rows.isEmpty {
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
                SubscriptionRow(plan: item.renewal, date: dateDescription(item.date), review: review) {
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

struct SubscriptionRow: View {
    let plan: Renewal
    let date: String
    let review: SubscriptionReview
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SubscriptionRowLabel(plan: plan, date: date, review: review)
                .frame(minHeight: 47)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit subscription")
        .accessibilityIdentifier("subscriptions.renewal")
    }
}

struct SubscriptionRowLabel: View {
    let plan: Renewal
    var date: String?
    var detail: String?
    let review: SubscriptionReview
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 11) {
            SubscriptionIcon(name: plan.name, size: 32, category: review.icon(for: plan), logo: review.logo(for: plan))
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: detail == nil ? .lastTextBaseline : .center))
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    if let date {
                        Text(date)
                            .fontSemibold(size: 12)
                            .tracking(-0.05)
                            .foregroundStyle(Color.calendarDate)
                    }
                    Text(plan.name)
                        .lineLimit(nil)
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
        .foregroundStyle(Color.calendarInk)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
    }
}
