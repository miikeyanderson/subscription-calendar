import SwiftUI

extension RenewalMonth {
    struct Group: Identifiable {
        let id: RenewalKind
        let cents: Int
        let count: Int
    }

    var period: String { format(first, .dateTime.month(.wide).year()) }

    var amountLabel: String {
        let month = format(first, .dateTime.month(.wide))
        if current { return "Remaining in \(month)" }
        return past ? "Scheduled in \(month)" : "Due in \(month)"
    }

    var fullAmount: Int { events.reduce(0) { $0 + $1.renewal.cents } }

    var groups: [Group] {
        Dictionary(grouping: events, by: \.renewal.kind).map { category, entries in
            Group(id: category, cents: entries.reduce(0) { $0 + $1.renewal.cents }, count: entries.count)
        }.sorted {
            if $0.cents == $1.cents { return $0.id.rawValue < $1.id.rawValue }
            return $0.cents > $1.cents
        }
    }
}

struct CategoryBreakdown: View {
    let page: RenewalMonth
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let categories = page.groups
        let total = page.fullAmount
        VStack(alignment: .leading, spacing: 18) {
            Text("Full month by category")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(categories) { group in
                let layout = type.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                    : AnyLayout(HStackLayout(spacing: 8))
                VStack(alignment: .leading, spacing: 8) {
                    layout {
                        Label(group.id.name, systemImage: group.id.symbol)
                            .font(.body.weight(.medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(Renewal.money(group.cents))
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                    }
                    GeometryReader { bounds in
                        Capsule()
                            .fill(Color.calendarMenu)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Color.calendarInk)
                                    .frame(width: max(6, bounds.size.width * CGFloat(group.cents) / CGFloat(max(1, total))))
                            }
                    }
                    .frame(height: 7)
                    .accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(20)
        .calendarSurface()
    }
}

struct MonthDetail: View {
    let page: RenewalMonth
    let review: SubscriptionReview
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Scheduled in \(page.period)").font(.subheadline.weight(.medium))
                    Text(Renewal.money(page.fullAmount))
                        .font(.largeTitle.bold())
                        .lineLimit(1).minimumScaleFactor(0.45)
                        .accessibilityLabel("Full month total")
                        .accessibilityValue(Renewal.money(page.fullAmount))
                        .accessibilityIdentifier("summary.full")
                    Text(page.events.count == 1 ? "1 renewal" : "\(page.events.count) renewals")
                        .font(.subheadline)
                    if page.current {
                        Divider().padding(.vertical, 7)
                        LabeledContent("Earlier dates", value: Renewal.money(page.fullAmount - page.cents))
                        LabeledContent("Remaining", value: Renewal.money(page.cents))
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.calendarInk)
                            .accessibilityIdentifier("summary.remaining")
                    }
                }
                .foregroundStyle(Color.calendarInk)
                .tint(.calendarInk)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
                .calendarSurface()
                if !page.events.isEmpty {
                    CategoryBreakdown(page: page)
                    Text("All scheduled renewals")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    LazyVStack(spacing: 0) {
                        ForEach(page.events) { event in
                            if event.id != page.events.first?.id { Divider().padding(.leading, 43) }
                            SubscriptionRowLabel(
                                plan: event.renewal,
                                detail: page.format(event.date, .dateTime.weekday(.abbreviated).month(.abbreviated).day()),
                                review: review
                            )
                            .frame(minHeight: 54)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, 16)
                    .calendarSurface()
                }
                Text("These amounts follow the dates you entered. This app doesn’t check whether a payment went through.")
                    .font(.subheadline).foregroundStyle(Color.calendarMenuText)
            }
            .frame(maxWidth: 550)
            .frame(maxWidth: .infinity)
            .padding(20)
        }
        .calendarPage()
        .navigationTitle("Month summary")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    LocalPrivacy()
                } label: {
                    Label("Privacy policy", systemImage: "hand.raised")
                }
                .accessibilityIdentifier("subscriptions.privacy")
            }
            ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() }.labelStyle(.iconOnly) }
        }
    }
}
