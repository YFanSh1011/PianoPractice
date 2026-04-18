import SwiftUI

/// Paper-surface container (§2.8). Three variants: default, subtle
/// (slightly off-paper), tight (smaller padding).
enum CardVariant {
    case `default`
    case subtle
    case tight
}

struct Card<Content: View>: View {
    let variant: CardVariant
    @ViewBuilder let content: Content

    init(_ variant: CardVariant = .default, @ViewBuilder content: () -> Content) {
        self.variant = variant
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, horizontalPad)
            .padding(.vertical, verticalPad)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous)
                    .strokeBorder(Color.ppLine, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous))
    }

    private var background: Color {
        switch variant {
        case .default: return .ppPaper
        case .subtle:  return Color(ppHex: 0xFAFBFC)
        case .tight:   return .ppPaper
        }
    }

    private var horizontalPad: CGFloat {
        switch variant {
        case .default, .subtle: return PPSpace.l
        case .tight:            return 14
        }
    }

    private var verticalPad: CGFloat {
        switch variant {
        case .default, .subtle: return 14
        case .tight:            return PPSpace.m
        }
    }
}
