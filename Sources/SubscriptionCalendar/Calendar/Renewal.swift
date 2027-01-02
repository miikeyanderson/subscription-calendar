import Foundation

extension Calendar {
    static func monthGrid(firstWeekday: Int, locale: Locale, zone: TimeZone) -> Calendar {
        var result = Calendar(identifier: .gregorian)
        result.locale = locale
        result.timeZone = zone
        result.firstWeekday = firstWeekday
        return result
    }

    /// The years with a page to swipe to.
    static let shownYears = 1900..<2200

    var shownDays: ClosedRange<Date> {
        let start = date(from: DateComponents(year: Self.shownYears.lowerBound, month: 1, day: 1))!
        let end = date(from: DateComponents(year: Self.shownYears.upperBound, month: 1, day: 1))!
        return start...end.addingTimeInterval(-1)
    }

    /// A picker shows the nearest day it allows, so a saved day outside the shown years has to stay in its range.
    func pickerDays(including date: Date) -> ClosedRange<Date> {
        min(date, shownDays.lowerBound)...max(date, shownDays.upperBound)
    }

    /// The first day of the month to show for a date. Nil is the current month, which then follows the clock.
    func focus(on date: Date, now: Date) -> BillingDay? {
        let shown = min(max(date, shownDays.lowerBound), shownDays.upperBound)
        guard !isDate(shown, equalTo: now, toGranularity: .month) else { return nil }
        return BillingDay(dateInterval(of: .month, for: shown)!.start, in: self)
    }
}

extension FormatStyle where Self == Decimal.FormatStyle.Currency {
    static var dollars: Self { .currency(code: "USD") }
}

/// A renewal is a local calendar day, independent of the time zone in which it was entered.
struct BillingDay: Codable, Hashable {
    let year: Int
    let month: Int
    let day: Int

    init(_ date: Date, in calendar: Calendar) {
        let values = calendar.dateComponents([.year, .month, .day], from: date)
        year = values.year!
        month = values.month!
        day = values.day!
    }

    func date(in calendar: Calendar) -> Date? {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day),
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
              BillingDay(date, in: calendar) == self else { return nil }
        return calendar.startOfDay(for: date)
    }
}

enum RenewalCadence: String, Codable, CaseIterable, Identifiable {
    case weekly, monthly, quarterly, yearly
    var id: Self { self }
    var name: String { self == .quarterly ? "Every 3 months" : rawValue.capitalized }
}

enum RenewalKind: String, Codable, CaseIterable, Identifiable {
    case membership, music, film, books, fitness, cloud, tools, home, games, travel
    var id: Self { self }
    var name: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .membership: "ticket"
        case .music: "music.note"
        case .film: "play.rectangle"
        case .books: "book.closed"
        case .fitness: "figure.run"
        case .cloud: "cloud"
        case .tools: "wrench.and.screwdriver"
        case .home: "house"
        case .games: "gamecontroller"
        case .travel: "tram"
        }
    }
}

struct Renewal: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var cents: Int
    var start: BillingDay
    var cadence: RenewalCadence
    var kind: RenewalKind
    // Build 8 has only kind. Keep that field intact when adding user-selected icons.
    var iconKey: String?
    /// Set once another icon is picked for an entry that has a logo.
    var hidesLogo: Bool?
    var price: Decimal { Decimal(cents) / 100 }

    init(id: UUID = UUID(), name: String, cents: Int, start: BillingDay,
         cadence: RenewalCadence = .monthly, kind: RenewalKind = .membership) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.cents = cents
        self.start = start
        self.cadence = cadence
        self.kind = kind
    }

    var valid: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return start.date(in: calendar) != nil && Self.cleanName(name) == name
            && (0...9_999_999_999).contains(cents)
    }

    static func cleanName(_ name: String) -> String? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean.count <= 80, !clean.contains(where: \.isNewline),
              !clean.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
        return clean
    }

    /// Accept the local decimal separator, never a partially parsed amount.
    static func parseCents(_ input: String, locale: Locale = .current) -> Int? {
        let amount = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
        let parts = amount.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), parts[0].count <= 8 else { return nil }
        let fraction = parts.count == 2 ? String(parts[1]) : ""
        guard fraction.count <= 2, !(parts[0] + fraction).isEmpty else { return nil }
        let digits = String(parts[0]) + fraction + String(repeating: "0", count: 2 - fraction.count)
        var cents = 0
        for digit in digits {
            guard digit.isNumber, let n = digit.wholeNumberValue, (0...9).contains(n) else { return nil }
            cents = cents * 10 + n
        }
        return cents
    }

    static func money(_ cents: Int, locale: Locale = .current) -> String {
        (Decimal(cents) / 100).formatted(.dollars.locale(locale))
    }

    /// Rounded to a whole dollar. An amount that would round to zero reads as less than a dollar.
    static func wholeDollars(_ amount: Decimal, locale: Locale = .current) -> String {
        let style = Decimal.FormatStyle.Currency.dollars.precision(.fractionLength(0))
            .rounded(rule: .toNearestOrAwayFromZero).locale(locale)
        return amount < 0.5 ? "<\(Decimal(1).formatted(style))" : amount.formatted(style)
    }

    func dates(in interval: DateInterval, calendar: Calendar) -> [Date] {
        guard let anchor = start.date(in: calendar), anchor < interval.end else { return [] }
        let startOfMonth = interval.start
        if cadence == .weekly {
            let distance = calendar.dateComponents([.day], from: startOfMonth, to: anchor).day ?? 0
            let offset = distance >= 0 ? distance : (distance % 7 + 7) % 7
            return stride(from: offset, to: 31, by: 7).compactMap { day in
                guard let date = calendar.date(byAdding: .day, value: day, to: startOfMonth),
                      date >= anchor, date < interval.end else { return nil }
                return calendar.startOfDay(for: date)
            }
        }
        let monthsApart = calendar.component(.month, from: startOfMonth) - start.month
        guard cadence != .yearly || monthsApart == 0,
              cadence != .quarterly || monthsApart.isMultiple(of: 3),
              let last = calendar.range(of: .day, in: .month, for: startOfMonth)?.last,
              let due = calendar.date(byAdding: .day, value: min(start.day, last) - 1, to: startOfMonth),
              due >= anchor else { return [] }
        return [calendar.startOfDay(for: due)]
    }
}

