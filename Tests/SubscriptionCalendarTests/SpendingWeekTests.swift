import Foundation
@testable import SubscriptionCalendar
import Testing

@MainActor
struct SpendingWeekTests {
    private let calendar = Calendar.monthGrid(
        firstWeekday: SpendingWeek.firstWeekday, locale: Locale(identifier: "en_US"),
        zone: TimeZone(identifier: "America/New_York")!
    )

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func purchase(_ cents: Int, _ year: Int, _ month: Int, _ day: Int) -> Purchase {
        Purchase(name: "Lunch", cents: cents, day: BillingDay(date(year, month, day), in: calendar))
    }

    private func week(of day: Date, _ purchases: [Purchase] = [], budget: Int = 25_000) -> SpendingWeek {
        SpendingWeek(containing: day, calendar: calendar, ledger: PurchaseLedger(purchases, calendar: calendar),
                     budgetCents: budget)
    }

    @Test func weekCrossesTheYear() {
        let expected = [date(2026, 12, 31)] + (1...6).map { date(2027, 1, $0) }
        for day in expected {
            #expect(week(of: day).days == expected)
        }
        #expect(week(of: date(2026, 12, 30)).days.first == date(2026, 12, 24))
        #expect(week(of: date(2027, 1, 7)).days.first == date(2027, 1, 7))
    }

    @Test func weekCrossesAMonth() {
        let days = week(of: date(2027, 3, 1)).days
        #expect(days.first == date(2027, 2, 25))
        #expect(days.last == date(2027, 3, 3))
    }

    @Test func weekKeepsSevenDaysWhenClocksChange() {
        let days = week(of: date(2027, 3, 14)).days
        #expect(days == (11...17).map { date(2027, 3, $0) })
    }

    @Test func weekCountsOnlyItsOwnDays() {
        let purchases = [
            purchase(100, 2026, 12, 30), purchase(2_000, 2026, 12, 31),
            purchase(300, 2027, 1, 6), purchase(4_000, 2027, 1, 7)
        ]
        #expect(week(of: date(2027, 1, 2), purchases).spentCents == 2_300)
    }

    @Test func emptyWeekLeavesTheWholeBudget() {
        let empty = week(of: date(2026, 12, 31))
        #expect(empty.spentCents == 0)
        #expect(empty.leftCents == 25_000)
        #expect(!empty.isOver)
        #expect(empty.share == 0)
    }

    @Test func exactBudgetIsNotOver() {
        let exact = week(of: date(2026, 12, 31), [purchase(20_000, 2026, 12, 31), purchase(5_000, 2027, 1, 1)])
        #expect(exact.leftCents == 0)
        #expect(!exact.isOver)
        #expect(exact.share == 1)
    }

    @Test func oneCentMoreIsOver() {
        let over = week(of: date(2026, 12, 31), [purchase(25_001, 2027, 1, 3)])
        #expect(over.isOver)
        #expect(over.overCents == 1)
        #expect(over.leftCents == 0)
        #expect(over.share == 1)
    }

    @Test func monthRowsMatchTheWeeks() {
        let purchases = [purchase(2_000, 2026, 12, 31), purchase(300, 2027, 1, 6), purchase(9, 2027, 1, 7)]
        let ledger = PurchaseLedger(purchases, calendar: calendar)
        for shown in [date(2026, 12, 1), date(2027, 1, 1)] {
            let month = RenewalMonth(date: shown, today: date(2026, 12, 31), calendar: calendar, plans: [])
            let row = month.dates.firstIndex(of: date(2026, 12, 31))! / 7
            #expect(month.dates[row * 7] == date(2026, 12, 31))
            #expect(ledger.cents(on: month.dates[row * 7..<row * 7 + 7]) == 2_300)
        }
        #expect(ledger.cents(on: [date(2027, 1, 6)]) == 300)
        #expect(ledger.purchases(on: date(2027, 1, 7)).map(\.cents) == [9])
        #expect(ledger.purchases(on: date(2027, 1, 8)).isEmpty)
    }
}
