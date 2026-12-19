import UIKit

@MainActor
final class TrendingSheetView: UIView, UICollectionViewDataSource {
    var onHeightChange: ((CGFloat) -> Void)?
    var onRetry: (() -> Void)?
    var loadArtwork: (@MainActor (String) async throws -> Data)?
    private let handle = UIButton(type: .system)
    private let status = UIButton(type: .system)
    private let layout = TrendingLayout()
    private let sheetLayout = TrendingSheetLayout()
    // This is the only movie collection; cells are repositioned by TrendingLayout.
    private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private var movies: [HomeViewModel.TrendingMovie] = []
    // Hold incoming state until settling ends so movie identity/order cannot shift mid-morph.
    private var pendingState: HomeViewModel.State?
    private var link: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var animationStart: CGFloat = 0
    private var destination: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        CinemaStyle.applyCard(to: self)
        backgroundColor = CinemaStyle.trendingSurface
        handle.tintColor = CinemaStyle.trendingText
        handle.setTitle("Trending Movies · Expand", for: .normal)
        handle.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        handle.titleLabel?.adjustsFontForContentSizeCategory = true
        handle.titleLabel?.numberOfLines = 0
        // Target/action connects a UIKit button event to our @objc method below.
        handle.addTarget(self, action: #selector(toggle), for: .touchUpInside)
        let swipeUp = UISwipeGestureRecognizer(target: self, action: #selector(swiped(_:)))
        swipeUp.direction = .up
        swipeUp.cancelsTouchesInView = true
        handle.addGestureRecognizer(swipeUp)
        let swipeDown = UISwipeGestureRecognizer(target: self, action: #selector(swiped(_:)))
        swipeDown.direction = .down
        swipeDown.cancelsTouchesInView = true
        handle.addGestureRecognizer(swipeDown)
        handle.accessibilityHint = "Double-tap to expand or collapse trending movies"
        status.titleLabel?.numberOfLines = 0
        status.titleLabel?.font = .preferredFont(forTextStyle: .body)
        status.titleLabel?.adjustsFontForContentSizeCategory = true
        status.tintColor = CinemaStyle.trendingText
        status.addTarget(self, action: #selector(retry), for: .touchUpInside)
        // UIKit asks this view for cells; HomeVC only supplies the movie state.
        collection.dataSource = self
        collection.register(TrendingCard.self, forCellWithReuseIdentifier: "card")
        collection.backgroundColor = .clear
        collection.allowsSelection = false
        collection.bounces = false
        collection.contentInsetAdjustmentBehavior = .never
        let stack = UIStackView(arrangedSubviews: [handle, status, collection])
        addSubview(stack)
        sheetLayout.install(in: self, stack: stack, handle: handle, status: status)
        status.isHidden = true
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
            (sheet: TrendingSheetView, _: UITraitCollection) in
            sheet.beginMorph()
            sheet.finish(at: sheet.layout.progress >= 0.5 ? 1 : 0)
            sheet.collection.reloadData()
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("Create this view in code")
    }

    func render(_ state: HomeViewModel.State) {
        if layout.isMorphing {
            pendingState = state
            return
        }
        movies = state.trendingMovies
        let message =
            state.isLoadingTrending
                ? "Loading trending movies…"
                : state.trendingErrorMessage ?? (movies.isEmpty ? "No trending movies available" : nil)
        status.setTitle(message, for: .normal)
        status.isHidden = message == nil
        status.isEnabled = state.trendingErrorMessage != nil
        collection.isHidden = message != nil
        collection.reloadData()
        layout.invalidateLayout()
    }

    func updateAvailableHeight(_ value: CGFloat) {
        guard sheetLayout.isNewHeight(value) else { return }
        beginMorph()
        sheetLayout.setAvailableHeight(value)
        finish(at: layout.progress >= 0.5 ? 1 : 0)
    }

    private func beginMorph() {
        link?.invalidate()
        link = nil
        layout.beginMorph(in: collection)
    }

    private func apply(_ value: CGFloat) {
        layout.progress = min(1, max(0, value))
        onHeightChange?(sheetLayout.height(for: layout.progress))
        layout.invalidateLayout()
        for case let cell as TrendingCard in collection.visibleCells {
            cell.progress = layout.progress
        }
        layoutIfNeeded()
    }

    private func finish(at endpoint: CGFloat) {
        link?.invalidate()
        link = nil
        apply(endpoint)
        layout.finishMorph(in: collection, at: endpoint)
        handle.setTitle(
            endpoint == 0 ? "Trending Movies · Expand" : "Trending Movies · Collapse",
            for: .normal
        )
        handle.accessibilityValue = endpoint == 0 ? "Collapsed" : "Expanded"
        // Apply the newest deferred state only after the cards have reached an endpoint.
        if let state = pendingState {
            pendingState = nil
            render(state)
        }
    }

    private func settle(at endpoint: CGFloat) {
        if UIAccessibility.isReduceMotionEnabled {
            finish(at: endpoint)
            return
        }
        // A short swipe (or tap) triggers this timed automatic transition, not a release-snap.
        animationStart = layout.progress
        destination = endpoint
        startTime = CACurrentMediaTime()
        let displayLink = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link = displayLink
        displayLink.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ sender: CADisplayLink) {
        let t = CGFloat(min(1, max(0, (sender.timestamp - startTime) / 0.25)))
        // Smoothstep eases the automatic transition.
        apply(TrendingInterpolation.blend(animationStart, destination, t * t * (3 - 2 * t)))
        if t == 1 {
            finish(at: destination)
        }
    }

    @objc private func toggle() {
        beginMorph()
        settle(at: layout.progress < 0.5 ? 1 : 0)
    }

    @objc private func retry() {
        onRetry?()
    }

    @objc private func swiped(_ gesture: UISwipeGestureRecognizer) {
        let endpoint: CGFloat = gesture.direction == .up ? 1 : 0
        guard layout.isMorphing || layout.progress != endpoint else { return }
        beginMorph()
        settle(at: endpoint)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            finish(at: layout.progress >= 0.5 ? 1 : 0)
        }
    }

    func collectionView(_: UICollectionView, numberOfItemsInSection _: Int) -> Int {
        movies.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt path: IndexPath)
        -> UICollectionViewCell {
        let cell =
            collectionView.dequeueReusableCell(withReuseIdentifier: "card", for: path) as! TrendingCard
        cell.progress = layout.progress
        if let loadArtwork {
            cell.configure(movies[path.item], load: loadArtwork)
        }
        return cell
    }
}
