import AppKit
import SwiftUI

/// Colours and sizes from the approved design (D-92). Everything visual reads from here.
/// Light/dark values come straight from the design's CSS variables; most map to system colours.
enum Theme {
    // Colours
    static let accent = Color(nsColor: .controlAccentColor)        // --accent #007aff / #0a84ff
    static let green = Color(nsColor: .systemGreen)                  // --green
    static let orange = Color(nsColor: .systemOrange)                // --orange
    static let red = Color(nsColor: .systemRed)                      // --red
    static let text = Color.primary                                  // --text
    static let text2 = Color.secondary                               // --text2
    static let text3 = Color(nsColor: .tertiaryLabelColor)           // --text3
    static let kbd = Color.primary.opacity(0.06)                     // --kbd: keycaps, "Your text" strip, number badges
    static let skeleton = Color.primary.opacity(0.08)                // --skel
    static let separator = Color(nsColor: .separatorColor)           // --sep
    static let card = Color(nsColor: .controlBackgroundColor).opacity(0.9) // --card: version cards
    static let group = dynamic(light: NSColor.white, dark: NSColor(white: 1, alpha: 0.05))          // --group: settings groups
    static let window = dynamic(light: NSColor(white: 0.925, alpha: 1), dark: NSColor(red: 0.165, green: 0.165, blue: 0.173, alpha: 1)) // --win #ececec / #2a2a2c
    static let buttonFill = dynamic(light: NSColor.white, dark: NSColor(white: 1, alpha: 0.06))           // --btn
    static let buttonBorder = dynamic(light: NSColor(white: 0, alpha: 0.14), dark: NSColor(white: 1, alpha: 0.22)) // --btnBorder
    static let selectedFill = Color(nsColor: .controlAccentColor).opacity(0.1)
    static let warningFill = Color(nsColor: .systemOrange).opacity(0.12)

    private static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }

    // Type (pt)
    static let body: CGFloat = 13
    static let small: CGFloat = 12
    static let caption: CGFloat = 11
    static let errorTitle: CGFloat = 14
    static let errorBody: CGFloat = 12.5

    // Shapes and spacing
    static let popupWidth: CGFloat = 460
    static let settingsWidth: CGFloat = 600
    static let menuWidth: CGFloat = 290
    static let popupRadius: CGFloat = 12
    static let cardRadius: CGFloat = 8
    static let groupRadius: CGFloat = 8
    static let pad: CGFloat = 12
    static let menuBarIconWidth: CGFloat = 19
    static let menuBarIconHeight: CGFloat = 16
    static let buttonHeight: CGFloat = 22
    static let buttonHeightLarge: CGFloat = 24
    static let buttonRadius: CGFloat = 6
    static let ringSize: CGFloat = 14
    static let ringWidth: CGFloat = 2
    static let shortcutBoxRadius: CGFloat = 5
    static let shortcutBoxWidth: CGFloat = 150
    static let shortcutBoxHeight: CGFloat = 24
}
