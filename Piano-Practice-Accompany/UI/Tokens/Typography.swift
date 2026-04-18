import SwiftUI

/// Type scale for the hi-fi design. The spec calls for Inter / Fraunces /
/// JetBrains Mono, but those aren't bundled — fall back to their
/// system counterparts (SF Pro / New York / SF Mono) which give the same
/// rhythm without needing font assets shipped with the app.
enum PPFont {
    /// Fraunces-equivalent (serif). Titles, piece names, hero headers.
    static func display(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    /// Inter-equivalent (sans). Default UI body, labels, buttons.
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    /// JetBrains-Mono-equivalent. Numerals, tempos, timestamps, durations,
    /// bar numbers — anything where tabular alignment matters.
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }

    // MARK: - Named sizes (§1.2 of the handoff README)

    static var hero: Font          { display(38, weight: .medium) }
    static var title: Font         { display(22, weight: .medium) }
    static var subtitle: Font      { display(18, weight: .medium) }

    static var body: Font          { ui(14, weight: .regular) }
    static var bodyStrong: Font    { ui(14, weight: .semibold) }
    static var small: Font         { ui(12.5, weight: .regular) }
    static var caption: Font       { ui(11, weight: .medium) }

    static var numXL: Font         { mono(64, weight: .semibold) }
    static var numLG: Font         { mono(28, weight: .semibold) }
    static var numMD: Font         { mono(20, weight: .semibold) }
    static var numSM: Font         { mono(13, weight: .medium) }
    static var barLabel: Font      { mono(10.5, weight: .regular) }
}

extension View {
    /// The all-caps "section label" styling used throughout the hi-fi.
    /// Inter 11 / weight 500 / tracking 0.16em / color `ppTert`.
    func ppSectionLabel() -> some View {
        self.font(PPFont.caption)
            .tracking(1.6)
            .textCase(.uppercase)
            .foregroundStyle(Color.ppTert)
    }
}
