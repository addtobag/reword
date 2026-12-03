import AppKit
import SwiftUI

/// Colours and sizes from the approved design (D-101, direction B "Float": Liquid Glass).
/// Everything visual reads from here. Light values come straight from the design's CSS;
/// dark values are the same idea turned round (the design only shows light).
enum Theme {
    // MARK: Colours

    static let accent = Color(nsColor: .controlAccentColor)        // #0a7aff (the system blue)
    static let green = Color(nsColor: .systemGreen)                  // #34c759
    static let orange = Color(nsColor: .systemOrange)
    static let red = Color(nsColor: .systemRed)
    static let text = Color.primary                                  // #1d1d1f
    static let text2 = Color.secondary                               // rgba(0,0,0,.55)
    static let text3 = dynamic(light: NSColor(white: 0, alpha: 0.45), dark: NSColor(white: 1, alpha: 0.45)) // rgba(0,0,0,.45)
    static let kbd = dynamic(light: NSColor(white: 0, alpha: 0.07), dark: NSColor(white: 1, alpha: 0.1))   // keycaps, number badges
    static let chip = dynamic(light: NSColor(white: 0, alpha: 0.05), dark: NSColor(white: 1, alpha: 0.08))  // "Same length" label
    static let skeleton = Color.primary.opacity(0.08)
    static let separator = dynamic(light: NSColor(white: 0, alpha: 0.07), dark: NSColor(white: 1, alpha: 0.1)) // rows inside a group
    static let warningFill = Color(nsColor: .systemOrange).opacity(0.12)

    /// Glass surfaces (cards, header pill, settings groups). On macOS 26+ these tint real Liquid Glass;
    /// on older systems they sit on a material.
    static let glassTint = dynamic(light: NSColor(white: 1, alpha: 0.25), dark: NSColor(white: 0, alpha: 0.12))
    static let glassFallbackFill = dynamic(light: NSColor(white: 1, alpha: 0.5), dark: NSColor(white: 1, alpha: 0.06))   // .g rgba(255,255,255,.5)
    static let selectedCardTint = dynamic(light: NSColor(white: 1, alpha: 0.55), dark: NSColor(white: 1, alpha: 0.1))
    static let selectedCardFallbackFill = dynamic(light: NSColor(white: 1, alpha: 0.72), dark: NSColor(white: 1, alpha: 0.12)) // .card.on
    static let groupTint = dynamic(light: NSColor(white: 1, alpha: 0.45), dark: NSColor(white: 1, alpha: 0.04))
    static let groupFallbackFill = dynamic(light: NSColor(white: 1, alpha: 0.62), dark: NSColor(white: 1, alpha: 0.07))  // .grp
    static let glassHighlight = dynamic(light: NSColor(white: 1, alpha: 0.95), dark: NSColor(white: 1, alpha: 0.18))     // inset top line
    static let glassEdge = dynamic(light: NSColor(white: 0, alpha: 0.1), dark: NSColor(white: 1, alpha: 0.14))           // 0 0 0 .5px
    static let selectedRing = Color(nsColor: .controlAccentColor).opacity(0.75)                                         // 0 0 0 2px
    static let shadow = Color(red: 10 / 255, green: 30 / 255, blue: 80 / 255)                                          // rgba(10,30,80,…)
    static let selectedShadow = Color(red: 10 / 255, green: 60 / 255, blue: 160 / 255)                                 // rgba(10,60,160,.32)

    /// The keyboard hint pill under the popup: dark glass with white text.
    static let hintTint = Color.black.opacity(0.4)
    static let hintFallbackFill = Color.black.opacity(0.3)
    static let hintText = Color.white.opacity(0.92)
    static let hintKey = Color.white.opacity(0.2)
    static let onAccentKey = Color.white.opacity(0.22)
    static let onAccentText = Color.white
    /// inset 0 1px 0 rgba(255,255,255,.3) on blue buttons.
    static let accentHighlight = Color.white.opacity(0.3)
    static let statusHaloOpacity: Double = 0.2
    static let tabIconIdleOpacity: Double = 0.75

