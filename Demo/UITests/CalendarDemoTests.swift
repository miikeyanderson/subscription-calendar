import XCTest

@MainActor
final class CalendarDemoTests: XCTestCase {
    private let app = XCUIApplication()
    private var total: XCUIElement { button("total") }
    private var month: XCUIElement { button("month") }

    private func button(_ key: String) -> XCUIElement {
        app.buttons["subscriptions.\(key)"].firstMatch
    }

    /// XCTest also lists the months to the left and right, which the calendar hides from VoiceOver.
    private func day(_ number: Int) -> XCUIElement {
        let name = month.label.components(separatedBy: " ")[0]
        return app.buttons.matching(identifier: "subscriptions.day.\(number)")
            .matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }

    private func launch(large: Bool = false) {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if large {
            app.launchArguments += [
                "-UIPreferredContentSizeCategoryName", UIContentSizeCategory.accessibilityLarge.rawValue
            ]
        }
        app.launchArguments.append("-sampleData")
        app.launch()
        XCTAssertTrue(month.waitForExistence(timeout: 8))
        XCTAssertEqual(month.label, "January 2027")
        assertPayments(left: "$110.47")
    }

    private func assertPayments(left: String, paid: String = "$0.00", line: UInt = #line) {
        XCTAssertEqual(total.value as? String, "\(left) left to pay, \(paid) paid so far", line: line)
    }

