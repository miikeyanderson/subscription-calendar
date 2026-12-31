import SwiftUI

struct PurchaseList: View {
    let date: Date
    let month: RenewalMonth
    let purchases: [Purchase]
    let totalCents: Int
    let pinned: Bool
    let edit: (Purchase) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if pinned {
                ScrollView { content }
                    .padding(.top, 16)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicators(.hidden)
                    .id(date)
                    .transition(.opacity)
                    .accessibilityIdentifier("spending.purchases")
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: reduceMotion ? 0.12 : 0.26), value: date)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 11) {
                Text(title)
                    .foregroundStyle(Color.calendarHeading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("spending.date")
                Spacer(minLength: 0)
                if totalCents > 0 {
                    Text(Renewal.money(totalCents)).monospacedDigit()
                }
            }
            .fontSemibold(size: 20)
            .tracking(-0.35)
            .frame(minHeight: 34, alignment: .top)

            if purchases.isEmpty {
                Text("No purchases")
                    .fontRegular(size: 15)
                    .foregroundStyle(Color.calendarDetail)
                    .frame(minHeight: 47)
            }
            LazyVStack(spacing: 0) {
                ForEach(purchases) { purchase in
                    PurchaseRow(purchase: purchase) { edit(purchase) }
                }
            }
        }
        .padding(.top, pinned ? 0 : 16)
        .foregroundStyle(Color.calendarInk)
    }

    private var title: String {
        date == month.today ? "Today" : date.formatted(month.dateStyle.weekday(.wide).month(.abbreviated).day())
    }
}

private struct PurchaseRow: View {
    let purchase: Purchase
    let edit: () -> Void

    var body: some View {
        Button(action: edit) {
            HStack(spacing: 11) {
                Image(systemName: purchase.category?.symbol ?? "bag")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 32, height: 32)
                    .background(Color.calendarMenu, in: .rect(cornerRadius: 8))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(purchase.name)
                        .fontSemibold(size: 15)
                        .tracking(-0.15)
                    if let category = purchase.category {
                        Text(category.name)
                            .fontRegular(size: 12)
                            .tracking(-0.05)
                            .foregroundStyle(Color.calendarDetail)
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Text(Renewal.money(purchase.cents))
                    .fontSemibold(size: 15)
                    .tracking(-0.35)
                    .monospacedDigit()
                    .lineLimit(1)
                    .layoutPriority(1)
            }
            .padding(.vertical, 4)
            .frame(minHeight: 47)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit purchase")
        .accessibilityIdentifier("spending.purchase")
    }
}
