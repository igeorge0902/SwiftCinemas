// NewsEventsListViewController.swift
// Type-filtered (banner flow) or full (all types) News Events list.

import UIKit

/// Lists events from the flow's single ordered list.
///
/// With a `filter` it shows only that `eventType`; without one it groups the full
/// list by present type. Rendering never starts a details request.
@MainActor
final class NewsEventsListViewController: UIViewController, NewsEventsScreen, UITableViewDataSource,
    UITableViewDelegate {
    // MARK: Lifecycle

    init(filter: NewsEventType?, showsMarkAll: Bool) {
        self.filter = filter
        self.showsMarkAll = showsMarkAll
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    let filter: NewsEventType?

    var onSelectEvent: ((Int) -> Void)?
    var onDelete: ((Int) -> Void)?
    var onMarkAllRead: (() -> Void)?
    var onRetry: (() -> Void)?
    var onClose: (() -> Void)?
    private let newsListLayout = NewsListLayout()

    override func viewDidLoad() {
        super.viewDidLoad()
        buildView()
        apply(state)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // This flow owns its navigation controller; both screens use the same
        // purchase-style header without inheriting the app's legacy dark bar.
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    func render(_ state: NewsEventsViewModel.State) {
        self.state = state
        guard isViewLoaded else { return }
        apply(state)
    }

    /// Disables "Mark all read" while its request is in flight.
    func setMarkingAll(_ marking: Bool) {
        isMarkingAll = marking
        header.actionButton.isEnabled = !marking && !state.unreadIDs.isEmpty
        header.actionButton.setTitle(marking ? "Marking…" : "Mark all read", for: .normal)
    }

    // MARK: UITableViewDataSource

    func numberOfSections(in _: UITableView) -> Int {
        sections.count
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].items.count
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard filter == nil else { return nil }
        let entry = sections[section]
        return "\(entry.type.display.displayTitle) (\(entry.items.count))"
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard let title = self.tableView(tableView, titleForHeaderInSection: section) else {
            return nil
        }
        let header = UITableViewHeaderFooterView(reuseIdentifier: nil)
        var content = UIListContentConfiguration.groupedHeader()
        content.text = title
        content.textProperties.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .monospacedSystemFont(ofSize: 13, weight: .semibold)
        )
        content.textProperties.color = .label
        content.textProperties.numberOfLines = 0
        header.contentConfiguration = content
        header.accessibilityTraits.insert(.header)
        return header
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellID, for: indexPath)
        let item = sections[indexPath.section].items[indexPath.row]
        let display = item.type.display

        var content = UIListContentConfiguration.subtitleCell()
        content.image = UIImage(systemName: display.symbolName)
        content.imageProperties.tintColor = .label
        content.imageProperties.preferredSymbolConfiguration = UIImage.SymbolConfiguration(
            pointSize: 19, weight: .medium
        )
        content.imageProperties.reservedLayoutSize = CGSize(width: 28, height: 28)
        content.text = item.summary.movie
        content.textProperties.font = .preferredFont(forTextStyle: item.isUnread ? .headline : .body)
        content.textProperties.numberOfLines = 0
        var lines = [item.isUnread ? "Unread · \(item.snapshotLine)" : item.snapshotLine]
        if let movieLine = item.movieDetailsLine(detailsStatus: state.detailsStatus) {
            lines.append(movieLine)
        }
        content.secondaryText = lines.joined(separator: "\n")
        content.textToSecondaryTextVerticalPadding = 6
        content.secondaryTextProperties.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .monospacedSystemFont(ofSize: 12, weight: .regular)
        )
        content.secondaryTextProperties.color = UIColor { traits in
            UIColor(white: traits.userInterfaceStyle == .dark ? 0.72 : 0.38, alpha: 1)
        }
        content.secondaryTextProperties.numberOfLines = 0
        if item.isUnread {
            let metadata = NSMutableAttributedString(string: lines.joined(separator: "\n"))
            metadata.addAttributes(
                [
                    .foregroundColor: UIColor.label,
                    .font: UIFontMetrics(forTextStyle: .caption1).scaledFont(
                        for: .systemFont(ofSize: 12, weight: .semibold)
                    ),
                ], range: NSRange(location: 0, length: "Unread".utf16.count)
            )
            content.secondaryAttributedText = metadata
        }
        content.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 14, leading: 14, bottom: 14, trailing: 12
        )
        cell.contentConfiguration = content

        var background = UIBackgroundConfiguration.listGroupedCell()
        background.backgroundColor =
            item.isUnread
                ? .tertiarySystemGroupedBackground
                : CinemaStyle.surface
        background.strokeColor = CinemaStyle.separator
        background.strokeWidth = 0.5
        cell.backgroundConfiguration = background
        cell.accessibilityIdentifier = "newsEvents.cell.\(item.id)"
        return cell
    }

    // MARK: UITableViewDelegate

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onSelectEvent?(sections[indexPath.section].items[indexPath.row].id)
    }

    func tableView(
        _: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let id = sections[indexPath.section].items[indexPath.row].id
        let delete = UIContextualAction(style: .destructive, title: "Delete") {
            [weak self] _, _, completion in
            // The row disappears only after the server confirms the delete.
            self?.onDelete?(id)
            completion(false)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }

    // MARK: Private

    private struct Section {
        let type: NewsEventType
        let items: [NewsEventsViewModel.Item]
    }

    private static let cellID = "NewsEventCell"

    private let showsMarkAll: Bool
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let statusBar = UIStackView()
    private let statusLabel = UILabel()
    private let retryButton = NewsEventsHeaderView.makeButton(title: "Retry")
    private let emptyLabel = UILabel()
    private lazy var header = NewsEventsHeaderView(
        title: filter?.display.displayTitle ?? "News events",
        actionTitle: showsMarkAll ? "Mark all read" : nil
    )
    private var state = NewsEventsViewModel.State()
    private var sections: [Section] = []
    private var isMarkingAll = false

    private func buildView() {
        // view.backgroundColor = .systemGroupedBackground
        view.accessibilityIdentifier = "newsEvents.list"
        view.backgroundColor = CinemaStyle.canvas
        tableView.backgroundColor = .clear

        title = filter?.display.displayTitle ?? "News events"
        header.backButton.addAction(
            UIAction { [weak self] _ in
                self?.onClose?()
            }, for: .touchUpInside
        )
        header.backButton.accessibilityLabel = "Back, close news events"
        header.backButton.accessibilityIdentifier = "newsEvents.list.close"
        header.actionButton.accessibilityIdentifier = "newsEvents.list.markAllRead"
        header.actionButton.isEnabled = false
        header.actionButton.addAction(
            UIAction { [weak self] _ in
                guard let self, !isMarkingAll, !state.unreadIDs.isEmpty else { return }
                onMarkAllRead?()
            }, for: .touchUpInside
        )

        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "newsEvents.list.status"
        retryButton.accessibilityIdentifier = "newsEvents.list.retry"
        retryButton.setContentHuggingPriority(.required, for: .horizontal)
        retryButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        retryButton.addAction(UIAction { [weak self] _ in self?.onRetry?() }, for: .touchUpInside)

        statusBar.axis = .horizontal
        statusBar.alignment = .center
        statusBar.spacing = 12
        statusBar.isLayoutMarginsRelativeArrangement = true
        statusBar.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 8, leading: 20, bottom: 4, trailing: 20
        )
        statusBar.addArrangedSubview(statusLabel)
        statusBar.addArrangedSubview(retryButton)
        statusBar.isHidden = true

        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellID)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = .clear
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 120
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = 44
        tableView.accessibilityIdentifier = "newsEvents.list.table"

        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.accessibilityIdentifier = "newsEvents.list.empty"

        let stack = UIStackView(arrangedSubviews: [header, statusBar, tableView])
        stack.axis = .vertical
        //  stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        newsListLayout.install(stack, in: view)
    }

    private func apply(_ state: NewsEventsViewModel.State) {
        if let filter {
            sections = [Section(type: filter, items: state.items(of: filter))]
        } else {
            sections = state.presentTypes.map { Section(type: $0, items: state.items(of: $0)) }
        }
        tableView.reloadData()

        let status = Self.statusText(for: state)
        statusLabel.text = status
        retryButton.isHidden = !Self.canRetry(state)
        statusBar.isHidden = status == nil

        let isEmpty = state.summaryStatus == .loaded && sections.allSatisfy(\.items.isEmpty)
        emptyLabel.text = filter == nil ? "No news events" : "No messages"
        tableView.backgroundView = isEmpty ? emptyLabel : nil
        header.actionButton.isEnabled = !isMarkingAll && !state.unreadIDs.isEmpty
    }

    private static func canRetry(_ state: NewsEventsViewModel.State) -> Bool {
        state.summaryStatus == .failed || state.detailsStatus == .failed
            || state.detailsStatus == .incomplete
    }

    private static func statusText(for state: NewsEventsViewModel.State) -> String? {
        switch state.summaryStatus {
        case .idle, .loading:
            return "Loading news events…"
        case .failed:
            return "News events could not be loaded."
        case .loaded:
            break
        }
        switch state.detailsStatus {
        case .loading:
            return "Loading movie details…"
        case .incomplete:
            return "Movie details were interrupted."
        case .failed:
            return "Movie details could not be loaded."
        case .idle, .complete:
            return nil
        }
    }
}

