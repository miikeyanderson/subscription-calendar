import SwiftUI

struct SubscriptionCalendarView: View {
    let month: RenewalMonth
    let plans: [Renewal]
    let review: SubscriptionReview
    let highlightedDate: Date?
    let onMonthChange: (Date) -> Void
    let onDay: (Date) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @State private var pageWidth: CGFloat = 0
    @State private var turn: Turn?
    @State private var progress: CGFloat = 0
    @State private var queuedMonth: Date?

    private struct Turn {
        let destination: RenewalMonth
        let forward: Bool
        let face: CGImage
    }

    var body: some View {
        // The incoming sheet is revealed beneath the old one. Keep the
        // remaining amount and list until the turned sheet clears the rings.
        let printed = turn.flatMap { $0.forward ? $0.destination : nil } ?? month
        page(printed)
            .transition(.identity)
            .contentTransition(reduceMotion ? .opacity : .identity)
            .animation(reduceMotion ? .easeInOut(duration: 0.14) : nil, value: month.first)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
            .background {
                ZStack {
                    ForEach([8, 5, 2], id: \.self) { offset in
                        sheet
                            .brightness(-0.035)
                            .scaleEffect(x: 1 - CGFloat(offset) * 0.002, y: 1)
                            .offset(y: CGFloat(offset))
                            .shadow(color: .black.opacity(0.045), radius: 1.2, y: 0.5)
                    }
                }
                .compositingGroup()
                .shadow(color: .black.opacity(scheme == .dark ? 0.28 : 0.065), radius: 12, y: 10)
            }
            .overlay(alignment: .top) {
                if let turn {
                    SubscriptionPageCurl(progress: turn.forward ? progress : 1 - progress,
                                         paper: .calendarPaper, face: turn.face)
                } else {
                    CalendarBinding().offset(y: -8)
                }
            }
            .onChange(of: turn?.destination.first) { _, date in
                guard let date else {
                    if let queuedMonth {
                        self.queuedMonth = nil
                        turn(to: queuedMonth)
                    }
                    return
                }
                withAnimation(.linear(duration: 0.76)) {
                    progress = 1
                } completion: {
                    guard turn?.destination.first == date else { return }
                    onMonthChange(date)
                    turn = nil
                    progress = 0
                }
            }
            .sensoryFeedback(.selection, trigger: month.first)
            .onDisappear(perform: finishTurn)
            .onChange(of: reduceMotion) { if reduceMotion { finishTurn() } }
            .simultaneousGesture(
                DragGesture(minimumDistance: 24).onEnded { drag in
                    let dx = drag.translation.width
                    guard abs(dx) > 45, abs(dx) > abs(drag.translation.height) * 1.5 else { return }
                    turn(by: (dx < 0) == (direction == .leftToRight) ? 1 : -1)
                }
            )
            .padding(.top, 8)
            .padding(.bottom, 8)
    }

    private var sheet: some View {
        let shape = RoundedRectangle(cornerRadius: 21, style: .continuous)
        return shape.fill(Color.calendarPaper)
            .overlay { shape.strokeBorder(Color.calendarEdge, lineWidth: 0.75) }
    }

    private func finishTurn() {
        let target = queuedMonth ?? turn?.destination.first
        queuedMonth = nil
        turn = nil
        progress = 0
        if let target { onMonthChange(target) }
    }

    private func turn(by offset: Int) {
        let from = queuedMonth ?? turn?.destination.first ?? month.first
        guard let next = month.calendar.date(byAdding: .month, value: offset, to: from) else { return }
        turn(to: next)
    }

    private func turn(to next: Date) {
        guard let start = month.calendar.dateInterval(of: .month, for: next)?.start,
              month.calendar.component(.era, from: start) == 1,
              month.calendar.component(.year, from: start) <= 9999 else { return }
        if let turn {
            // Rapid taps change one destination, never queue a long chain of turns.
            queuedMonth = start == turn.destination.first ? nil : start
            return
        }
        guard start != month.first else { return }
        guard !reduceMotion, pageWidth > 0 else {
            onMonthChange(start)
            return
        }
        let target = RenewalMonth(date: start, today: month.today, calendar: month.calendar, plans: plans)
        let forward = start > month.first
        if let face = snapshot(forward ? month : target) {
            turn = Turn(destination: target, forward: forward, face: face)
        } else {
            onMonthChange(start)
        }
    }

