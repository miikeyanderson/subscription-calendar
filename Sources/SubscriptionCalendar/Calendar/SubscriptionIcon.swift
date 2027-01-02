import SwiftUI
import WidgetKit

/// Small, offline stickers. A merchant name never leaves the device to fetch an icon.
struct SubscriptionIcon: View {
    private let merchant: SubscriptionMerchant
    private let size: CGFloat
    private let symbol: String?
    private let logo: UIImage?
    @Environment(\.widgetRenderingMode) private var renderingMode

    init(name: String, size: CGFloat, category: SubscriptionCategory = .unknown, logo: UIImage? = nil) {
        merchant = SubscriptionMerchant(name)
        self.size = size
        symbol = category.symbol
        self.logo = logo
    }

    init(purchase: Purchase, size: CGFloat) {
        merchant = SubscriptionMerchant(purchase.name)
        self.size = size
        symbol = purchase.category?.symbol ?? "bag"
        logo = nil
    }

    private var key: String { merchant.name }

    /// A given service keeps its angle when it moves to another weekday.
    static func tilt(for name: String) -> Angle {
        let key = SubscriptionMerchant(name).name
        return .degrees(key.utf8.first?.isMultiple(of: 2) == true ? -7 : 7)
    }

    private var background: Color {
        guard !key.isEmpty else { return .calendarControl }
        let palette = Color.iconColors
        let index = key.utf8.reduce(0) { ($0 * 31 + Int($1)) % palette.count }
        return palette[index]
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
        // A tinted Home Screen paints every color white, which would hide the white mark.
        shape.fill(background.opacity(renderingMode == .accented ? 0.3 : 1))
            .overlay {
                if let logo {
                    Image(uiImage: logo)
                        .resizable()
                        .widgetAccentedRenderingMode(.fullColor)
                        .scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(shape)
                } else if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.46, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .symbolRenderingMode(.monochrome)
                        .contentTransition(.opacity)
                } else {
                    Canvas { context, bounds in
                        context.scaleBy(x: bounds.width / 32, y: bounds.height / 32)
                        drawMark(in: &context)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.18), value: symbol)
            .animation(.easeInOut(duration: 0.18), value: key)
            .overlay { shape.strokeBorder(.black.opacity(0.09), lineWidth: 0.5) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private func drawMark(in context: inout GraphicsContext) {
        let initial = String(key.prefix(1)).uppercased()
        context.draw(Text(verbatim: initial.isEmpty ? "+" : initial)
            .font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(.white), at: CGPoint(x: 16, y: 16))
    }
}
