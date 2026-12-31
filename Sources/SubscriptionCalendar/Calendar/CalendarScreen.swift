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
            // Keep the calendar stationary when the list scrolls. Short viewports
            // and larger type need a single scroll surface to reach every row.
            let inset = min(24, max(10, (geometry.size.width - 342) / 2))
            let room = geometry.size.height
            let pinned = room >= 680 && typeSize <= .xLarge

            VStack(spacing: 0) {
                navigation(screen: geometry.size)
                if pinned {
                    heading(inset: inset, screen: geometry.size)
                        .zIndex(1)
                    renewals(pinned: true, screen: geometry.size)
                        .padding(.horizontal, inset + 1)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            heading(inset: inset, screen: geometry.size)
                                .zIndex(1)
                            renewals(pinned: false, screen: geometry.size)
                                .padding(.horizontal, inset + 1)
                        }
                        .padding(.bottom, 24)
                    }
                    .scrollClipDisabled()
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 12) {
                HStack(spacing: 12) {
                    // Hiding this in a short month would move the arrows from under the finger.
                    SortMenu(sort: $sort).disabled(month.outstanding.count < 2)
                    MonthArrows(month: month, onMonthChange: onSelect)
                    Spacer(minLength: 0)
                    addButton
                }
                .foregroundStyle(.primary)
                .environment(\.colorScheme, .dark)
                .padding(.horizontal, 28)
                .padding(.bottom, 28 - geometry.safeAreaInsets.bottom)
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
        MonthHeader(month: month, onMonthChange: onSelect)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background {
                // The dark list is wider than the column. Cover all of it when it scrolls under the title.
                Color.calendarPaper
                    .ignoresSafeArea(edges: .top)
                    .padding(.horizontal, -screen.width)
            }
            .zIndex(2)
    }

    private var addButton: some View {
        Button {
            onAdd(month.current ? month.today : month.first)
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 21, weight: .medium))
                .frame(width: 48, height: 48)
                .glass(in: .circle)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("Add subscription")
        .accessibilityIdentifier("subscriptions.add")
    }

    private func heading(inset: CGFloat, screen: CGSize) -> some View {
        // The last week leaves about 10 points below its prices, which makes this gap look like the 20 below.
        VStack(spacing: 10) {
            SubscriptionCalendarView(month: month, plans: plans, review: review, highlightedDate: sharedDate,
                                     onMonthChange: onSelect) { date in
                if (month.grouped[date]?.count ?? 0) > 1 { showSharedDay(date) }
                else { onDay(date) }
            }

            PaymentProgress(month: month)
                .contentShape(Rectangle())
                .onTapGesture(perform: onSummary)
                .accessibilityIdentifier("subscriptions.total")
                .accessibilityHint("View the full month and category totals")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, onSummary)
                .padding(.horizontal, inset + 1)
        }
        .padding(.bottom, 20)
        .background {
            // Reach the screen edges from the centered column, and stay light when the page bounces.
            Color.calendarPaper
                .padding(.horizontal, -screen.width)
                .padding(.top, -screen.height)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The list is always dark. In light appearance the calendar stays light above it.
    private func renewals(pinned: Bool, screen: CGSize) -> some View {
        RenewalList(month: month, review: review, sort: sort, pinned: pinned, edit: onEdit) {
            onAdd(month.current ? month.today : month.first)
        }
        .padding(.top, 6)
        .background {
            // Reach the screen edges from the centered column, and stay dark when the list bounces.
            Color.calendarCanvas
                .padding(.horizontal, -screen.width)
                .padding(.bottom, -screen.height)
        }
        .environment(\.colorScheme, .dark)
    }
}

extension View {
    @ViewBuilder
    func glass(in shape: some Shape) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
                .contentShape(shape)
        } else {
            background(.ultraThinMaterial, in: shape)
                .contentShape(shape)
        }
    }
}
