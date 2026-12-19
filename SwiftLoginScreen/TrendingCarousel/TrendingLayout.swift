import UIKit

@MainActor
final class TrendingLayout: UICollectionViewLayout {
    // This one collection has two scroll geometries; progress morphs each card between them.
    var progress: CGFloat = 0
    var isMorphing = false
    var carouselOffset: CGFloat = 0
    var listOffset: CGFloat = 0
    var rowHeight: CGFloat {
        max(112, UIFont.preferredFont(forTextStyle: .body).lineHeight * 3 + 24)
    }

    private var count: Int {
        collectionView?.numberOfItems(inSection: 0) ?? 0
    }

    override var collectionViewContentSize: CGSize {
        guard let view = collectionView else { return .zero }
        // During the transition, freeze the viewport size. At rest, expose the active scroll axis.
        if isMorphing {
            return view.bounds.size
        }
        return progress == 0
            ? CGSize(
                width: max(view.bounds.width, CGFloat(count) * 156 + 12),
                height: view.bounds.height
            )
            : CGSize(
                width: view.bounds.width,
                height: max(view.bounds.height, CGFloat(count) * (rowHeight + 12))
            )
    }

    override func layoutAttributesForItem(at path: IndexPath) -> UICollectionViewLayoutAttributes? {
        guard let view = collectionView, path.section == 0, path.item < count else { return nil }
        var a = CGRect(x: 12 + CGFloat(path.item) * 156, y: 0, width: 144, height: view.bounds.height)
        var b = CGRect(
            x: 12, y: CGFloat(path.item) * (rowHeight + 12), width: max(0, view.bounds.width - 24),
            height: rowHeight
        )
        if isMorphing {
            a.origin.x -= carouselOffset
            b.origin.y -= listOffset
        }
        let result = UICollectionViewLayoutAttributes(forCellWith: path)
        result.frame = CGRect(
            x: TrendingInterpolation.blend(a.minX, b.minX, progress),
            y: TrendingInterpolation.blend(a.minY, b.minY, progress),
            width: TrendingInterpolation.blend(a.width, b.width, progress),
            height: TrendingInterpolation.blend(a.height, b.height, progress)
        )
        return result
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        (0 ..< count).compactMap { item in
            let attributes = layoutAttributesForItem(at: IndexPath(item: item, section: 0))
            return attributes?.frame.intersects(rect) == true ? attributes : nil
        }
    }

    override func shouldInvalidateLayout(forBoundsChange _: CGRect) -> Bool {
        true
    }

    func beginMorph(in collection: UICollectionView) {
        guard !isMorphing else { return }
        // Save the active scroll offset before switching to the temporary morph coordinate space.
        if progress == 0 {
            carouselOffset = collection.contentOffset.x
        } else {
            listOffset = collection.contentOffset.y
        }
        collection.isScrollEnabled = false
        isMorphing = true
        invalidateLayout()
        collection.setContentOffset(.zero, animated: false)
        collection.layoutIfNeeded()
    }

    func finishMorph(in collection: UICollectionView, at endpoint: CGFloat) {
        isMorphing = false
        invalidateLayout()
        collection.layoutIfNeeded()
        let size = collectionViewContentSize
        // Restore the old axis and clamp its offset in case content or bounds changed mid-transition.
        let x = min(carouselOffset, max(0, size.width - collection.bounds.width))
        let y = min(listOffset, max(0, size.height - collection.bounds.height))
        collection.setContentOffset(
            endpoint == 0
                ? CGPoint(x: x, y: 0)
                : CGPoint(x: 0, y: y), animated: false
        )
        collection.isScrollEnabled = true
    }
}
