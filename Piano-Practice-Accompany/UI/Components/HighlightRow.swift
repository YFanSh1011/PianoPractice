import SwiftUI

/// Icon + bold title + muted subtitle row (§2.13). Used for session
/// "Highlights" lists on the summary / review surfaces.
struct HighlightRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var tint: Color = .ppAccent
    var tintWash: Color = .ppAccentWash

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(tintWash)
                .clipShape(RoundedRectangle(cornerRadius: PPRadius.sm, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PPFont.bodyStrong)
                    .foregroundStyle(Color.ppInk)
                Text(subtitle)
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            }
            Spacer()
        }
    }
}
