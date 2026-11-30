// NewsEventsListViewController.swift
// Type-filtered (banner flow) or full (all types) News Events list.

import UIKit

/// Lists events from the flow's single ordered list.
///
/// With a `filter` it shows only that `eventType`; without one it groups the full
/// list by present type. Rendering never starts a details request.
@MainActor
final class NewsEventsListViewController: UIViewController, NewsEventsScreen, UITableViewDataSource,
    UITableViewDelegate
{
    // MARK: Lifecycle

    init(filter: NewsEventType?, showsMarkAll: Bool) {
        self.filter = filter
        self.showsMarkAll = showsMarkAll
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    let filter: NewsEventType?

    var onSelectEvent: ((Int) -> Void)?
    var onDelete: ((Int) -> Void)?
    var onMarkAllRead: (() -> Void)?
    var onRetry: (() -> Void)?
    var onClose: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        buildView()
        apply(state)
    }

    func render(_ state: NewsEventsViewModel.State) {
        self.state = state
        guard isViewLoaded else { return }
        apply(state)
    }

    /// Disables "Mark all read" while its request is in flight.
    func setMarkingAll(_ marking: Bool) {
        isMarkingAll = marking
        markAllItem?.isEnabled = !marking && !state.unreadIDs.isEmpty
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

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellID, for: indexPath)
        let item = sections[indexPath.section].items[indexPath.row]
        let display = item.type.display

        var content = UIListContentConfiguration.subtitleCell()
        content.image = UIImage(systemName: display.symbolName)
        content.imageProperties.tintColor = display.tintColor
        content.text = item.summary.movie
        content.textProperties.font = .preferredFont(forTextStyle: item.isUnread ? .headline : .body)
        var lines = [item.isUnread ? "Unread · \(item.snapshotLine)" : item.snapshotLine]
        if let movieLine = item.movieDetailsLine(detailsStatus: state.detailsStatus) {
            lines.append(movieLine)
        }
        content.secondaryText = lines.joined(separator: "\n")
        content.secondaryTextProperties.color = .secondaryLabel
        content.secondaryTextProperties.numberOfLines = 0
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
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
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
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
    private let retryButton = UIButton(type: .system)
    private let emptyLabel = UILabel()
    private var markAllItem: UIBarButtonItem?
    private var state = NewsEventsViewModel.State()
    private var sections: [Section] = []
    private var isMarkingAll = false

    private func buildView() {
        view.backgroundColor = .systemGroupedBackground
        view.accessibilityIdentifier = "newsEvents.list"
        title = filter?.display.displayTitle ?? "News events"

        let close = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
            self?.onClose?()
        })
        close.accessibilityIdentifier = "newsEvents.list.close"
        navigationItem.leftBarButtonItem = close
        if showsMarkAll {
            let markAll = UIBarButtonItem(title: "Mark all read", primaryAction: UIAction { [weak self] _ in
                self?.onMarkAllRead?()
            })
            markAll.accessibilityIdentifier = "newsEvents.list.markAllRead"
            markAll.isEnabled = false
            navigationItem.rightBarButtonItem = markAll
            markAllItem = markAll
        }

        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "newsEvents.list.status"
        retryButton.setTitle("Retry", for: .normal)
        retryButton.accessibilityIdentifier = "newsEvents.list.retry"
        retryButton.setContentHuggingPriority(.required, for: .horizontal)
        retryButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        retryButton.addAction(UIAction { [weak self] _ in self?.onRetry?() }, for: .touchUpInside)

        statusBar.axis = .horizontal
        statusBar.alignment = .center
        statusBar.spacing = 12
        statusBar.isLayoutMarginsRelativeArrangement = true
        statusBar.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 20, bottom: 4, trailing: 20)
        statusBar.addArrangedSubview(statusLabel)
        statusBar.addArrangedSubview(retryButton)
        statusBar.isHidden = true

        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellID)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.accessibilityIdentifier = "newsEvents.list.table"

        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.accessibilityIdentifier = "newsEvents.list.empty"

        let stack = UIStackView(arrangedSubviews: [statusBar, tableView])
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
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
        markAllItem?.isEnabled = !isMarkingAll && !state.unreadIDs.isEmpty
    }

    private static func canRetry(_ state: NewsEventsViewModel.State) -> Bool {
        state.summaryStatus == .failed || state.detailsStatus == .failed || state.detailsStatus == .incomplete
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
