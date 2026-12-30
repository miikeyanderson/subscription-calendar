@testable import SubscriptionCalendar
import SwiftUI
import Testing

@MainActor
struct SubscriptionCalendarTests {
    @Test func changingSampleDataSwitchesStores() {
        let sample = image(of: host(sampleData: true))
        let saved = image(of: host(sampleData: false))
        #expect(sample == image(of: host(sampleData: true)))
        #expect(sample != saved)

        let changing = host(sampleData: true)
        changing.rootViewController!.view.layoutIfNeeded()
        (changing.rootViewController as! UIHostingController<SubscriptionCalendar>).rootView = SubscriptionCalendar()
        #expect(image(of: changing) == saved)
    }

    private func host(sampleData: Bool) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UIHostingController(rootView: SubscriptionCalendar(sampleData: sampleData))
        window.isHidden = false
        return window
    }

    /// Waits for transitions to settle before drawing.
    private func image(of window: UIWindow) -> Data? {
        window.layoutIfNeeded()
        RunLoop.main.run(until: .now + 1)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { context in
            window.layer.render(in: context.cgContext)
        }.pngData()
    }
}
