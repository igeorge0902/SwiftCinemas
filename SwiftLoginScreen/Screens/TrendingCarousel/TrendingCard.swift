import UIKit

@MainActor
final class TrendingCard: UICollectionViewCell {
    let poster = UIImageView()
    private let title = UILabel()
    /// The cell owns its in-flight request because it may be reused before it finishes.
    private var request: Task<Void, Never>?
    // A new token distinguishes this movie from an older request on the same reused cell.
    private var requestID = UUID()
    private let cardLayout = TrendingCardLayout()
    var progress: CGFloat = 0 {
        didSet { setNeedsLayout() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .clear
        poster.contentMode = .scaleAspectFill
        poster.clipsToBounds = true
        poster.layer.cornerRadius = 12
        title.font = .preferredFont(forTextStyle: .body)
        title.adjustsFontForContentSizeCategory = true
        title.textColor = CinemaStyle.trendingText
        title.numberOfLines = 0
        contentView.addSubview(poster)
        contentView.addSubview(title)
        isAccessibilityElement = true
        accessibilityTraits = .staticText
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("Create this cell in code")
    }

    func configure(
        _ movie: HomeViewModel.TrendingMovie, load: @escaping @MainActor (String) async throws -> Data
    ) {
        // Cancel prior work and invalidate its token before showing the new movie.
        request?.cancel()
        requestID = UUID()
        let token = requestID
        title.text = movie.name
        accessibilityLabel = movie.name
        poster.image = UIImage(systemName: "film")
        request = Task { @MainActor [weak self] in
            do {
                let data = try await load(movie.largePicture)
                // Cancellation alone is not enough: a response may already have arrived.
                guard !Task.isCancelled, let self, requestID == token else { return }
                guard let image = UIImage(data: data) else {
                    NSLog("Trending artwork could not be decoded for movie %d", movie.movieId)
                    return
                }
                poster.image = image
            } catch {
                // Keep the placeholder on failure; do not make a failed image hide the movie.
                guard !Task.isCancelled else { return }
                NSLog("Trending artwork failed: %@", error.localizedDescription)
            }
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        // A cell leaving the viewport must not keep work or artwork from its previous movie.
        request?.cancel()
        requestID = UUID()
        poster.image = nil
        title.text = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        cardLayout.update(in: contentView, poster: poster, title: title, progress: progress)
    }
}