struct RenewalOccurrence: Identifiable {
    let renewal: Renewal
    let date: Date
    struct Key: Hashable { let renewal: UUID; let date: Date }
    var id: Key { Key(renewal: renewal.id, date: date) }
}

enum RenewalTiming {
    case paid, thisWeek, later
}

struct RenewalMonth {
    let calendar: Calendar
    let today: Date
    let interval: DateInterval
    let dates: [Date]
    let events: [RenewalOccurrence]
    /// Unlike `events`, this includes the neighboring months, whose days complete the first and last week.
    let grouped: [Date: [RenewalOccurrence]]
    let outstanding: [RenewalOccurrence]

    func total(ofWeek row: Int) -> Decimal {
        dates[row * 7..<row * 7 + 7].reduce(0) { $0 + total(on: $1) }
    }

    func total(on date: Date) -> Decimal {
        Decimal(grouped[calendar.startOfDay(for: date), default: []].reduce(0) { $0 + $1.renewal.cents }) / 100
    }

    var first: Date { interval.start }
    var current: Bool { interval.start <= today && today < interval.end }
    var past: Bool { interval.end <= today }
    var cents: Int { outstanding.reduce(0) { $0 + $1.renewal.cents } }
    var leftCents: Int { past ? 0 : cents }
    /// The app sees no payments, so every date before today counts as paid.
    var paidCents: Int { fullAmount - leftCents }
    var paidShare: Double { fullAmount == 0 ? 0 : Double(paidCents) / Double(fullAmount) }
    var defaultStart: Date { current ? today : first }

    init(date: Date, today: Date, calendar: Calendar, plans: [Renewal]) {
        self.calendar = calendar
        let now = calendar.startOfDay(for: today)
        self.today = now
        let bounds = calendar.dateInterval(of: .month, for: date)!
        interval = bounds
        let firstIndex = (calendar.component(.weekday, from: bounds.start) + 7 - calendar.firstWeekday) % 7
        let days = calendar.range(of: .day, in: .month, for: date)!.count
        dates = (0..<max(35, (firstIndex + days + 6) / 7 * 7)).map {
            let day = calendar.date(byAdding: .day, value: $0 - firstIndex, to: bounds.start)!
            return calendar.startOfDay(for: day)
        }
        func occurrences(in interval: DateInterval) -> [RenewalOccurrence] {
            plans.flatMap { plan in
                plan.dates(in: interval, calendar: calendar).map { RenewalOccurrence(renewal: plan, date: $0) }
            }
        }
        let all = occurrences(in: bounds).sorted { $0.date < $1.date }
        let neighbors = [-1, 1].flatMap { offset in
            let month = calendar.date(byAdding: .month, value: offset, to: bounds.start)!
            return occurrences(in: calendar.dateInterval(of: .month, for: month)!)
        }
        events = all
        grouped = Dictionary(grouping: all + neighbors, by: \.date)
        outstanding = bounds.contains(now) && now < bounds.end ? all.filter { $0.date >= now } : all
    }

    func timing(of date: Date) -> RenewalTiming {
        if date < today { return .paid }
        return calendar.isDate(date, equalTo: today, toGranularity: .weekOfYear) ? .thisWeek : .later
    }

    /// Reaches into the next month only, so `days` has to stay under a month.
    func upcoming(days: Int) -> [RenewalOccurrence] {
        (0..<days).flatMap { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: today)!
            return grouped[calendar.startOfDay(for: day), default: []]
        }
    }

    func dateDescription(_ date: Date) -> String {
        let style = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
        if date == today { return "Today, \(date.formatted(style))" }
        if calendar.date(byAdding: .day, value: 1, to: today) == date {
            return "Tomorrow, \(date.formatted(style))"
        }
        return date.formatted(style.weekday(.wide))
    }

    func format(_ date: Date, _ style: Date.FormatStyle) -> String {
        var format = style
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        return date.formatted(format)
    }
}
