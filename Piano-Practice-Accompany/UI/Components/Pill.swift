import SwiftUI

/// Small capsule tag (§2.2). Four variants: default, live session, REC
/// recording, module-colored.
enum PillStyle {
    case `default`
    case live      // live session — accent wash + pulsing dot
    case rec       // recording — red wash + pulsing dot
    case module(ModuleKind)
}

struct Pill: View {
    let text: String
    let style: PillStyle
    var icon: String?

    init(_ text: String, style: PillStyle = .default, icon: String? = nil) {
        self.text = text
        self.style = style
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 6) {
            if case .live = style {
                pulseDot(color: .ppAccent)
            } else if case .rec = style {
                pulseDot(color: Color(ppHex: 0xB32B2B))
            } else if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(foreground)
            }
            Text(text)
                .font(PPFont.ui(12, weight: .medium))
                .foregroundStyle(foreground)
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(background)
        .overlay(
            Capsule().strokeBorder(border, lineWidth: 1)
        )
        .clipShape(Capsule())
    }

    private func pulseDot(color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
            .modifier(PulseModifier())
    }

    // MARK: - Style mapping

    private var background: Color {
        switch style {
        case .default:          return .ppPaper
        case .live:             return .ppAccentWash
        case .rec:              return Color(ppHex: 0xFFF0EF)
        case .module(let kind): return kind.ppWash
        }
    }

    private var border: Color {
        switch style {
        case .default:          return .ppLine
        case .live:             return .ppAccentLine
        case .rec:              return Color(ppHex: 0xF2C6C4)
        case .module(let kind): return kind.ppColor.opacity(0.35)
        }
    }

    private var foreground: Color {
        switch style {
        case .default:          return .ppInk2
        case .live:             return .ppAccent
        case .rec:              return Color(ppHex: 0xB32B2B)
        case .module(let kind): return kind.ppColor.opacity(0.85)
        }
    }
}

/// 1.4-second gentle pulse to draw the eye without being distracting.
private struct PulseModifier: ViewModifier {
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0.55)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                    on = true
                }
            }
    }
}
