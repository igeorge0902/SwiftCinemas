// NewsEventsSummaryViewController.swift
// Compact News Events summary panel shown where the unread banner appeared.

import UIKit

/// Summary panel: one row per present type (Added / Updated / Deleted).
///
/// The whole panel (header, rows, padding and background) is capped at 25% of the
/// window height; it shrinks to its content when smaller and, when constrained,
/// keeps the header visible while only the type rows scroll.
@MainActor
final class NewsEventsSummaryViewController: UIViewController, NewsEventsScreen {
    // MARK: Lifecycle

    init(windowHeight: CGFloat) {
        initialWindowHeight = windowHeight
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    var onSelectType: ((NewsEventType) -> Void)?
    var onMarkAllRead: (() -> Void)?
    var onRetry: (() -> Void)?
    var onClose: (() -> Void)?

    /// Maximum height of the whole panel for a window height (852 → 213, 393 → 98.25).
    static func maxPanelHeight(windowHeight: CGFloat) -> CGFloat {
        windowHeight * 0.25
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        buildView()
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        updateHeightCap()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateHeightCap()
        view.layer.borderColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
    }

    override func viewWillTransition(
        to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator
    ) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: { [weak self] _ in
            self?.updateHeightCap()
            self?.view.superview?.layoutIfNeeded()
        })
    }

    func render(_ state: NewsEventsViewModel.State) {
        loadViewIfNeeded()
        let rows = state.presentTypes.map { type in
            let items = state.items(of: type)
            return RowModel(type: type, count: items.count, unread: items.filter(\.isUnread).count)
        }
        if rows != renderedRows {
            renderedRows = rows
            rebuildRows(rows)
        }
        statusLabel.text = Self.statusText(for: state)
        retryButton.isHidden = !Self.canRetry(state)
        hasUnread = !state.unreadIDs.isEmpty
        markAllButton.isEnabled = !isMarkingAll && hasUnread
        view.accessibilityValue = statusLabel.text
    }

    /// Disables "Mark all read" while its request is in flight.
    func setMarkingAll(_ marking: Bool) {
        isMarkingAll = marking
        markAllButton.isEnabled = !marking && hasUnread
    }

    // MARK: Private

    private struct RowModel: Equatable {
        let type: NewsEventType
        let count: Int
        let unread: Int
    }

    private let initialWindowHeight: CGFloat
    private let titleLabel = UILabel()
    private let statusLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private let markAllButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)
    private let scrollView = UIScrollView()
    private let rowsStack = UIStackView()
    private var heightCap: NSLayoutConstraint?
    private var renderedRows: [RowModel] = []
    private var isMarkingAll = false
    private var hasUnread = false

    private func buildView() {
        view.accessibilityIdentifier = "newsEvents.summaryPanel"
        view.backgroundColor = .secondarySystemGroupedBackground
        view.layer.cornerRadius = 16
        view.layer.cornerCurve = .continuous
        view.layer.borderWidth = 1
        view.layer.borderColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.14
        view.layer.shadowRadius = 14
        view.layer.shadowOffset = CGSize(width: 0, height: 5)

        titleLabel.text = "News events"
        titleLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .monospacedSystemFont(ofSize: 15, weight: .semibold)
        )
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityIdentifier = "newsEvents.title"
        titleLabel.accessibilityTraits.insert(.header)

        statusLabel.font = .preferredFont(forTextStyle: .caption1)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = .secondaryLabel
        statusLabel.accessibilityIdentifier = "newsEvents.status"

        let labels = UIStackView(arrangedSubviews: [titleLabel, statusLabel])
        labels.axis = .vertical
        labels.spacing = 1
        labels.alignment = .leading

        retryButton.setTitle("Retry", for: .normal)
        retryButton.tintColor = .label
        retryButton.isHidden = true
        retryButton.accessibilityIdentifier = "newsEvents.retry"
        retryButton.addAction(UIAction { [weak self] _ in self?.onRetry?() }, for: .touchUpInside)

        markAllButton.setTitle("Mark all read", for: .normal)
        markAllButton.tintColor = .label
        markAllButton.isEnabled = false
        markAllButton.accessibilityIdentifier = "newsEvents.markAllRead"
        markAllButton.addAction(
            UIAction { [weak self] _ in self?.onMarkAllRead?() }, for: .touchUpInside
        )

        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeButton.setPreferredSymbolConfiguration(
            UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold), forImageIn: .normal
        )
        closeButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        closeButton.tintColor = .secondaryLabel
        closeButton.accessibilityLabel = "Close news events"
        closeButton.accessibilityIdentifier = "newsEvents.close"
        closeButton.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)

        let headerViews: [UIView] = [titleLabel, statusLabel, retryButton, markAllButton, closeButton]
        for subview in headerViews {
            subview.setContentCompressionResistancePriority(UILayoutPriority(999), for: .vertical)
        }
        labels.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for button in [retryButton, markAllButton, closeButton] {
            button.setContentHuggingPriority(.required, for: .horizontal)
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
        }

        let header = UIStackView(arrangedSubviews: [labels, retryButton, markAllButton, closeButton])
        header.axis = .horizontal
        header.alignment = .center
        header.spacing = 10
        header.translatesAutoresizingMaskIntoConstraints = false

        rowsStack.axis = .vertical
        rowsStack.spacing = 4
        rowsStack.translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = false
        scrollView.showsVerticalScrollIndicator = true
        scrollView.accessibilityIdentifier = "newsEvents.summaryRows"
        scrollView.addSubview(rowsStack)

        view.addSubview(header)
        view.addSubview(scrollView)

        // Rows prefer their full height but yield to the required panel cap.
        let fitRows = scrollView.heightAnchor.constraint(equalTo: rowsStack.heightAnchor)
        fitRows.priority = UILayoutPriority(749)
        let cap = view.heightAnchor.constraint(
            lessThanOrEqualToConstant: Self.maxPanelHeight(windowHeight: initialWindowHeight)
        )
        heightCap = cap

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 6),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8),
            scrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 0),

            rowsStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            rowsStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            rowsStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            rowsStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            rowsStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            fitRows,
            cap,
        ])
    }

    /// Recomputes the 25% cap from the window currently showing the menu.
    private func updateHeightCap() {
        guard let heightCap else { return }
        let windowHeight = view.window?.bounds.height ?? initialWindowHeight
        let maximum = Self.maxPanelHeight(windowHeight: windowHeight)
        if heightCap.constant != maximum {
            heightCap.constant = maximum
        }
    }

    private func rebuildRows(_ rows: [RowModel]) {
        for arranged in rowsStack.arrangedSubviews {
            rowsStack.removeArrangedSubview(arranged)
            arranged.removeFromSuperview()
        }
        for row in rows {
            rowsStack.addArrangedSubview(makeRow(row))
        }
    }

    private func makeRow(_ row: RowModel) -> UIButton {
        let display = row.type.display
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: display.symbolName)?
            .withTintColor(display.tintColor, renderingMode: .alwaysOriginal)
        config.imagePlacement = .leading
        config.imagePadding = 10
        config.title = "\(display.displayTitle) (\(row.count))"
        config.subtitle = row.unread > 0 ? "\(row.unread) unread" : "All read"
        config.titleAlignment = .leading
        config.baseForegroundColor = .label
        config.background.backgroundColor = .tertiarySystemFill
        config.background.cornerRadius = 10
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var attributes = incoming
            attributes.font = UIFont.preferredFont(forTextStyle: .subheadline)
            return attributes
        }
        config.subtitleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
            incoming in
            var attributes = incoming
            attributes.font = UIFont.preferredFont(forTextStyle: .caption1)
            attributes.foregroundColor = row.unread > 0 ? UIColor.label : .secondaryLabel
            return attributes
        }
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
        let button = UIButton(configuration: config)
        button.contentHorizontalAlignment = .leading
        button.accessibilityIdentifier = "newsEvents.typeRow.\(row.type.rawValue)"
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        let type = row.type
        button.addAction(UIAction { [weak self] _ in self?.onSelectType?(type) }, for: .touchUpInside)
        return button
    }

    private static func canRetry(_ state: NewsEventsViewModel.State) -> Bool {
        state.summaryStatus == .failed || state.detailsStatus == .failed
            || state.detailsStatus == .incomplete
    }

    private static func statusText(for state: NewsEventsViewModel.State) -> String {
        switch state.summaryStatus {
        case .idle, .loading:
            return "Loading…"
        case .failed:
            return "News events could not be loaded."
        case .loaded:
            break
        }
        guard !state.items.isEmpty else { return "No news events" }
        let unread = state.unreadIDs.count
        let counts = "\(state.items.count) events · \(unread) unread"
        switch state.detailsStatus {
        case .idle, .complete:
            return counts
        case .loading:
            return "\(counts) · loading details…"
        case .incomplete:
            return "\(counts) · details interrupted"
        case .failed:
            return "\(counts) · details failed"
        }
    }
}
