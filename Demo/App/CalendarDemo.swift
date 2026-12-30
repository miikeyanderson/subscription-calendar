import SubscriptionCalendar
import SwiftUI

@main
struct CalendarDemo: App {
    var body: some Scene {
        WindowGroup {
            SubscriptionCalendar(sampleData: ProcessInfo.processInfo.arguments.contains("-sampleData"))
        }
    }
}
