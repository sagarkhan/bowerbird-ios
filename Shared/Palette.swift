import SwiftUI
import UIKit

// Design system v2 "Satin Bower". One teal for the main action, violet for
// anything the on-device AI found, amber for dates. Warm neutrals.

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

extension Color {
    /// A color that follows light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

enum Palette {
    // Bower teal: the main action only
    static let tint = Color(light: 0x0E6B5C, dark: 0x45C2A8)
    /// Text on a tint fill. Dark text in dark mode keeps 8.6:1 contrast.
    static let onTint = Color(light: 0xFFFFFF, dark: 0x0B1F1B)
    static let tintSoft = Color(light: 0xE2EFEC, dark: 0x163029)
    static let tintSoftText = Color(light: 0x0A5246, dark: 0x8FE0CE)

    // Satin violet: AI findings
    static let ai = Color(light: 0x5B47D6, dark: 0xA99BFF)
    static let aiSoft = Color(light: 0xEEEBFF, dark: 0x25203F)
    static let aiMark = Color(light: 0x3F2FB0, dark: 0xCFC6FF)

    // Amber: dates and reminders
    static let time = Color(light: 0x9A4A08, dark: 0xF2AE5B)
    static let timeSoft = Color(light: 0xFDF3E4, dark: 0x33261A)
    static let timeBorder = Color(light: 0xF1D9B5, dark: 0x4A3722)

    // Neutrals
    static let ground = Color(light: 0xF4F3EF, dark: 0x121110)
    static let card = Color(light: 0xFFFFFF, dark: 0x1C1B19)
    static let card2 = Color(light: 0xF1F0EB, dark: 0x262421)
    static let text = Color(light: 0x121417, dark: 0xF3F1EC)
    static let secondary = Color(light: 0x4A505A, dark: 0xB4B0A8)
    static let separator = Color(light: 0xEEECE6, dark: 0x2E2C29)
    /// A visible line between side-by-side panes.
    static let rule = Color(light: 0xD9D6CE, dark: 0x3A3834)
    static let danger = Color(light: 0xB3261E, dark: 0xFF8A80)
}
