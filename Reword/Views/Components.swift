import KeyboardShortcuts
import SwiftUI

/// Small rounded key label, e.g. "esc", "↩", "1". `fill`/`ink` change it for dark or blue backgrounds.
struct KeyCap: View {
    let label: String
    var fill: Color = Theme.kbd
    var ink: Color = Theme.text2
    var compact = false
    var body: some View {
        Text(label)
            .font(.system(size: compact ? Theme.kbdLabelSmall : Theme.kbdLabel, weight: .medium))
            .foregroundStyle(ink)
            .padding(.horizontal, compact ? 4 : 5)
            .frame(minWidth: compact ? Theme.kbdSizeSmall : Theme.kbdSize,
                   minHeight: compact ? Theme.kbdSizeSmall : Theme.kbdSize)
            .background(fill, in: RoundedRectangle(cornerRadius: Theme.kbdRadius))
    }
}

/// Round number badge on each version card; blue when it's the default choice.
struct NumberBadge: View {
    let number: Int
    var highlighted = false
    var body: some View {
        Text("\(number)")
            .font(.system(size: Theme.numberBadgeFont, weight: .semibold).monospacedDigit())
            .foregroundStyle(highlighted ? Theme.onAccentText : Theme.text2)
            .frame(width: Theme.badgeSize, height: Theme.badgeSize)
            .background(highlighted ? Theme.accent : Theme.kbd, in: Circle())
    }
}

/// Coloured status dot; `halo` adds the soft ring used in Settings.
struct StatusDot: View {
    let color: Color
    var halo = false
    var body: some View {
        Circle().fill(color)
            .frame(width: halo ? Theme.statusDot : Theme.statusDotSmall, height: halo ? Theme.statusDot : Theme.statusDotSmall)
            .background(Circle().fill(color.opacity(halo ? Theme.statusHaloOpacity : 0)).padding(-Theme.statusHalo))
    }
}

/// The small rounded-square icon on error messages.
struct ErrorIcon: View {
    let systemName: String
    let color: Color
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: Theme.errorIconSize, height: Theme.errorIconSize)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.errorIconRadius))
    }
}

/// The pill button used in the popup and Settings (Copy, Replace, Choose…). `prominent` is the blue one.
struct PopupButtonStyle: ButtonStyle {
    var prominent = false
    var large = false
    /// Accent-coloured text on a normal button, e.g. "Set location…".
    var tinted = false
    /// Shorter, for strips (the note strip's "Change").
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        PillButton(configuration: configuration, prominent: prominent, large: large, tinted: tinted, small: small)
    }

    private struct PillButton: View {
        let configuration: Configuration
        let prominent: Bool
        let large: Bool
        let tinted: Bool
        let small: Bool
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            let label = configuration.label
                .font(.system(size: large ? Theme.body : Theme.pill, weight: .medium))
                .foregroundStyle(prominent ? Theme.onAccentText : tinted ? Theme.accent : Theme.text)
                .padding(.horizontal, Theme.buttonPadH)
                .frame(height: small ? Theme.smallButtonHeight : Theme.buttonHeight)
            Group {
                if prominent {
                    label
                        .background(Capsule().fill(Theme.accent))
                        .overlay(Capsule().inset(by: 0.5).stroke(
                            LinearGradient(colors: [Theme.accentHighlight, .clear], startPoint: .top, endPoint: .center),
                            lineWidth: 1))
                        .shadow(color: Theme.accent.opacity(Theme.accentShadowOpacity),
                                radius: Theme.accentShadowRadius, y: Theme.accentShadowY)
                } else {
                    label.controlPill(Capsule(), fill: hovering && isEnabled ? Theme.controlFillHover : Theme.controlFill)
                }
            }
            .brightness(configuration.isPressed ? -0.06 : 0)
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Capsule())
            .onHover { hovering = $0 }
        }
    }
}

extension ButtonStyle where Self == PopupButtonStyle {
    static var popup: PopupButtonStyle { PopupButtonStyle() }
    static var popupProminent: PopupButtonStyle { PopupButtonStyle(prominent: true) }
    static var popupLarge: PopupButtonStyle { PopupButtonStyle(large: true) }
    static var popupLargeProminent: PopupButtonStyle { PopupButtonStyle(prominent: true, large: true) }
    static var popupLargeTinted: PopupButtonStyle { PopupButtonStyle(large: true, tinted: true) }
    static var popupSmall: PopupButtonStyle { PopupButtonStyle(small: true) }
}

/// A glass group with a heading above and an optional note below, as in the Settings design.
struct SettingsGroup<Content: View>: View {
    let title: String
    var detail: String? = nil
    var footnote: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.groupTitleGap) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: Theme.small, weight: .semibold)).foregroundStyle(Theme.text2)
                if let detail { Text(detail).font(.system(size: Theme.small)).foregroundStyle(Theme.text2) }
            }
            .padding(.horizontal, 6)
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassGroup(RoundedRectangle(cornerRadius: Theme.groupRadius, style: .continuous))
            if let footnote {
                Text(footnote)
                    .font(.system(size: Theme.hint))
                    .foregroundStyle(Theme.text2)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
                    .padding(.top, 1)
            }
        }
    }
}

/// The thin line between rows inside a SettingsGroup.
struct GroupDivider: View {
    var body: some View { Rectangle().fill(Theme.separator).frame(height: 1) }
}

/// One row inside a SettingsGroup: title and help text on the left, a control on the right.
struct SettingsRow<Trailing: View>: View {
    let title: String
    var help: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: Theme.body))
                if let help {
                    Text(help).font(.system(size: Theme.hint)).foregroundStyle(Theme.text2)
                        .lineSpacing(1.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, Theme.rowPadH)
        .padding(.vertical, Theme.rowPadV)
        .frame(minHeight: Theme.rowMinHeight)
    }
}

/// The shortcut recorder in the design's white pill (the stock one is a search-field capsule).
struct ShortcutBox: View {
    let name: KeyboardShortcuts.Name

    var body: some View {
        BezelFreeRecorder(name: name)
            .frame(width: Theme.shortcutBoxWidth - 12, height: Theme.shortcutBoxHeight - 8)
            .padding(.horizontal, 6)
            .frame(width: Theme.shortcutBoxWidth, height: Theme.shortcutBoxHeight)
            .controlPill(Capsule())
    }
}

private struct BezelFreeRecorder: NSViewRepresentable {
    let name: KeyboardShortcuts.Name

    func makeNSView(context: Context) -> KeyboardShortcuts.RecorderCocoa {
        let view = KeyboardShortcuts.RecorderCocoa(for: name)
        view.isBezeled = false
        view.isBordered = false
        view.drawsBackground = false
        view.focusRingType = .none
        return view
    }

    func updateNSView(_ nsView: KeyboardShortcuts.RecorderCocoa, context: Context) {}
}
