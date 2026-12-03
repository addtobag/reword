import SwiftUI

/// Small rounded key label, e.g. "esc", "↩", "1".
struct KeyCap: View {
    let label: String
    var body: some View {
        Text(label)
            .font(.system(size: Theme.caption, weight: .medium))
            .foregroundStyle(Theme.text2)
            .padding(.horizontal, 4)
            .frame(minWidth: 17, minHeight: 17)
            .background(Theme.kbd, in: RoundedRectangle(cornerRadius: 4))
    }
}

/// Numbered badge on each version card; blue when it's the default choice.
struct NumberBadge: View {
    let number: Int
    var highlighted = false
    var body: some View {
        Text("\(number)")
            .font(.system(size: Theme.caption, weight: .semibold).monospacedDigit())
            .foregroundStyle(highlighted ? Color.white : Theme.text2)
            .frame(width: 17, height: 17)
            .background(highlighted ? Theme.accent : Theme.kbd, in: RoundedRectangle(cornerRadius: 4))
    }
}

struct StatusDot: View {
    let color: Color
    var body: some View { Circle().fill(color).frame(width: 7, height: 7) }
}

/// The small rounded-square icon on error messages.
struct ErrorIcon: View {
    let systemName: String
    let color: Color
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 28, height: 28)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))
    }
}

/// Compact button used in the popup (Copy / Replace). `prominent` is the blue one.
struct PopupButtonStyle: ButtonStyle {
    var prominent = false
    var large = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: large ? Theme.body : Theme.small, weight: .medium))
            .foregroundStyle(prominent ? Color.white : Theme.text)
            .padding(.horizontal, large ? 12 : 9)
            .frame(height: large ? 24 : 22)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(prominent ? Theme.accent : Color(nsColor: .controlColor))
                    .shadow(color: .black.opacity(0.08), radius: 0.5, y: 0.5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(prominent ? Color.clear : Theme.separator, lineWidth: 0.5)
            )
            .brightness(configuration.isPressed ? -0.06 : 0)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == PopupButtonStyle {
    static var popup: PopupButtonStyle { PopupButtonStyle() }
    static var popupProminent: PopupButtonStyle { PopupButtonStyle(prominent: true) }
    static var popupLarge: PopupButtonStyle { PopupButtonStyle(large: true) }
    static var popupLargeProminent: PopupButtonStyle { PopupButtonStyle(prominent: true, large: true) }
}

/// A white rounded group with a heading above and an optional note below, as in the Settings design.
struct SettingsGroup<Content: View>: View {
    let title: String
    var detail: String? = nil
    var footnote: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: Theme.body, weight: .semibold)).foregroundStyle(Theme.text2)
                if let detail { Text(detail).font(.system(size: Theme.body)).foregroundStyle(Theme.text3) }
            }
            .padding(.horizontal, 7)
            VStack(alignment: .leading, spacing: 0) { content }
                .background(Theme.group, in: RoundedRectangle(cornerRadius: Theme.groupRadius))
            if let footnote {
                Text(footnote)
                    .font(.system(size: Theme.small))
                    .foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 7)
                    .padding(.top, 2)
            }
        }
    }
}

/// One row inside a SettingsGroup: title and help text on the left, a control on the right.
struct SettingsRow<Trailing: View>: View {
    let title: String
    var help: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: Theme.body))
                if let help {
                    Text(help).font(.system(size: Theme.small)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 9)
    }
}
