import SwiftUI

/// What is left to pay in a month beside what has already come due.
struct PaymentProgress: View {
    let month: RenewalMonth

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 8) {
            amount(month.leftCents, "left to pay", alignment: .leading)
            if !typeSize.isAccessibilitySize {
                PaidRing(share: month.paidShare)
            }
            amount(month.paidCents, "paid so far", alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .calendarSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Payments")
        .accessibilityValue("\(Renewal.money(month.leftCents)) left to pay, \(Renewal.money(month.paidCents)) paid so far")
    }

    private func amount(_ cents: Int, _ caption: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            RollingAmount(cents: cents)
            Text(caption)
                .fontRegular(size: 14)
                .foregroundStyle(Color.calendarDetail)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }
}

private struct PaidRing: View {
    let share: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .strokeBorder(Color.calendarMenu, lineWidth: 17)
            .overlay {
                Circle()
                    .trim(from: 0, to: share)
                    .stroke(Color.calendarHeading, style: StrokeStyle(lineWidth: 8, lineCap: .round))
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
        .fontSemibold(size: 23)
    }
}
