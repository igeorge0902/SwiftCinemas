import UIKit

@MainActor
final class TrendingCardLayout {
    func update(in contentView: UIView, poster: UIImageView, title: UILabel, progress: CGFloat) {
        let w = contentView.bounds.width
        let h = contentView.bounds.height
        // Measure the current text first so longer movie names receive enough height.
        let textHeight = title.sizeThatFits(
            CGSize(width: max(1, w - 24), height: .greatestFiniteMagnitude)
        ).height
        let imageHeight = max(0, h - textHeight - 24)
        let startImage = CGRect(x: 12, y: 12, width: max(0, w - 24), height: imageHeight)
        let endImage = CGRect(x: 12, y: 12, width: 64, height: max(0, h - 24))
        let startTitle = CGRect(x: 12, y: imageHeight + 20, width: max(0, w - 24), height: textHeight)
        let endTitle = CGRect(x: 88, y: 12, width: max(0, w - 100), height: max(0, h - 24))

        func frame(_ a: CGRect, _ b: CGRect) -> CGRect {
            CGRect(
                x: TrendingInterpolation.blend(a.minX, b.minX, progress),
                y: TrendingInterpolation.blend(a.minY, b.minY, progress),
                width: TrendingInterpolation.blend(a.width, b.width, progress),
                height: TrendingInterpolation.blend(a.height, b.height, progress)
            )
        }

        poster.frame = frame(startImage, endImage)
        title.frame = frame(startTitle, endTitle)
    }
}
