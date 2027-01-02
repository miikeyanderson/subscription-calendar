# Subscription Calendar

The SwiftUI renewal calendar from **OpenRenewals 2.0.1 (build 13)**, packaged with a runnable iOS demo. Swipe or use the arrows to change months, tap a date to see its renewals, or tap the amount for a monthly breakdown.

<p align="center">
  <img src="Docs/light.png" width="30%" alt="January 2027 calendar showing $110.47 due">
  <img src="Docs/detail.png" width="30%" alt="Three renewals on January 12 totaling $31.49">
  <img src="Docs/dark.png" width="30%" alt="The same calendar in dark mode">
</p>

## Run the demo

1. Open [CalendarDemo.xcodeproj](Demo/CalendarDemo.xcodeproj) in Xcode 27.3 or another compatible Xcode with Swift 6.2 or later.
2. Select **CalendarDemo**, choose an iPhone simulator running iOS 18.6 or later and press **⌘R**.
3. Tap a date or **+** to add a subscription. The calendar starts empty on today’s date and keeps your entries between launches.

To open the sample calendar shown above, choose **Product > Scheme > Edit Scheme**, select **Run**, then **Arguments**, and add `-sampleData` under **Arguments Passed On Launch**. It has nine fictional monthly subscriptions, a reference date of December 29, 2026 and an opening month of January 2027. Tap **12**, then **Studio tools** to edit the $14 renewal. Swipe left or tap the forward arrow for February, or tap the month title to return to the reference date. Sample changes live in memory and reset on relaunch.

The project links the local package. No account, external service or project generator is required.

## Use the package

Add `https://github.com/zhast/subscription-calendar` in Xcode with the `main` branch and link the **SubscriptionCalendar** library to an iOS target.

```swift
import SubscriptionCalendar
import SwiftUI

struct CalendarScreen: View {
    var body: some View {
        SubscriptionCalendar()
    }
}
```

`SubscriptionCalendar()` starts today and saves entries to `SubscriptionCalendar/plans.json` in the app’s Application Support folder. Every calendar in the app shares that file. If the file can’t be read, the calendar says so and leaves it unchanged. To show a brand’s logo on an entry, put a square PNG named after the entry’s `id` in a `logos` folder beside that file. The app reads it at launch and never downloads one. Use `SubscriptionCalendar(sampleData: true)` for the in-memory sample. Both modes support adding, editing and removing entries. Amounts are in USD. The current month shows renewals from today onward. Other months show the full scheduled amount. Each calendar icon has its price below it. A date with several renewals shows each icon for 4 seconds, above the total for that day. The amount at the left of each week is the total for all seven days, including days in a neighboring month, rounded to the nearest dollar. The calendar cannot confirm a payment or cancel a subscription.

The Spending view lists what you bought, day by day, against a weekly budget. Its week runs Thursday to Wednesday, and the header always shows the current one. Purchases and the budget, $250 until you change it, are saved in `purchases.json` beside `plans.json`. Nothing in Subscriptions counts toward the budget. `PurchaseStore` adds purchases without any screen, so an import can use it too.

`UpcomingWidget` is a medium or large Home Screen widget with the renewals due in the next 14 days. Add it to the `WidgetBundle` of your app’s widget extension, as in [CalendarWidget.swift](Demo/Widget/CalendarWidget.swift). The app saves a copy of its entries and small logos for the widget in the App Group `group.org.example.SubscriptionCalendar.Demo`, so both targets need that App Group. To use another group, change it in [WidgetCopy.swift](Sources/SubscriptionCalendar/Widget/WidgetCopy.swift).

## Contribute to the app calendar

Start in [Sources/SubscriptionCalendar/Calendar](Sources/SubscriptionCalendar/Calendar). The filenames correspond to the released app. The [source map](Docs/Source.md) identifies shared files and the small integration boundary.

| Change | Start here |
| --- | --- |
| Month layout and paging | MonthGrid.swift, CalendarLayout.swift, SubscriptionCalendarView.swift |
| Dates, recurrence, totals | Renewal.swift |
| Day card and renewal rows | SharedDayCard.swift, SubscriptionDaySheet.swift, RenewalList.swift |
| Add, edit and remove | RenewalEditor.swift |
| Spending week, purchases and budget | SpendingWeek.swift, PurchaseStore.swift, SpendingScreen.swift |
| Home Screen widget | UpcomingWidget.swift, UpcomingWidgetView.swift, WidgetCopy.swift |
| Colors, type and symbols | Palette.swift, Typography.swift, SubscriptionCategory.swift, SubscriptionIcon.swift |

Open a pull request against `main`. Describe how to reproduce the issue and include a test or before-and-after screenshots for visual changes. Keep demo fixtures and storage outside the shared folder. Maintainers can port a reviewed change to the matching app files and test it there. Merging here does not change the shipped app automatically.

### Tests

From the repository root, run the package tests and the demo UI tests on an installed simulator. Replace the destination name if needed.

```sh
destination='platform=iOS Simulator,name=iPhone 17 Pro'
xcodebuild test -scheme SubscriptionCalendar \
  -destination "$destination" -parallel-testing-enabled NO
xcodebuild test -project Demo/CalendarDemo.xcodeproj -scheme CalendarDemo \
  -destination "$destination" -parallel-testing-enabled NO
```

The package uses iOS frameworks. Run its tests against an iOS simulator. The app tests also run with **⌘U** in the demo project.

[MIT license](LICENSE) · [Source, screenshots and integration notes](Docs/Source.md)
