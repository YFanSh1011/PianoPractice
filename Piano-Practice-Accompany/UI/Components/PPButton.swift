import SwiftUI

/// Hi-fi button styles (§2.1). Five named styles, three sizes.
enum PPButtonStyle {
    case `default`, primary, accent, ghost, danger
}

enum PPButtonSize {
    case sm, md, lg

    var height: CGFloat {
        switch self {
        case .sm: return 28
        case .md: return 34
        case .lg: return 44
        }
    }

    var hPadding: CGFloat {
        switch self {
        case .sm: return 10
        case .md: return 14
        case .lg: return 18
        }
    }

    var radius: CGFloat {
        switch self {
        case .sm: return 8
        case .md: return 10
        case .lg: return 12
        }
    }

    var font: Font {
        switch self {
        case .sm: return PPFont.ui(12.5, weight: .medium)
        case .md: return PPFont.ui(13.5, weight: .medium)
        case .lg: return PPFont.ui(15, weight: .semibold)
        }
    }
}

struct PPButton<Label: View>: View {
    let style: PPButtonStyle
    let size: PPButtonSize
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @Environment(\.isEnabled) private var isEnabled

    init(_ style: PPButtonStyle = .default,
         size: PPButtonSize = .md,
         action: @escaping () -> Void,
         @ViewBuilder label: @escaping () -> Label) {
        self.style = style
        self.size = size
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(action: action) {
            label()
                .font(size.font)
                .foregroundStyle(foreground)
                .padding(.horizontal, size.hPadding)
                .frame(height: size.height)
                .background(background)
                .overlay(
                    RoundedRectangle(cornerRadius: size.radius, style: .continuous)
                        .strokeBorder(borderColor, style: borderStyle)
                )
                .clipShape(RoundedRectangle(cornerRadius: size.radius, style: .continuous))
                .contentShape(Rectangle())
                .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Style mapping

    private var background: Color {
        switch style {
        case .default: return .ppPaper
        case .primary: return .ppInk
        case .accent:  return .ppAccent
        case .ghost:   return .clear
        case .danger:  return .clear
        }
    }

    private var foreground: Color {
        switch style {
        case .default: return .ppInk2
        case .primary: return .white
        case .accent:  return .white
        case .ghost:   return .ppInk2
        case .danger:  return .ppRough
        }
    }

    private var borderColor: Color {
        switch style {
        case .default: return .ppLine
        case .primary: return .ppInk
        case .accent:  return .ppAccent
        case .ghost:   return .ppLine
        case .danger:  return .ppRough.opacity(0.35)
        }
    }

    private var borderStyle: StrokeStyle {
        switch style {
        case .ghost: return StrokeStyle(lineWidth: 1, dash: [4, 3])
        default:     return StrokeStyle(lineWidth: 1)
        }
    }
}

// Convenience: text-only label.
extension PPButton where Label == Text {
    init(_ title: String,
         style: PPButtonStyle = .default,
         size: PPButtonSize = .md,
         action: @escaping () -> Void) {
        self.init(style, size: size, action: action) { Text(title) }
    }
}
