import SwiftUI

/// Neutral ink, paper and secondary labels. Keep the calendar separate
/// from the canvas so its edge remains visible in dark appearance.
nonisolated extension Color {
    private static func neutral(_ light: Int, _ dark: Int, increased: (Int, Int)? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let pair = traits.accessibilityContrast == .high ? (increased ?? (light, dark)) : (light, dark)
            return UIColor(white: CGFloat(traits.userInterfaceStyle == .dark ? pair.1 : pair.0) / 255, alpha: 1)
        })
    }

    static let calendarCanvas = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 17 / 255, alpha: 1)
            : UIColor(red: 240 / 255, green: 241 / 255, blue: 243 / 255, alpha: 1)
    })
    static let calendarPaper = neutral(255, 35)
    static let calendarInk = neutral(16, 247)
    static let calendarDetail = neutral(94, 188, increased: (64, 230))
    static let calendarControl = neutral(100, 181, increased: (63, 230))
    static let calendarMuted = neutral(108, 168, increased: (76, 225))
    static let calendarOutside = neutral(115, 152, increased: (102, 194))
    static let calendarEdge = neutral(225, 64, increased: (149, 124))
    static let calendarMenuText = neutral(96, 201, increased: (54, 232))
    static let calendarMenu = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 0.18, alpha: 1)
            : UIColor(red: 242 / 255, green: 242 / 255, blue: 245 / 255, alpha: 1)
    })
    static let calendarRemove = Color(uiColor: UIColor { traits in
        if traits.accessibilityContrast != .high {
            return traits.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.55, blue: 0.55, alpha: 1)
                : UIColor(red: 0.75, green: 0.1, blue: 0.14, alpha: 1)
        }
        return traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.72, blue: 0.72, alpha: 1)
            : UIColor(red: 0.57, green: 0.03, blue: 0.07, alpha: 1)
    })
    static let calendarHeading = Color(uiColor: UIColor { traits in
        traits.accessibilityContrast == .high && traits.userInterfaceStyle != .dark
            ? UIColor(red: 0, green: 98 / 255, blue: 204 / 255, alpha: 1)
            : UIColor(red: 0, green: 149 / 255, blue: 1, alpha: 1)
    })
    static let calendarDate = Color(uiColor: UIColor { traits in
        guard traits.accessibilityContrast == .high else {
            return UIColor(red: 230 / 255, green: 50 / 255, blue: 35 / 255, alpha: 1)
        }
        return traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 120 / 255, blue: 105 / 255, alpha: 1)
            : UIColor(red: 190 / 255, green: 20 / 255, blue: 10 / 255, alpha: 1)
    })

    // The renewal list is always dark, so these have no light value.
    static let calendarLaterDate = Color(red: 160 / 255, green: 172 / 255, blue: 189 / 255)
    static let calendarPaid = Color(uiColor: UIColor { traits in
        traits.accessibilityContrast == .high
            ? UIColor(red: 138 / 255, green: 147 / 255, blue: 159 / 255, alpha: 1)
            : UIColor(red: 87 / 255, green: 94 / 255, blue: 102 / 255, alpha: 1)
    })

    // Only used for custom services without an illustrated mark.
    static let iconColors: [Color] = [
        0xC85A4B, 0xD47B4A, 0xC99A3E, 0x5E8C6A, 0x3F8880, 0x4A789C,
        0x5B669E, 0x7E6096, 0xB55D7A, 0x7A6352, 0x59656F, 0x443E36
    ].map { value in
        Color(red: Double(value >> 16) / 255, green: Double(value >> 8 & 255) / 255,
              blue: Double(value & 255) / 255)
    }
}
