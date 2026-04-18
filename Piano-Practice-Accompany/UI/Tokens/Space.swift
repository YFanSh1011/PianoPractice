import CoreGraphics

/// Spacing scale (§1.3).
enum PPSpace {
    static let xs:  CGFloat = 4
    static let s:   CGFloat = 8
    static let m:   CGFloat = 12
    static let l:   CGFloat = 16
    static let xl:  CGFloat = 22
    static let xxl: CGFloat = 32
}

/// Corner radius scale (§1.3).
enum PPRadius {
    static let sm:   CGFloat = 8
    static let md:   CGFloat = 10
    static let lg:   CGFloat = 14
    static let xl:   CGFloat = 16
    static let pill: CGFloat = 999
}
