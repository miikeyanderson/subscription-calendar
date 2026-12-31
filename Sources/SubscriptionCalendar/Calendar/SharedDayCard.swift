import SwiftUI

/// Resolve the live cell in the screen's coordinate space. The paper can
/// move when the type size, number of weeks or scroll position changes.
struct SharedDayAnchors: PreferenceKey {
    typealias Value = [Date: Anchor<CGRect>]
    static var defaultValue: Value { [:] }

    static func reduce(value: inout Value, nextValue: () -> Value) {
        value.merge(nextValue(), uniquingKeysWith: { _, newest in newest })
    }
}

nonisolated struct SharedDayPlacement {
    static let gap: CGFloat = 26
    static let radius: CGFloat = 23

    let above: Bool
    let frame: CGRect
    let stemX: CGFloat

    init(in size: CGSize, center: CGPoint, preferredHeight: CGFloat) {
        let width = min(320, size.width - 16)
        let upper = max(0, center.y - Self.gap - 8)
        let lower = max(0, size.height - center.y - Self.gap - 8)
        above = upper >= preferredHeight || upper >= lower
        // At the edges shift the card toward the cell, preserving enough
        // room between the stem and each rounded corner.
        let clearance = min(52, width / 2)
        let left = min(max((size.width - width) / 2, center.x - width + clearance), center.x - clearance)
        let x = max(8, min(left, size.width - width - 8))
        stemX = center.x - x
        frame = CGRect(x: x, y: above ? 8 : center.y + Self.gap,
                       width: width, height: above ? upper : lower)
    }
}

/// A continuous silhouette casts one shadow around the card and its date.
nonisolated private struct DayBubble: Shape {
    let stemX: CGFloat
    let above: Bool

    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let bottom = rect.height
        let r = SharedDayPlacement.radius
        let centerY = bottom + SharedDayPlacement.gap
        let corner = max(3, min(20, min(stemX, width - stemX) - r - 9))
        let shoulder = min(18, min(stemX, width - stemX) - r - corner)
        var path = Path()
        path.move(to: CGPoint(x: corner, y: 0))
        path.addLine(to: CGPoint(x: width - corner, y: 0))
        path.addQuadCurve(to: CGPoint(x: width, y: corner), control: CGPoint(x: width, y: 0))
        path.addLine(to: CGPoint(x: width, y: bottom - corner))
        path.addQuadCurve(to: CGPoint(x: width - corner, y: bottom), control: CGPoint(x: width, y: bottom))
        path.addLine(to: CGPoint(x: stemX + r + shoulder, y: bottom))
        path.addCurve(to: CGPoint(x: stemX + r, y: centerY),
                      control1: CGPoint(x: stemX + r, y: bottom),
                      control2: CGPoint(x: stemX + r, y: centerY - 13))
        path.addArc(center: CGPoint(x: stemX, y: centerY), radius: r,
                    startAngle: .zero, endAngle: .degrees(180), clockwise: false)
        path.addCurve(to: CGPoint(x: stemX - r - shoulder, y: bottom),
                      control1: CGPoint(x: stemX - r, y: centerY - 13),
                      control2: CGPoint(x: stemX - r, y: bottom))
        path.addLine(to: CGPoint(x: corner, y: bottom))
        path.addQuadCurve(to: CGPoint(x: 0, y: bottom - corner), control: CGPoint(x: 0, y: bottom))
        path.addLine(to: CGPoint(x: 0, y: corner))
        path.addQuadCurve(to: CGPoint(x: corner, y: 0), control: .zero)
        path.closeSubpath()
        if !above {
            path = path.applying(CGAffineTransform(translationX: 0, y: bottom).scaledBy(x: 1, y: -1))
        }
        return path
    }
}

struct DayCardScrim: View {
    let dismiss: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Color.black.opacity(scheme == .dark ? 0.45 : 0.126)
            .ignoresSafeArea()
            .onTapGesture(perform: dismiss)
            .accessibilityHidden(true)
    }
}

struct SharedDayCard: View {
    let date: Date
    let month: RenewalMonth
    let review: SubscriptionReview
    let center: CGPoint
    let size: CGSize
    let edit: (Renewal?) -> Void
    let dismiss: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric private var rowHeight: CGFloat = 44
    @ScaledMetric private var headingHeight: CGFloat = 50
    @AccessibilityFocusState private var focused: Bool

    private var items: [RenewalOccurrence] { month.grouped[date] ?? [] }

    var body: some View {
        let layout = SharedDayPlacement(in: size, center: center,
                                        preferredHeight: headingHeight + 16 + rowHeight * CGFloat(items.count))
        let frame = layout.frame
        ZStack(alignment: .topLeading) {
            DayCardScrim(dismiss: dismiss)

            VStack(spacing: 0) {
                header
                Rectangle().fill(Color.calendarEdge).frame(height: 0.55)
                ViewThatFits(in: .vertical) {
                    rows.fixedSize(horizontal: false, vertical: true)
                    ScrollView { rows }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicators(.hidden)
                        .accessibilityIdentifier("subscriptions.dayList")
                        .padding(.bottom, 10)
                }
            }
            .padding(.horizontal, 18)
            .frame(width: frame.width)
            .background {
                DayBubble(stemX: layout.stemX, above: layout.above)
                    .fill(Color.calendarPaper)
                    .shadow(color: .black.opacity(0.115), radius: 16, y: 9)
                    .shadow(color: .black.opacity(0.035), radius: 3, y: 2)
            }
            .frame(height: frame.height, alignment: layout.above ? .bottom : .top)
            .position(x: frame.midX, y: frame.midY)

            Button { edit(nil) } label: {
                Text(verbatim: "\(month.calendar.component(.day, from: date))")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.calendarPaper)
                    .frame(width: 34, height: 34)
                    .background(Color.calendarInk, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("Add another subscription on this date")
            .accessibilityIdentifier("subscriptions.addOnDay")
            .position(center)
        }
        .frame(width: size.width, height: size.height)
        .foregroundStyle(Color.calendarInk)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, dismiss)
        .accessibilityAction(named: "Dismiss", dismiss)
        .onAppear { focused = true }
    }

    private var header: some View {
        let style = Date.FormatStyle(calendar: month.calendar, timeZone: month.calendar.timeZone).month(.wide).day()
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3)) : AnyLayout(HStackLayout())
        return layout {
            Text(date, format: style)
                .fontSemibold(size: 18)
                .tracking(-0.38)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(month.total(on: date), format: .currency(code: "USD"))
                .fontSemibold(size: 20)
                .tracking(-0.35)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .layoutPriority(1)
        }
        .offset(y: 0.8)
        .frame(minHeight: headingHeight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("subscriptions.dayTotal")
        .accessibilityFocused($focused)
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                let plan = item.renewal
                Button { edit(plan) } label: {
                    HStack(spacing: 12) {
                        SubscriptionIcon(name: plan.name, size: 30, category: review.icon(for: plan), logo: review.logo(for: plan))
                        let layout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 1)) : AnyLayout(HStackLayout())
                        layout {
                            Text(plan.name)
                                .fontMedium(size: 17)
                                .tracking(-0.25)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(plan.price, format: .currency(code: "USD"))
                                .fontRegular(size: 17)
                                .tracking(-0.08)
                                .foregroundStyle(Color.calendarMenuText)
                                .minimumScaleFactor(0.6)
                                .lineLimit(1)
                        }
                    }
                    .frame(minHeight: rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityIdentifier("subscriptions.schedule")
                .accessibilityHint("Edit subscription")
            }
        }
        .padding(.vertical, 8)
    }
}
