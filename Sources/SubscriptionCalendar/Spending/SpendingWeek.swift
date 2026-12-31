import Foundation

/// Finds purchases by calendar day, so a purchase keeps its day in every time zone.
struct PurchaseLedger {
    private let calendar: Calendar
    private let days: [BillingDay: [Purchase]]

    init(_ purchases: [Purchase], calendar: Calendar) {
        self.calendar = calendar
        days = Dictionary(grouping: purchases, by: \.day)
    }

    func purchases(on date: Date) -> [Purchase] {
        days[BillingDay(date, in: calendar), default: []]
    }

    func cents(on dates: some Sequence<Date>) -> Int {
        dates.reduce(0) { $0 + purchases(on: $1).reduce(0) { $0 + $1.cents } }
    }
}

/// The Thursday to Wednesday week that the budget covers.
struct SpendingWeek {
    static let firstWeekday = 5

    let days: [Date]
    let spentCents: Int
    let budgetCents: Int

    init(containing date: Date, calendar: Calendar, purchases: [Purchase], budgetCents: Int) {
        let first = calendar.dateInterval(of: .weekOfYear, for: date)!.start
        days = (0..<7).map { calendar.startOfDay(for: calendar.date(byAdding: .day, value: $0, to: first)!) }
        spentCents = PurchaseLedger(purchases, calendar: calendar).cents(on: days)
        self.budgetCents = budgetCents
    }

    var isOver: Bool { spentCents > budgetCents }
    var leftCents: Int { max(0, budgetCents - spentCents) }
    var overCents: Int { max(0, spentCents - budgetCents) }
    var share: Double { min(1, Double(spentCents) / Double(budgetCents)) }
}
