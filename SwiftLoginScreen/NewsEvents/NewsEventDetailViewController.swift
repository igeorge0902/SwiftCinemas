// NewsEventDetailViewController.swift
// Single News Event: stored snapshot plus current movie details when present.

import UIKit

/// Shows one event from the flow's list. The snapshot renders immediately; for
/// `created`/`updated` the current movie details appear once merged. `deleted`
/// events never wait for a movie lookup.
@MainActor
final class NewsEventDetailViewController: UIViewController, NewsEventsScreen {
    // MARK: Lifecycle

    init(item: NewsEventsViewModel.Item, detailsStatus: NewsEventsViewModel.DetailsStatus) {
        self.item = item
        self.detailsStatus = detailsStatus
        eventId = item.id
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    let eventId: Int

    /// Confirmed delete request for ``eventId``.
    var onDelete: ((Int) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        buildView()
        update()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    func render(_ state: NewsEventsViewModel.State) {
        // Keep the last snapshot when the item leaves the list (deleted or flow closed).
        if let current = state.item(id: eventId) {
            item = current
        }
        detailsStatus = state.detailsStatus
        guard isViewLoaded else { return }
        update()
    }

    /// Disables the delete button while its request is in flight.
    func setDeleting(_ deleting: Bool) {
        isDeleting = deleting
        deleteButton.isEnabled = !deleting
        deleteButton.setTitle(deleting ? "Deleting…" : "Delete message", for: .normal)
    }

    // MARK: Private

    private var item: NewsEventsViewModel.Item
    private var detailsStatus: NewsEventsViewModel.DetailsStatus
    private var isDeleting = false

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let typeIcon = UIImageView()
    private let typeLabel = UILabel()
    private let movieLabel = UILabel()
    private let venueLabel = UILabel()
    private let dateLabel = UILabel()
    private let createdLabel = UILabel()
    private let readLabel = UILabel()
    private let movieDetailsHeader = UILabel()
    private let movieDetailsLabel = UILabel()
    private let deleteButton = NewsEventsHeaderView.makeButton(title: "Delete message")
    private lazy var header = NewsEventsHeaderView(title: item.type.display.displayTitle)

    private func buildView() {
        view.backgroundColor = .systemGroupedBackground
        view.accessibilityIdentifier = "newsEvents.detail"

        header.backButton.accessibilityIdentifier = "newsEvents.detail.back"
        header.backButton.addAction(
            UIAction { [weak self] _ in
                self?.navigationController?.popViewController(animated: true)
            }, for: .touchUpInside
        )
        header.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)

        typeIcon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(
            pointSize: 19, weight: .medium
        )
        typeIcon.adjustsImageSizeForAccessibilityContentSizeCategory = true
        typeIcon.isAccessibilityElement = false
        typeIcon.setContentHuggingPriority(.required, for: .horizontal)
        typeLabel.font = .preferredFont(forTextStyle: .headline)
        typeLabel.adjustsFontForContentSizeCategory = true
        typeLabel.numberOfLines = 0
        let badge = UIStackView(arrangedSubviews: [typeIcon, typeLabel])
        badge.axis = .horizontal
        badge.spacing = 8
        badge.alignment = .center

        movieLabel.font = UIFontMetrics(forTextStyle: .title2).scaledFont(
            for: .monospacedSystemFont(ofSize: 22, weight: .semibold)
        )
        movieLabel.adjustsFontForContentSizeCategory = true
        movieLabel.numberOfLines = 0
        movieLabel.accessibilityIdentifier = "newsEvents.detail.movie"

        for label in [venueLabel, dateLabel, createdLabel, readLabel] {
            label.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
                for: .monospacedSystemFont(ofSize: 13, weight: .regular)
            )
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .secondaryLabel
            label.numberOfLines = 0
        }
        readLabel.accessibilityIdentifier = "newsEvents.detail.readStatus"

        movieDetailsHeader.text = "Current movie details"
        movieDetailsHeader.font = .preferredFont(forTextStyle: .headline)
        movieDetailsHeader.adjustsFontForContentSizeCategory = true
        movieDetailsHeader.numberOfLines = 0
        movieDetailsHeader.accessibilityTraits.insert(.header)
        movieDetailsLabel.font = .preferredFont(forTextStyle: .body)
        movieDetailsLabel.adjustsFontForContentSizeCategory = true
        movieDetailsLabel.numberOfLines = 0
        movieDetailsLabel.accessibilityIdentifier = "newsEvents.detail.movieDetails"

        deleteButton.setImage(UIImage(systemName: "trash"), for: .normal)
        deleteButton.imageEdgeInsets = UIEdgeInsets(top: 0, left: -4, bottom: 0, right: 4)
        deleteButton.accessibilityIdentifier = "newsEvents.detail.delete"
        deleteButton.addAction(UIAction { [weak self] _ in self?.confirmDelete() }, for: .touchUpInside)

        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        let arranged: [UIView] = [
            badge, movieLabel, venueLabel, dateLabel, createdLabel, readLabel,
            movieDetailsHeader, movieDetailsLabel, deleteButton,
        ]
        for subview in arranged {
            stack.addArrangedSubview(subview)
        }
        stack.setCustomSpacing(20, after: readLabel)
        stack.setCustomSpacing(28, after: movieDetailsLabel)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.addSubview(stack)
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20
            ),
            stack.trailingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20
            ),
            stack.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20
            ),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),
            deleteButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
        ])
    }

    private func update() {
        let display = item.type.display
        title = display.displayTitle
        typeIcon.image = UIImage(systemName: display.symbolName)
        typeIcon.tintColor = .label
        typeLabel.text = display.displayTitle
        typeLabel.textColor = .label

        let summary = item.summary
        movieLabel.text = summary.movie
        venueLabel.text = "Venue: \(summary.venue)"
        dateLabel.text = "Screening: \(summary.date)"
        createdLabel.text = "Event created: \(summary.eventCreatedAt)"
        readLabel.text = item.isUnread ? "Unread" : "Read"

        // `deleted` shows its snapshot only and never waits for movie lookup.
        let showsMovieDetails = item.type != .deleted
        movieDetailsHeader.isHidden = !showsMovieDetails
        movieDetailsLabel.isHidden = !showsMovieDetails
        if showsMovieDetails {
            movieDetailsLabel.text = movieDetailsText()
        }
        deleteButton.isEnabled = !isDeleting
    }

    private func movieDetailsText() -> String {
        guard let detail = item.detail else {
            return item.movieDetailsLine(detailsStatus: detailsStatus) ?? ""
        }
        guard let movie = detail.movieDetails else { return "Movie details unavailable" }
        var parts = [movie.title]
        if let category = movie.category, !category.isEmpty {
            parts.append("Category: \(category)")
        }
        if let description = movie.description, !description.isEmpty {
            parts.append(description)
        }
        if let imdbUrl = movie.imdbUrl, !imdbUrl.isEmpty {
            parts.append("IMDb: \(imdbUrl)")
        }
        return parts.joined(separator: "\n\n")
    }

    private func confirmDelete() {
        guard !isDeleting else { return }
        let alert = UIAlertController(
            title: "Delete message?",
            message: "This removes the message from your news events.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(
            UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
                guard let self else { return }
                onDelete?(eventId)
            }
        )
        present(alert, animated: true)
    }
}
