import SwiftUI

/// The number of a day that has nothing on it, in a blue circle for today.
struct DayNumber: View {
    let number: Int
    let today: Bool
    var selected = false

    var body: some View {
        let label = Text(verbatim: "\(number)")
        if today {
            label
                .fontSemibold(size: 17)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.calendarHeading, in: .circle)
        } else {
            label
                .fontRegular(size: 17)
                .frame(width: 36, height: 36)
                .overlay {
                    if selected { Circle().strokeBorder(Color.calendarHeading, lineWidth: 1.5) }
                }
        }
    }
}

/// What a day holds as a tilted icon above the day's total. Several items take turns.
struct DaySticker<Item: Identifiable, Icon: View>: View {
    let items: [Item]
    let total: Decimal
    var today = false
    /// Days that share this moment change their icon together.
    let opened: Date
    let name: (Item) -> String
    @ViewBuilder let icon: (Item) -> Icon

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let secondsPerItem = 4.0

    var body: some View {
        if items.count > 1 {
            TimelineView(.periodic(from: opened, by: secondsPerItem)) { context in
                let turn = max(0, Int((context.date.timeIntervalSince(opened) / secondsPerItem).rounded()))
                sticker(items[turn % items.count])
                    .animation(.easeInOut(duration: 0.45), value: turn)
            }
        } else if let only = items.first {
            sticker(only)
        }
    }

    private func sticker(_ item: Item) -> some View {
        VStack(spacing: -5) {
            ZStack {
                icon(item)
                    .rotationEffect(SubscriptionIcon.tilt(for: name(item)))
                    .shadow(color: .black.opacity(0.13), radius: 2.5, y: 2)
                    .id(item.id)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.8).combined(with: .opacity))
            }
            .overlay(alignment: .topLeading) {
                if items.count > 1 {
                    Text("+\(items.count - 1)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .padding(.horizontal, 3)
                        .frame(minHeight: 13)
                        .foregroundStyle(Color.calendarPaper)
                        .background(Color.calendarInk, in: Capsule())
                        .offset(x: -10, y: -4)
                }
            }
            PriceTag(total: total, today: today)
        }
    }
}
