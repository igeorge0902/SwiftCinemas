import CoreGraphics

/// Interpolate between two measured layouts; 0 means carousel, 1 means list.
enum TrendingInterpolation {
    /// Shared scalar interpolation keeps the card, collection and sheet in sync.
    static func blend(_ a: CGFloat, _ b: CGFloat, _ p: CGFloat) -> CGFloat {
        a + (b - a) * p
    }
}