    /// Buttons, fields, shortcut box and the provider switch: white pills.
    static let controlFill = dynamic(light: NSColor(white: 1, alpha: 0.75), dark: NSColor(white: 1, alpha: 0.12))
    static let controlFillHover = dynamic(light: NSColor.white, dark: NSColor(white: 1, alpha: 0.18))
    static let fieldFill = dynamic(light: NSColor(white: 1, alpha: 0.7), dark: NSColor(white: 0, alpha: 0.2))
    static let fieldEdge = dynamic(light: NSColor(white: 0, alpha: 0.08), dark: NSColor(white: 1, alpha: 0.12))
    static let rowHover = Color.primary.opacity(0.04)
    static let removeHover = Color.primary.opacity(0.06)

    /// Settings window: a light wash over the blurred desktop (.win rgba(255,255,255,.3)).
    static let windowWash = dynamic(light: NSColor(white: 1, alpha: 0.3), dark: NSColor(white: 0, alpha: 0.15))
    static let tabBarTint = dynamic(light: NSColor(white: 1, alpha: 0.4), dark: NSColor(white: 1, alpha: 0.05))
    static let tabBarFallbackFill = dynamic(light: NSColor(white: 1, alpha: 0.55), dark: NSColor(white: 1, alpha: 0.08))