/// Shared only by the two News screens. Uses the purchases controls' black,
/// rounded treatment, with self-sizing layout rather than fixed text heights.
@MainActor
final class NewsEventsHeaderView: UIView {
    let backButton = NewsEventsHeaderView.makeButton(title: "Back")
    let actionButton: UIButton

    private let controls = UIStackView()
    private let spacer = UIView()
    private let hasAction: Bool

    init(title: String, actionTitle: String? = nil) {
        actionButton = NewsEventsHeaderView.makeButton(title: actionTitle ?? "")
        hasAction = actionTitle != nil
        super.init(frame: .zero)

        actionButton.isHidden = !hasAction
        controls.spacing = 10
        controls.addArrangedSubview(backButton)
        controls.addArrangedSubview(actionButton)
        controls.addArrangedSubview(spacer)
        backButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true
        if hasAction {
            backButton.widthAnchor.constraint(equalTo: actionButton.widthAnchor).isActive = true
        }

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .monospacedSystemFont(ofSize: 17, weight: .semibold)
        )
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityTraits.insert(.header)

        let stack = UIStackView(arrangedSubviews: [controls, titleLabel])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
        updateLayout()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateLayout()
    }

    static func makeButton(title: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.backgroundColor = .black
        button.setTitleColor(.white, for: .normal)
        button.setTitleColor(UIColor.white.withAlphaComponent(0.45), for: .disabled)
        button.tintColor = .white
        button.layer.cornerRadius = 14
        button.layer.cornerCurve = .continuous
        button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        button.titleLabel?.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 13, weight: .semibold)
        )
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.numberOfLines = 0
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        return button
    }

    private func updateLayout() {
        let isAccessibilitySize = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        controls.axis = isAccessibilitySize ? .vertical : .horizontal
        spacer.isHidden = hasAction || isAccessibilitySize
    }
}
