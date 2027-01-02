import CoreGraphics

/// The keys on an iPad: five rows, the digits on top. Measurements come from a screenshot of Apple's own on the 13-inch iPad lying down
/// (letters 84 x 79, digits 59 high, 10.6 and 9.3 between them); smaller iPads get the same in their own proportion.
struct PadShape: Equatable {
    static let units: CGFloat = 14.5, side: CGFloat = 5
    let width, key, digits, gapX, gapY: CGFloat
    init(width w: CGFloat, screen s: CGSize) {
        let short = min(s.width, s.height), long = max(s.width, s.height), tall = w > (short + long) / 2 ? short : long
        width = w; key = max(50, min(54 + (w - 834) * 0.0461, tall * 0.077)).rounded(); digits = (key * 0.75).rounded(); gapX = max(6, w * 0.0077); gapY = (key * 0.118).rounded()
    }
    /// One letter and the gap after it.
    var unit: CGFloat { (width - 2 * PadShape.side + gapX) / PadShape.units }
    var keys: CGFloat { digits + 4 * (key + gapY) + 6 }
    /// Rows from the top, 0 being the digits.
    func y(_ r: Int) -> CGFloat { r == 0 ? 0 : digits + gapY + CGFloat(r - 1) * (key + gapY) }
    func height(_ r: Int) -> CGFloat { r == 0 ? digits : key }
}