    private static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }

    // MARK: Type (pt)

    static let body: CGFloat = 13
    static let small: CGFloat = 12
    static let caption: CGFloat = 11
    static let hint: CGFloat = 11.5           // card subtitle, help text, keyboard hints
    static let pill: CGFloat = 12.5           // header pill, popup buttons
    static let cardTitle: CGFloat = 13.5
    static let cardText: CGFloat = 14
    static let cardLineSpacing: CGFloat = 4   // line-height 1.5
    static let errorTitle: CGFloat = 14
    static let errorBody: CGFloat = 12.5
    static let kbdLabel: CGFloat = 11
    static let kbdLabelSmall: CGFloat = 10    // keycap inside a button
    static let mono: CGFloat = 12.5

    // MARK: Popup

    static let popupWidth: CGFloat = 470
    /// Clear space round the popup so the soft shadows aren't cut off.
    static let popupShadowRoom: CGFloat = 28
    static let stackGap: CGFloat = 10
    static let cardRadius: CGFloat = 24
    static let cardPadH: CGFloat = 16
    static let cardPadV: CGFloat = 14
    static let headerHeight: CGFloat = 34
    static let headerPadLeading: CGFloat = 12
    static let headerPadTrailing: CGFloat = 6
    static let hintGap: CGFloat = 6           // between keycaps and words in the hint pill
    static let chipPadH: CGFloat = 8
    static let chipPadV: CGFloat = 2
    static let cardRowGap: CGFloat = 7        // title row → text
    static let actionsTop: CGFloat = 11       // text → Copy / Replace
    static let actionsFade: Double = 0.15     // seconds for Copy / Replace to fade in on hover
    /// Everything in the finished popup except the three texts (header, card rows, buttons, hint, gaps,
    /// shadow room, screen margin). Long texts scroll inside their card so the popup fits the screen.
    static let popupChrome: CGFloat = 480
    static let cardTextMaxDefault: CGFloat = 220
    static let cardTextMaxFloor: CGFloat = 90
    static let cardTextFade: CGFloat = 24     // soft bottom edge on text that scrolls
    static let skeletonGap: CGFloat = 9
    static let skeletonHeight: CGFloat = 8
    static let skeletonPadV: CGFloat = 5
    static let closeSize: CGFloat = 24
    static let closeIcon: CGFloat = 10
    static let badgeSize: CGFloat = 22
    static let numberBadgeFont: CGFloat = 11.5
    static let buttonHeight: CGFloat = 30
    static let buttonPadH: CGFloat = 13
    static let kbdSize: CGFloat = 18
    static let kbdSizeSmall: CGFloat = 16
    static let kbdRadius: CGFloat = 5
    static let ringSize: CGFloat = 14
    static let ringWidth: CGFloat = 2
    static let glyphSize: CGFloat = 16
    static let selectedRingWidth: CGFloat = 2
    static let errorIconSize: CGFloat = 30
    static let errorIconRadius: CGFloat = 9
    static let commandRadius: CGFloat = 12

    // Shadows (CSS blur ÷ 2 = SwiftUI radius)
    static let glassShadowRadius: CGFloat = 22   // 0 18px 44px rgba(10,30,80,.26)
    static let glassShadowY: CGFloat = 18
    static let glassShadowOpacity: Double = 0.26
    static let selectedShadowRadius: CGFloat = 25 // 0 22px 50px rgba(10,60,160,.32)
    static let selectedShadowY: CGFloat = 22
    static let selectedShadowOpacity: Double = 0.32
    static let accentShadowRadius: CGFloat = 5    // 0 3px 10px accent .35
    static let accentShadowY: CGFloat = 3
    static let accentShadowOpacity: Double = 0.35

    // MARK: Note (D-108 "Add a note")

    static let noteChip = accent.opacity(0.12)   // the note on the "Your note" strip
    /// The light band that sweeps over the dimmed versions while rewriting with a note.
    static let sweep = dynamic(light: NSColor(white: 1, alpha: 0.45), dark: NSColor(white: 1, alpha: 0.12))
    static let noteFieldHeight: CGFloat = 44
    static let noteFieldPadLeading: CGFloat = 16
    static let noteFieldPadTrailing: CGFloat = 8
    static let noteStripPadLeading: CGFloat = 14
    static let noteIcon: CGFloat = 11.5
    static let notePillHeight: CGFloat = 24   // "Add a note" in the header
    static let notePillPadH: CGFloat = 9
    static let notePillGap: CGFloat = 5       // pencil, words and "/" inside the pill
    static let notePillLeading: CGFloat = 2   // extra room between the timing and the pill
    static let noteFieldGap: CGFloat = 10     // pencil, field and send button
    static let noteStripGap: CGFloat = 8      // pieces of the "Your note" strip
    static let smallButtonHeight: CGFloat = 26 // "Change" on the note strip
    static let sendButtonSize: CGFloat = 28
    static let sendIcon: CGFloat = 12
    static let dimmedCardOpacity: Double = 0.38
    static let sweepDuration: Double = 1.6
    static let sweepWidth: CGFloat = 0.45      // of the card's width
    /// Waiting for the note field to get the keyboard before moving the cursor: up to 20 × 25ms.
    static let cursorToEndTries = 20
    static let cursorToEndInterval: Double = 0.025

    // MARK: Settings

    static let settingsWidth: CGFloat = 820
    static let settingsPadH: CGFloat = 40
    static let settingsPadTop: CGFloat = 14
    static let settingsPadBottom: CGFloat = 30
    static let tabBarTop: CGFloat = 10
    static let tabHeight: CGFloat = 34
    static let tabPadH: CGFloat = 14
    static let tabBarPad: CGFloat = 4
    static let tabIcon: CGFloat = 14
    static let groupRadius: CGFloat = 22
    static let groupGap: CGFloat = 18
    static let groupTitleGap: CGFloat = 7
    static let rowPadH: CGFloat = 16
    static let rowPadV: CGFloat = 13
    static let rowMinHeight: CGFloat = 52
    static let groupShadowRadius: CGFloat = 10    // 0 6px 20px rgba(10,30,80,.08)
    static let groupShadowY: CGFloat = 6
    static let groupShadowOpacity: Double = 0.08
    static let fieldRadius: CGFloat = 12
    static let fieldHeight: CGFloat = 32
    static let segmentHeight: CGFloat = 28
    static let segmentPadH: CGFloat = 16
    static let segmentInset: CGFloat = 3
    static let shortcutBoxWidth: CGFloat = 160
    static let shortcutBoxHeight: CGFloat = 30
    static let statusDot: CGFloat = 8
    static let statusDotSmall: CGFloat = 7     // menu
    static let editorHeight: CGFloat = 70      // "How I write" and each sample
    static let statusHalo: CGFloat = 3
    static let removeSize: CGFloat = 24

    // MARK: Menu (unchanged from D-92)

    static let menuWidth: CGFloat = 290
    static let menuBarIconWidth: CGFloat = 19
    static let menuBarIconHeight: CGFloat = 16
    static let pad: CGFloat = 12
}
