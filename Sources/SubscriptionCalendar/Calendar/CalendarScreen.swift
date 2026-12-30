import SwiftUI

struct CalendarScreen: View {
    let month: RenewalMonth
    let plans: [Renewal]
    let review: SubscriptionReview
    @Binding var sort: RenewalOrder
    let onSummary: () -> Void
    let onSelect: (Date) -> Void
    let onDay: (Date) -> Void
    let onEdit: (Renewal) -> Void
    let onAdd: (Date) -> Void

    @State private var sharedDate: Date?

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            // Keep the paper stationary when the list scrolls. Short viewports
            // and larger type need a single scroll surface to reach every row.
            let inset = min(24, max(10, (geometry.size.width - 342) / 2))
            let room = geometry.size.height
            let pinned = room >= 680 && typeSize <= .xLarge
            let compact = room < 750

            VStack(spacing: 0) {
                navigation(screen: geometry.size)
                if pinned {
                    heading(compact: compact)
                        .padding(.horizontal, inset)
                        .zIndex(1)
                    renewals(pinned: true, screen: geometry.size)
                        .padding(.horizontal, inset + 1)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            heading(compact: true)
                                .zIndex(1)
                            renewals(pinned: false, screen: geometry.size)
                                .padding(.horizontal, 1)
                        }
                        .padding(.horizontal, inset)
                        .padding(.bottom, 24)
                    }
                    .scrollClipDisabled()
                }
            }
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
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
        }
        .foregroundStyle(Color.calendarInk)
        .background(Color.calendarCanvas.ignoresSafeArea())
    }

    private func showSharedDay(_ date: Date?) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { sharedDate = date }
    }

    private func navigation(screen: CGSize) -> some View {
        ZStack {
            Text("Subscriptions")
                .fontSemibold(size: 20)
                .tracking(-0.32)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 56)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Spacer()
                Button {
                    onAdd(month.current ? month.today : month.first)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 21, weight: .medium, design: .rounded))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Add subscription")
                .accessibilityIdentifier("subscriptions.add")
            }
            .foregroundStyle(Color.calendarControl)
            .buttonStyle(TactilePressButtonStyle())
            .padding(.horizontal, 10)
        }
        .frame(minHeight: 48)
        .background {
            // The dark list is wider than the column. Cover all of it when it scrolls under the title.
            Color.calendarCanvas
                .ignoresSafeArea(edges: .top)
                .padding(.horizontal, -screen.width)
        }
        .zIndex(2)
    }

    private func heading(compact: Bool) -> some View {
        VStack(spacing: compact ? 22 : 40) {
            VStack(spacing: 4) {
                CalendarTotal(amount: Decimal(month.cents) / 100)
                    .frame(height: 60)
                    .offset(y: 1.15)
                Text(month.caption)
                    .fontRegular(size: 15)
                    .tracking(-0.02)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.calendarDetail)
                    .frame(minHeight: 20)
                    .id(month.caption)
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeIn(duration: 0.14).delay(0.14)),
                        removal: .opacity.animation(.easeOut(duration: 0.14))
                    ))
            }
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture(perform: onSummary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(month.caption))
            .accessibilityValue(Text(Decimal(month.cents) / 100, format: .currency(code: "USD")))
            .accessibilityIdentifier("subscriptions.total")
            .accessibilityHint("View the full month and category totals")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, onSummary)
            .padding(.top, compact ? 9 : 19)

            SubscriptionCalendarView(month: month, plans: plans, review: review, highlightedDate: sharedDate,
                                     onMonthChange: onSelect) { date in
                if (month.grouped[date]?.count ?? 0) > 1 { showSharedDay(date) }
                else { onDay(date) }
            }
                .zIndex(1)
        }
        .padding(.bottom, compact ? 16 : 28)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The list is always dark. In light appearance the calendar stays light above it.
    private func renewals(pinned: Bool, screen: CGSize) -> some View {
        RenewalList(month: month, review: review, sort: $sort, pinned: pinned, edit: onEdit) {
            onAdd(month.current ? month.today : month.first)
        }
        .padding(.top, 8)
        .background {
            // Reach the screen edges from the centered column, and stay dark when the list bounces.
            Color.calendarCanvas
                .padding(.horizontal, -screen.width)
                .padding(.bottom, -screen.height)
        }
        .environment(\.colorScheme, .dark)
    }
}

extension RenewalMonth {
    var caption: String {
        if current { return "Remaining this month" }
        let name = first.formatted(Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.wide))
        return past ? "Scheduled in \(name)" : "Due in \(name)"
    }
}

/// Roll only the changing places. The currency mark, separator and any
/// unchanged digits remain crisp while their neighbors move.
private struct CalendarTotal: View {
    let amount: Decimal
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let formatted = amount.formatted(.currency(code: "USD").locale(locale))
        let characters = Array(formatted)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: -1.15) {
                ForEach(characters.indices, id: \.self) { index in
                    let character = String(characters[index])
                    ZStack {
                        Text(verbatim: character)
                            .id(character)
                            .transition(reduceMotion ? .opacity : .push(from: .bottom))
                    }
                    .animation(reduceMotion ? .easeInOut(duration: 0.12)
                               : .easeInOut(duration: 0.26).delay(Double(min(index, 6)) * 0.021),
                               value: character)
                }
            }
            .fixedSize()
            .clipped()
            Text(verbatim: formatted)
                .minimumScaleFactor(0.30)
        }
        .font(.system(size: 49, weight: .semibold, design: .rounded))
        .lineLimit(1)
    }
}
