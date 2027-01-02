import Foundation
@testable import SubscriptionCalendar
import Testing

@MainActor
struct RenewalMonthTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = 2
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func plan(_ start: Date, _ cadence: RenewalCadence = .monthly, cents: Int = 100) -> Renewal {
        Renewal(name: "Sample", cents: cents, start: BillingDay(start, in: calendar), cadence: cadence)
    }

    private func days(_ plan: Renewal, _ year: Int, _ month: Int, zone: TimeZone = .gmt) -> [Int] {
        var local = calendar
        local.timeZone = zone
        let interval = local.dateInterval(of: .month, for: date(year, month, 15))!
        return plan.dates(in: interval, calendar: local).map { local.component(.day, from: $0) }
    }

    @Test func monthEndRecovers() {
        let item = plan(date(2027, 1, 31))
        #expect(days(item, 2027, 2) == [28])
        #expect(days(item, 2027, 3) == [31])
        #expect(days(item, 2027, 4) == [30])
        #expect(days(item, 2028, 2) == [29])
    }

    @Test func annualLeapDayRecovers() {
        let item = plan(date(2024, 2, 29), .yearly)
        #expect(days(item, 2025, 2) == [28])
        #expect(days(item, 2025, 3).isEmpty)
        #expect(days(item, 2028, 2) == [29])
    }

    @Test func quarterlySkipsMonthsBetween() {
        let item = plan(date(2026, 11, 30), .quarterly)
        #expect(days(item, 2026, 8).isEmpty)
        #expect(days(item, 2026, 11) == [30])
        #expect(days(item, 2026, 12).isEmpty)
        #expect(days(item, 2027, 1).isEmpty)
        #expect(days(item, 2027, 2) == [28])
        #expect(days(item, 2027, 5) == [30])
        #expect(days(item, 2027, 11) == [30])
    }

    @Test func firstDayIsInclusive() {
        for cadence in RenewalCadence.allCases {
            let item = plan(date(2027, 1, 29), cadence)
            #expect(days(item, 2026, 12).isEmpty)
            #expect(days(item, 2027, 1) == [29])
        }
    }

    @Test func weeklyAcrossYear() {
        let item = plan(date(2026, 12, 25), .weekly)
        #expect(days(item, 2027, 1) == [1, 8, 15, 22, 29])
    }

    @Test func daylightSaving() throws {
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let item = plan(date(2027, 3, 7), .weekly)
        #expect(days(item, 2027, 3, zone: zone) == [7, 14, 21, 28])
        #expect(days(item, 2027, 11, zone: zone) == [7, 14, 21, 28])
    }

    @Test func remainingAmountIncludesToday() {
        let today = date(2027, 1, 12)
        let items = [plan(date(2027, 1, 5)), plan(today, cents: 999), plan(today, cents: 750)]
        let page = RenewalMonth(date: today, today: today, calendar: calendar, plans: items)
        #expect(page.events.count == 3)
        #expect(page.cents == 1749)
        #expect(page.total(on: today) == Decimal(1749) / 100)
        #expect(page.grouped[today]?.count == 2)
    }

    @Test func weekTotalsIncludeNeighboringDays() {
        let items = [plan(date(2026, 12, 2), cents: 499), plan(date(2026, 12, 30), cents: 1000),
                     plan(date(2026, 12, 1), .weekly, cents: 25), plan(date(2027, 2, 4), .yearly, cents: 9900)]
        func totals(_ year: Int, _ month: Int) -> [Decimal] {
            let page = RenewalMonth(date: date(year, month, 1), today: date(2026, 12, 30), calendar: calendar, plans: items)
            return (0..<page.dates.count / 7).map(page.total(ofWeek:))
        }
        #expect(totals(2026, 12) == [524, 25, 25, 25, 1524].map { Decimal($0) / 100 })
        #expect(totals(2027, 1) == [1524, 25, 25, 25, 1025].map { Decimal($0) / 100 })
        #expect(totals(2027, 2).first == Decimal(10424) / 100)
    }

    @Test func neighboringDaysKeepTheirSubscriptions() {
        let items = [plan(date(2026, 12, 1), cents: 499), plan(date(2026, 12, 31), cents: 1000)]
        let december = RenewalMonth(date: date(2026, 12, 1), today: date(2026, 12, 30), calendar: calendar, plans: items)
        let january = RenewalMonth(date: date(2027, 1, 1), today: date(2026, 12, 30), calendar: calendar, plans: items)
        #expect(december.grouped[date(2027, 1, 1)]?.count == 1)
        #expect(december.total(on: date(2027, 1, 1)) == Decimal(499) / 100)
        #expect(january.grouped[date(2026, 12, 31)]?.count == 1)
        #expect(december.events.map(\.date) == [date(2026, 12, 1), date(2026, 12, 31)])
        #expect(december.leftCents == 1000)
        #expect(december.paidCents == 499)
    }

    @Test func paidSoFarCountsDatesBeforeToday() {
        let today = date(2027, 2, 12)
        let items = [plan(date(2027, 1, 5), cents: 1000), plan(date(2027, 1, 12), cents: 3000)]
        let pages = [1, 2, 3].map { month in
            RenewalMonth(date: date(2027, month, 1), today: today, calendar: calendar, plans: items)
        }
        #expect(pages.map(\.leftCents) == [0, 3000, 4000])
        #expect(pages.map(\.paidCents) == [4000, 1000, 0])
        #expect(pages.map(\.paidShare) == [1, 0.25, 0])
        #expect(RenewalMonth(date: today, today: today, calendar: calendar, plans: []).paidShare == 0)
    }

    @Test func timingFollowsTheMondayWeek() {
        let page = RenewalMonth(date: date(2027, 1, 1), today: date(2026, 12, 30), calendar: calendar, plans: [])
        #expect(page.timing(of: date(2026, 12, 29)) == .paid)
        #expect(page.timing(of: date(2026, 12, 30)) == .thisWeek)
        #expect(page.timing(of: date(2027, 1, 3)) == .thisWeek)
        #expect(page.timing(of: date(2027, 1, 4)) == .later)
    }

    @Test func paidRenewalsFollowUnpaidOnes() {
        let items = [5, 12, 20].map { plan(date(2027, 1, $0), cents: $0 * 100) }
        func listed(_ today: Date, _ order: RenewalOrder) -> [Int] {
            let page = RenewalMonth(date: date(2027, 1, 1), today: today, calendar: calendar, plans: items)
            return order.sorted(page).map { calendar.component(.day, from: $0.date) }
        }
        #expect(listed(date(2027, 1, 12), .date) == [12, 20, 5])
        #expect(listed(date(2027, 1, 12), .price) == [20, 12, 5])
        #expect(listed(date(2027, 2, 1), .date) == [5, 12, 20])
        #expect(listed(date(2026, 12, 30), .date) == [5, 12, 20])
    }

    @Test func emptySixWeekMonth() {
        let now = date(2027, 8, 1)
        let page = RenewalMonth(date: now, today: now, calendar: calendar, plans: [])
        #expect(page.dates.count == 42)
        #expect(page.dates.first == date(2027, 7, 26))
        #expect(page.cents == 0)
    }

    @Test func monthShowsAtLeastFiveWeeks() {
        let months = [date(2027, 2, 1), date(2027, 1, 1), date(2027, 5, 1)].map {
            RenewalMonth(date: $0, today: $0, calendar: calendar, plans: [])
        }
        #expect(months.map(\.dates.count) == [35, 35, 42])
        #expect(months.map(\.dates.last) == [date(2027, 3, 7), date(2027, 1, 31), date(2027, 6, 6)])
    }

    @Test func editorValidatesPrices() {
        let locale = Locale(identifier: "en_US")
        #expect(Renewal.parseCents("12.35", locale: locale) == 1235)
        #expect(Renewal.parseCents("0", locale: locale) == 0)
        #expect(Renewal.parseCents("", locale: locale) == nil)
        #expect(Renewal.parseCents(".", locale: locale) == nil)
        #expect(Renewal.parseCents("1.234", locale: locale) == nil)
        #expect(Renewal.parseCents("12,35", locale: Locale(identifier: "de_DE")) == 1235)
    }

    @Test func wholeDollarsNeverHideAnAmount() {
        let locale = Locale(identifier: "en_US")
        #expect(Renewal.wholeDollars(0.01, locale: locale) == "<$1")
        #expect(Renewal.wholeDollars(0.49, locale: locale) == "<$1")
        #expect(Renewal.wholeDollars(0.5, locale: locale) == "$1")
        #expect(Renewal.wholeDollars(12.5, locale: locale) == "$13")
    }

    @Test func focusStaysInShownYears() {
        let now = date(2027, 1, 1)
        #expect(calendar.focus(on: date(2027, 1, 31), now: now) == nil)
        #expect(calendar.focus(on: date(2027, 3, 15), now: now) == BillingDay(date(2027, 3, 1), in: calendar))
        #expect(calendar.focus(on: date(1850, 6, 1), now: now) == BillingDay(date(1900, 1, 1), in: calendar))
        #expect(calendar.focus(on: date(2500, 6, 1), now: now) == BillingDay(date(2199, 12, 1), in: calendar))
    }

    @Test func pickerKeepsASavedDayOutsideShownYears() {
        #expect(calendar.pickerDays(including: date(2027, 1, 1)) == calendar.shownDays)
        #expect(calendar.pickerDays(including: date(1850, 6, 15)).contains(date(1850, 6, 15)))
        #expect(calendar.pickerDays(including: date(2226, 6, 15)).contains(date(2226, 6, 15)))
    }

    private func upcoming(_ today: Date, _ plans: [Renewal]) -> [Date] {
        RenewalMonth(date: today, today: today, calendar: calendar, plans: plans).upcoming(days: 14).map(\.date)
    }

    @Test func upcomingCountsTodayAndStopsAfterFourteenDays() {
        let plans = [3, 4, 17, 18].map { plan(date(2027, 1, $0)) }
        #expect(upcoming(date(2027, 1, 4), plans) == [date(2027, 1, 4), date(2027, 1, 17)])
    }

    @Test func upcomingCrossesMonthAndYearEnds() {
        #expect(upcoming(date(2026, 12, 25), [plan(date(2026, 11, 5))]) == [date(2027, 1, 5)])
        #expect(upcoming(date(2027, 1, 31), [plan(date(2027, 1, 1))]) == [date(2027, 2, 1)])
        #expect(upcoming(date(2027, 2, 20), [plan(date(2027, 1, 31))]) == [date(2027, 2, 28)])
    }

    @Test func upcomingShowsEveryWeeklyRenewalInDateOrder() {
        let plans = [plan(date(2027, 1, 7), .weekly), plan(date(2026, 12, 8))]
        #expect(upcoming(date(2027, 1, 1), plans) == [7, 8, 14].map { date(2027, 1, $0) })
    }

    @Test func upcomingFindsQuarterlyAndYearlyRenewals() {
        let plans = [plan(date(2026, 10, 10), .quarterly), plan(date(2026, 1, 12), .yearly), plan(date(2026, 2, 12), .yearly)]
        #expect(upcoming(date(2027, 1, 1), plans) == [date(2027, 1, 10), date(2027, 1, 12)])
    }

    @Test func upcomingKeepsWholeDaysAcrossAClockChange() {
        var local = calendar
        local.timeZone = TimeZone(identifier: "America/New_York")!
        let today = local.date(from: DateComponents(year: 2027, month: 3, day: 10))!
        let month = RenewalMonth(date: today, today: today, calendar: local, plans: [plan(date(2027, 3, 11), .weekly)])
        #expect(month.upcoming(days: 14).map { local.component(.day, from: $0.date) } == [11, 18])
    }

    @Test func datesReadAsTodayAndTomorrow() {
        let month = RenewalMonth(date: date(2026, 12, 31), today: date(2026, 12, 31), calendar: calendar, plans: [])
        #expect(month.dateDescription(date(2026, 12, 31)).hasPrefix("Today, "))
        #expect(month.dateDescription(date(2027, 1, 1)).hasPrefix("Tomorrow, "))
        #expect(!month.dateDescription(date(2027, 1, 2)).contains("Tomorrow"))
    }

    @Test func widgetChangesAtEveryMidnightAcrossAClockChange() {
        var local = calendar
        local.timeZone = TimeZone(identifier: "America/New_York")!
        let now = local.date(from: DateComponents(year: 2027, month: 3, day: 12, hour: 15))!
        let midnights = UpcomingProvider.midnights(after: now, calendar: local)
        #expect(midnights.map { local.component(.day, from: $0) } == Array(13...19))
        #expect(midnights.allSatisfy { local.component(.hour, from: $0) == 0 })
    }
}
