# Source map

This repository began as an independent example. The current calendar replaces that implementation with the SwiftUI component from **OpenRenewals 2.0.1 (13)**. The example’s original data types and binding initializer are no longer the package API.

## What matches the release

At extraction, 14 files under [Calendar](../Sources/SubscriptionCalendar/Calendar) matched the release sources byte for byte. This fork has since changed several of them, and swaps the spiral-bound page and its curl for a plain grid that slides between months.

| Area | Files |
| --- | --- |
| Month and paging | CalendarScreen.swift, SubscriptionCalendarView.swift |
| Schedules and categories | Renewal.swift, SubscriptionCategory.swift |
| Rows and day presentation | RenewalList.swift, SharedDayCard.swift, SubscriptionDaySheet.swift |
| Editing and summary | RenewalEditor.swift, MonthDetail.swift |
| Presentation | Palette.swift, Sheet.swift, SubscriptionIcon.swift, Typography.swift |

The fifteenth file, **RenewalCalendar.swift**, accepts a reference day and an initial month. These replace the app’s simulator-only clock override and let the demo open a reproducible month. It also shares month navigation with the Spending view.

**MonthGrid.swift**, **CalendarLayout.swift** and **FormParts.swift** hold the grid, page layout and form rows that both views share. The `Spending` folder and [PurchaseStore.swift](../Sources/SubscriptionCalendar/PurchaseStore.swift) were written for this repository and are not part of the original files.

The [store](../Sources/SubscriptionCalendar/RenewalStore.swift) implements the operations the views call. It saves entries to a JSON file and keeps the sample calendar in memory. The [package entry point](../Sources/SubscriptionCalendar/SubscriptionCalendar.swift) supplies the sample records, rounded typography, tint and a package-specific privacy destination. The app’s storage, app icon, private project settings and release infrastructure are outside this repository.

Changes in the shared files can be reviewed and applied by filename. Keep the reference clock, sample data and package storage separate when porting a patch. The app has its own release process and does not track this repository automatically.

## Visual checks

These images come from the runnable demo, launched with `-sampleData` on an iPhone 17 simulator, with US English and standard text size. The example data matches the fictional records used for the release screenshots. The three entries on January 12 total $31.49. January has nine renewals totaling $110.47.

<p align="center">
  <img src="editor.png" width="38%" alt="Edit Studio tools, a monthly subscription costing $14">
  <img src="summary.png" width="38%" alt="January category totals and scheduled renewals">
</p>

## Provenance

The calendar evolved from SwiftUI work in Big Numbers, a standalone calendar study and the OpenRenewals app. The study used outside visual references. Their authorship was not established from the available project records. No mockups, reference videos, external illustrations or service logos are distributed here.

The calendar, sheets and stickers are drawn in code. Category icons use system symbols at runtime. The MIT license applies to the contributed implementation and documentation. It does not grant rights to third-party designs, names, trademarks or system artwork.