    private func snapshot(_ printed: RenewalMonth) -> CGImage? {
        let renderer = ImageRenderer(content: page(printed)
            .frame(width: pageWidth)
            .environment(\.colorScheme, scheme)
            .environment(\.layoutDirection, direction)
            .environment(\.dynamicTypeSize, typeSize)
            .environment(\.locale, locale)
            .environment(\.timeZone, month.calendar.timeZone)
            .environment(\.displayScale, displayScale))
        renderer.scale = displayScale
        return renderer.cgImage
    }

    private func page(_ page: RenewalMonth) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: -2) {
                Button {
                    turn(to: month.today)
                } label: {
                    ViewThatFits(in: .horizontal) {
                        monthTitle(page, width: .wide).fixedSize()
                        monthTitle(page, width: .abbreviated)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(page.first, format: dateStyle(page).month(.wide).year()))
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint("Return to the current month")
                .accessibilityIdentifier("subscriptions.month")
                Spacer(minLength: 5)
                arrow(offset: -1)
                arrow(offset: 1)
            }
            .padding(.leading, 21)
            .padding(.trailing, 5)
            .padding(.top, 13)

            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { column in
                    Text(page.dates[column], format: dateStyle(page).weekday(.abbreviated))
                        .fontRegular(size: 12)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(Color.calendarMuted)
                        .frame(maxWidth: .infinity, minHeight: 22)
                        .accessibilityHidden(true)
                }
            }
            .padding(.bottom, 4)
            .padding(.horizontal, 16)

            let weeks = page.dates.count / 7
            ForEach(0..<weeks, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        let date = page.dates[row * 7 + column]
                        day(date, page: page)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 44)
                .offset(y: CGFloat(2 - row) * 0.6)
                .padding(.horizontal, 16)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.bottom, 13)
        .foregroundStyle(Color.calendarInk)
        .background { sheet }
    }

    private func dateStyle(_ page: RenewalMonth) -> Date.FormatStyle {
        Date.FormatStyle(calendar: page.calendar, timeZone: page.calendar.timeZone)
    }

    private func monthTitle(_ page: RenewalMonth, width: Date.FormatStyle.Symbol.Month) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(page.first, format: dateStyle(page).month(width))
                .fontSemibold(size: 19)
                .tracking(-0.3)
            Text(page.first, format: dateStyle(page).year())
                .fontMedium(size: 19)
                .tracking(-0.5)
                .foregroundStyle(Color.calendarMuted)
        }
    }

    private func arrow(offset: Int) -> some View {
        Button {
            turn(by: offset)
        } label: {
            Image(systemName: offset < 0 ? "chevron.backward" : "chevron.forward")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(MonthArrowStyle())
        .accessibilityLabel(offset < 0 ? "Previous month" : "Next month")
        .accessibilityIdentifier(offset < 0 ? "subscriptions.previous" : "subscriptions.next")
    }

    @ViewBuilder
    private func day(_ date: Date, page: RenewalMonth) -> some View {
        let number = page.calendar.component(.day, from: date)
        if date < page.first || date >= page.interval.end {
            Text(verbatim: "\(number)")
                .fontMedium(size: 15)
                .foregroundStyle(Color.calendarOutside)
                .accessibilityHidden(true)
        } else {
            let renewals = page.grouped[date] ?? []
            let today = date == page.today
            Button {
                guard turn == nil else { return }
                onDay(date)
            } label: {
                ZStack {
                    if let first = renewals.first {
                        sticker(plan: first.renewal, day: number, count: renewals.count,
                                earlier: date < page.today, today: today)
                    } else {
                        Text(verbatim: "\(number)")
                            .fontMedium(size: 15)
                            .foregroundStyle(today ? Color.calendarPaper : Color.calendarInk)
                            .frame(width: 30, height: 30)
                            .background { if today { Circle().fill(Color.calendarHeading) } }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(TactilePressButtonStyle(pressedScale: 0.94))
            .opacity(highlightedDate == date ? 0 : 1)
            .anchorPreference(key: SharedDayAnchors.self, value: .bounds) { anchor in
                renewals.count > 1 ? [date: anchor] : [:]
            }
            .accessibilityIdentifier("subscriptions.day.\(number)")
            .accessibilityLabel(date.formatted(dateStyle(page).weekday(.wide).month(.wide).day()))
            .accessibilityValue(([today ? "Today" : ""] + renewals.map { item in
                "\(item.renewal.name), \(item.renewal.price.formatted(.currency(code: "USD")))"
            }).filter { !$0.isEmpty }.joined(separator: ", "))
            .accessibilityHint(renewals.isEmpty ? "Add a subscription on this date" : "View subscriptions on this date")
        }
    }

    private func sticker(plan: Renewal, day: Int, count: Int, earlier: Bool, today: Bool) -> some View {
        let strong = contrast == .increased
        return SubscriptionIcon(name: plan.name, size: 29, category: review.icon(for: plan), logo: review.logo(for: plan))
            .rotationEffect(SubscriptionIcon.tilt(for: plan.name))
            .shadow(color: .black.opacity(0.13), radius: 2.5, y: 2)
            .offset(x: -1.5, y: -2.4)
            .overlay(alignment: .topLeading) {
                if count > 1 {
                    Text("+\(count - 1)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .padding(.horizontal, 3)
                        .frame(minHeight: 13)
                        .foregroundStyle(Color.calendarPaper)
                        .background(Color.calendarInk, in: Capsule())
                        .offset(x: -5, y: -4)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: 1) {
                    if earlier {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Color.calendarCheck)
                    }
                    Text(verbatim: "\(day)")
                        .font(.system(size: strong ? 13 : 11, weight: strong ? .bold : .semibold, design: .rounded))
                }
                .padding(.horizontal, 2.3)
                .frame(minWidth: strong ? 20 : 17, minHeight: strong ? 20 : 17)
                .foregroundStyle(today ? Color.calendarPaper : Color.calendarInk)
                .background(today ? Color.calendarHeading : Color.calendarPaper, in: .rect(cornerRadius: 5))
                .shadow(color: .black.opacity(strong ? 0 : 0.17), radius: 1.5, y: 1)
                .fixedSize()
                .offset(x: 5.5, y: 5.5)
            }
    }
}

/// A scrolling parent can coalesce consecutive button presses. Recognize
/// each release as a separate tap and track the highlight independently.
private struct MonthArrowStyle: PrimitiveButtonStyle {
    @GestureState private var pressing = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(pressing ? Color.calendarInk : Color.calendarControl)
            .background {
                if pressing {
                    Circle().fill(Color.calendarMenu).frame(width: 32, height: 32)
                }
            }
            .onTapGesture { configuration.trigger() }
            .simultaneousGesture(
                LongPressGesture(minimumDuration: .infinity, maximumDistance: 12)
                    .updating($pressing) { value, state, _ in state = value }
            )
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { configuration.trigger() }
    }
}

struct CalendarBinding: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<12, id: \.self) { _ in
                ZStack(alignment: .bottom) {
                    Circle()
                        .fill(.linearGradient(colors: [Color(white: 0.26), Color(white: 0.54)],
                                              startPoint: .top, endPoint: .bottom))
                        .frame(width: 10, height: 10)
                        .overlay { Circle().strokeBorder(.white.opacity(0.38), lineWidth: 1) }
                        .offset(y: 2)
                    Capsule()
                        .fill(LinearGradient(colors: [
                            Color(white: 0.55), Color(white: 0.82), .white, Color(white: 0.88),
                            Color(white: 0.67), Color(white: 0.49)
                        ], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 6.8, height: 19.5)
                        .overlay { Capsule().strokeBorder(.black.opacity(0.12), lineWidth: 0.5) }
                        .shadow(color: .black.opacity(0.2), radius: 1, x: 0.5, y: 1)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 24)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
