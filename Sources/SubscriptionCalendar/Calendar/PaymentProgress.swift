import SwiftUI

/// What is left to pay in a month beside what has already come due.
struct PaymentProgress: View {
    let month: RenewalMonth

    var body: some View {
        AmountsWithRing(leading: (month.leftCents, "left to pay"), trailing: (month.paidCents, "paid so far"),
                        share: month.paidShare)
            .accessibilityLabel("Payments")
    }
}

/// Two amounts with a ring between them that fills as the share grows.
struct AmountsWithRing: View {
    typealias Amount = (cents: Int, caption: String)

    let leading: Amount
    let trailing: Amount
    let share: Double
    /// Shows the trailing amount and the ring in red.
    var isOver = false

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric private var amountWidth: CGFloat = 112

    var body: some View {
        HStack(spacing: 12) {
            label(leading)
            if !typeSize.isAccessibilitySize {
                ShareRing(share: share, color: isOver ? .calendarDate : .calendarHeading)
            }
            label(trailing).foregroundStyle(isOver ? Color.calendarDate : .calendarInk)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Renewal.money(leading.cents)) \(leading.caption), \(Renewal.money(trailing.cents)) \(trailing.caption)")
    }

    private func label(_ amount: Amount) -> some View {
        VStack(spacing: 1) {
            RollingAmount(cents: amount.cents)
            Text(amount.caption)
                .fontRegular(size: 14)
                .foregroundStyle(Color.calendarDetail)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        // Equal widths keep the ring centered whatever the amounts are.
        .frame(maxWidth: amountWidth)
    }
}

private struct ShareRing: View {
    let share: Double
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .strokeBorder(Color.calendarMenu, lineWidth: 17)
            .overlay {
                Circle()
                    .trim(from: 0, to: share)
                    .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(8.5)
                    .opacity(share > 0 ? 1 : 0)
            }
            .frame(width: 68, height: 68)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: share)
    }
}

/// Roll only the changing places. The currency mark, separator and any
/// unchanged digits remain crisp while their neighbors move.
private struct RollingAmount: View {
    let cents: Int
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let formatted = Renewal.money(cents, locale: locale)
        let characters = Array(formatted)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: -0.5) {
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
        }
        .fontSemibold(size: 21)
    }
}