    private func capture(_ title: String) {
        // Allow the sheet transition and rolling amount to settle.
        Thread.sleep(forTimeInterval: 1.1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = title
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The margin beside an element shows the surface behind it.
    private func marginBrightness(beside element: XCUIElement) -> CGFloat {
        peakBrightness(in: CGRect(x: 2, y: element.frame.midY, width: 1, height: 1))
    }

    private func peakBrightness(in area: CGRect) -> CGFloat {
        let screen = app.screenshot().image.cgImage!
        let scale = CGFloat(screen.width) / app.frame.width
        let crop = screen.cropping(to: area.applying(CGAffineTransform(scaleX: scale, y: scale)))!
        let context = CGContext(data: nil, width: crop.width, height: crop.height, bitsPerComponent: 8,
                                bytesPerRow: crop.width, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
        let pixels = UnsafeRawBufferPointer(start: context.data!, count: crop.width * crop.height)
        return CGFloat(pixels.max()!) / 255
    }

    func testLightCalendarAboveDarkList() {
        let device = XCUIDevice.shared
        let appearance = device.appearance
        addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = appearance }
        device.appearance = .light
        launch()
        capture("Split")
        XCTAssertGreaterThan(marginBrightness(beside: month), 0.9)
        XCTAssertLessThan(marginBrightness(beside: button("renewal")), 0.15)
        device.appearance = .dark
        // The simulator redraws a moment after the setting changes.
        for _ in 0..<20 where marginBrightness(beside: month) > 0.5 {
            Thread.sleep(forTimeInterval: 0.25)
        }
        capture("Dark")
        XCTAssertLessThan(marginBrightness(beside: month), 0.15)
        XCTAssertLessThan(marginBrightness(beside: button("renewal")), 0.15)
    }

    func testListReachesScreenBottom() {
        launch()
        let list = app.scrollViews["subscriptions.upcoming"].firstMatch
        XCTAssertTrue(list.exists)
        capture("List start")
        // Row text shows beside the home indicator, which covers the middle of the last 34 points.
        let bottom = app.frame.maxY - 34
        XCTAssertGreaterThan(peakBrightness(in: CGRect(x: 60, y: bottom, width: 65, height: 34)), 0.5)
        let rows = app.buttons.matching(identifier: "subscriptions.renewal")
        let title = app.staticTexts["Upcoming"].firstMatch
        XCTAssertGreaterThanOrEqual(title.frame.minY, list.frame.minY)
        let start = button("renewal").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        for _ in 0..<3 {
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -300)))
        }
        capture("List end")
        XCTAssertFalse(title.isHittable)
        let add = app.buttons["subscriptions.add"].firstMatch.frame
        XCTAssertGreaterThan(add.minX, app.frame.midX)
        XCTAssertGreaterThan(add.minY, app.frame.maxY - 100)
        XCTAssertLessThanOrEqual(rows.element(boundBy: rows.count - 1).frame.maxY, add.minY)
    }

    func testCalendarAndEditor() {
        launch()
        capture("Calendar")
        day(12).tap()
        let dateTotal = app.staticTexts["subscriptions.dayTotal"].firstMatch
        XCTAssertTrue(dateTotal.waitForExistence(timeout: 5))
        XCTAssertTrue(dateTotal.label.contains("$31.49"))
        let entries = app.buttons.matching(identifier: "subscriptions.schedule")
        XCTAssertEqual(entries.count, 3)
        capture("Shared")
        entries.matching(NSPredicate(format: "label CONTAINS 'Studio tools'")).firstMatch.tap()
        let name = app.textFields["subscriptions.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Studio tools")
        XCTAssertEqual(app.textFields["subscriptions.price"].value as? String, "14.00")
        capture("Editor")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        total.tap()
        let amount = app.staticTexts["summary.full"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertEqual(amount.value as? String, "$110.47")
        capture("Summary")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(amount.waitForNonExistence(timeout: 5))
    }

    func testTappingTheDimmedSwitchClosesTheDayCard() {
        launch()
        let spending = app.segmentedControls.buttons["Spending"].frame
        day(12).tap()
        let dateTotal = app.staticTexts["subscriptions.dayTotal"].firstMatch
        XCTAssertTrue(dateTotal.waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: spending.midX, dy: spending.midY)).tap()
        XCTAssertTrue(dateTotal.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.segmentedControls.buttons["Subscriptions"].isSelected)
    }

    func testSwipeMonthsAndReturnToToday() {
        launch()
        XCTAssertGreaterThan(button("total").frame.minY, month.frame.maxY)
        XCTAssertLessThan(button("total").frame.maxY, day(1).frame.minY)
        day(13).swipeLeft()
        XCTAssertTrue(month.wait(for: \.label, toEqual: "February 2027", timeout: 5))
        day(13).swipeRight()
        XCTAssertTrue(month.wait(for: \.label, toEqual: "January 2027", timeout: 5))
        month.tap()
        XCTAssertTrue(month.wait(for: \.label, toEqual: "December 2026", timeout: 5))
    }

    func testMonthArrows() {
        launch()
        let next = app.buttons["subscriptions.nextMonth"].firstMatch
        let previous = app.buttons["subscriptions.previousMonth"].firstMatch
        let start = next.frame
        XCTAssertGreaterThan(previous.frame.minX, month.frame.maxX)
        XCTAssertGreaterThan(start.minX, previous.frame.minX)
        XCTAssertEqual(start.midY, month.frame.midY, accuracy: 1)
        for _ in 0..<3 { next.tap() }
        XCTAssertTrue(month.wait(for: \.label, toEqual: "April 2027", timeout: 5))
        XCTAssertTrue(day(30).isHittable)
        capture("Three months on")
        for _ in 0..<4 { previous.tap() }
        XCTAssertTrue(month.wait(for: \.label, toEqual: "December 2026", timeout: 5))
        XCTAssertTrue(day(31).isHittable)
        XCTAssertEqual(next.frame, start)
    }

    /// February fits in four weeks and May needs six.
    func testMonthsKeepTheirHeight() {
        launch()
        let list = app.staticTexts["Upcoming"].firstMatch.frame
        for name in ["February", "March", "April", "May"] {
            button("nextMonth").tap()
            XCTAssertTrue(month.wait(for: \.label, toEqual: "\(name) 2027", timeout: 5))
            capture(name)
            XCTAssertEqual(app.staticTexts["Upcoming"].firstMatch.frame, list, name)
        }
        XCTAssertTrue(day(31).isHittable)
        XCTAssertLessThanOrEqual(day(31).frame.maxY, list.minY)
    }

    func testSortFromBottomBar() {
        launch()
        let sort = app.buttons["subscriptions.sort"].firstMatch
        let add = app.buttons["subscriptions.add"].firstMatch
        XCTAssertEqual(sort.frame.midY, add.frame.midY, accuracy: 1)
        XCTAssertEqual(sort.frame.maxX, add.frame.minX - 12, accuracy: 1)
        XCTAssertTrue(button("renewal").label.contains("Pool pass"))
        sort.tap()
        app.buttons["By name"].firstMatch.tap()
        XCTAssertTrue(sort.wait(for: \.label, toEqual: "By name", timeout: 5))
        XCTAssertFalse(button("renewal").label.contains("Pool pass"))
        capture("Sorted")
    }

    func testPaidSoFarThisMonth() {
        launch()
        capture("Nothing paid yet")
        month.tap()
        XCTAssertTrue(month.wait(for: \.label, toEqual: "December 2026", timeout: 5))
        assertPayments(left: "$0.00", paid: "$110.47")
        day(30).tap()
        let name = app.textFields["subscriptions.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Rent")
        app.textFields["subscriptions.price"].tap()
        app.textFields["subscriptions.price"].typeText("250")
        button("save").tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        assertPayments(left: "$250.00", paid: "$110.47")
        capture("Partly paid")
    }

    func testAddAndRemove() {
        launch()
        day(15).tap()
        let name = app.textFields["subscriptions.name"]
        let price = app.textFields["subscriptions.price"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertFalse(button("save").isEnabled)
        name.tap()
        name.typeText("Art club")
        price.tap()
        price.typeText("10")
        button("save").tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        assertPayments(left: "$120.47")
        day(15).tap()
        button("schedule").tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Art club")
        let remove = button("remove")
        if !remove.isHittable { app.swipeUp() }
        remove.tap()
        app.alerts.buttons["Remove"].firstMatch.tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        assertPayments(left: "$110.47")
    }

    func testRepeatsEveryThreeMonths() {
        launch()
        day(15).tap()
        let name = app.textFields["subscriptions.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Water filter")
        app.textFields["subscriptions.price"].tap()
        app.textFields["subscriptions.price"].typeText("10")
        button("frequency").tap()
        app.buttons["Every 3 months"].firstMatch.tap()
        capture("Every 3 months")
        button("save").tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        assertPayments(left: "$120.47")
        day(15).tap()
        XCTAssertTrue(button("schedule").waitForExistence(timeout: 5))
        XCTAssertTrue(button("schedule").label.contains("Every 3 months"))
        app.buttons["Close"].firstMatch.tap()
        for (title, amount) in [("February", "$110.47"), ("March", "$110.47"), ("April", "$120.47")] {
            day(13).swipeLeft()
            XCTAssertTrue(month.wait(for: \.label, toEqual: "\(title) 2027", timeout: 5))
            assertPayments(left: amount)
        }
    }

    func testLargeTextEditor() {
        launch(large: true)
        button("add").tap()
        XCTAssertTrue(app.textFields["subscriptions.name"].waitForExistence(timeout: 5))
        XCTAssertFalse(button("save").isEnabled)
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(total.waitForExistence(timeout: 5))
    }

    private func spending(_ key: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "spending.\(key)").firstMatch
    }

    private func spendingDay(_ number: Int) -> XCUIElement {
        app.buttons.matching(identifier: "spending.day.\(number)")
            .matching(NSPredicate(format: "label CONTAINS 'December'")).firstMatch
    }

    private func launchSpending(large: Bool = false) {
        launch(large: large)
        app.segmentedControls.buttons["Spending"].tap()
        XCTAssertTrue(spending("add").waitForExistence(timeout: 5))
        assertWeek("$92.23 spent this week, $157.77 left of $250")
    }

    private func assertWeek(_ value: String, line: UInt = #line) {
        XCTAssertEqual(spending("total").value as? String, value, line: line)
    }

    private func replaceText(of field: XCUIElement, with text: String) {
        field.tap()
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let count = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: count) + text)
        XCTAssertEqual(field.value as? String, text)
    }

    func testSpendingWeekStartsOnThursday() {
        launchSpending()
        XCTAssertEqual(spending("month").label, "December 2026")
        let first = spendingDay(24), last = spendingDay(30), next = spendingDay(31)
        XCTAssertEqual(first.frame.midY, last.frame.midY, accuracy: 1)
        XCTAssertEqual(first.frame.midX, next.frame.midX, accuracy: 1)
        XCTAssertGreaterThan(next.frame.minY, first.frame.minY)
        XCTAssertEqual(first.value as? String, "Nothing spent")
        XCTAssertEqual(spendingDay(28).value as? String, "$37.15 spent")
        spendingDay(28).tap()
        XCTAssertTrue(app.buttons.matching(identifier: "spending.purchase").element(boundBy: 1).waitForExistence(timeout: 5))
        capture("Spending")
        first.tap()
        XCTAssertTrue(app.staticTexts["No purchases"].waitForExistence(timeout: 5))
        app.segmentedControls.buttons["Subscriptions"].tap()
        XCTAssertTrue(month.isHittable)
        XCTAssertEqual(month.label, "January 2027")
        assertPayments(left: "$110.47")
    }

    func testAddEditAndRemovePurchase() {
        launchSpending()
        spending("add").tap()
        let amount = app.textFields["spending.amount"]
        let name = app.textFields["spending.name"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertFalse(spending("save").isEnabled)
        app.typeText("157.77")
        name.tap()
        name.typeText("Groceries")
        spending("save").tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        assertWeek("$250.00 spent this week, $0.00 left of $250")
        capture("Exactly on budget")

        let added = app.buttons.matching(identifier: "spending.purchase")
            .matching(NSPredicate(format: "label CONTAINS 'Groceries'")).firstMatch
        added.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Groceries")
        replaceText(of: amount, with: "200")
        spending("save").tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        assertWeek("$292.23 spent this week, $42.23 over $250")
        capture("Over budget")

        added.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        let remove = spending("remove")
        if !remove.isHittable { app.swipeUp() }
        remove.tap()
        app.alerts.buttons["Remove"].firstMatch.tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        assertWeek("$92.23 spent this week, $157.77 left of $250")
        XCTAssertFalse(added.exists)
    }

    func testChangeWeeklyBudget() {
        launchSpending(large: true)
        capture("Spending in large text")
        spending("total").tap()
        let budget = app.textFields["spending.budget"]
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        replaceText(of: budget, with: "0")
        XCTAssertFalse(spending("budget.save").isEnabled)
        replaceText(of: budget, with: "90.50")
        spending("budget.save").tap()
        XCTAssertTrue(budget.waitForNonExistence(timeout: 5))
        assertWeek("$92.23 spent this week, $1.73 over $90.50")
    }
}
