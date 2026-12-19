// NewsEventsBannerPresenter.swift
// Shows the unread News Events banner by reusing ScreenEventsSummaryBannerView.

import UIKit

/// Presents the unread banner on a host view with a counts-only ``ScreenEventsSummary``.
///
/// Banner display IDs (`news-event-<id>`) are not message IDs; the original
/// ``NewsEventSummary`` snapshots are kept and handed to ``onOpen`` on tap.
@MainActor
final class NewsEventsBannerPresenter {
    // MARK: Lifecycle

    init(hostView: UIView, placement: Placement = .top, inset: CGFloat = 8) {
        self.hostView = hostView
        self.placement = placement
        self.inset = inset
    }

    // MARK: Internal

    enum Placement {
        case top, bottom
    }

    let placement: Placement
    let inset: CGFloat

    /// Banner tap with the unread snapshots the banner was showing.
    var onOpen: (([NewsEventSummary]) -> Void)?

    /// Latest unread snapshots shown (or suppressed) by the banner.
    private(set) var unread: [NewsEventSummary] = []

    /// Shows, updates or explicitly removes the banner for the latest unread summary.
    func update(with unread: [NewsEventSummary]) {
        self.unread = unread
        guard !unread.isEmpty else {
            // `showSummary`-style presenters ignore empty summaries; dismiss explicitly.
            dismissedIDs.removeAll()
            remove(animated: true)
            return
        }
        // A dismissed banner stays hidden until a new unread ID arrives.
        if Set(unread.map(\.eventId)).isSubset(of: dismissedIDs) {
            remove(animated: false)
            return
        }
        dismissedIDs.removeAll()
        let summary = Self.countsOnlySummary(unread)
        if let banner {
            banner.configure(with: summary)
            return
        }
        show(summary)
    }

    /// Hides the banner without forgetting dismissals (used while a flow is open).
    func hide() {
        remove(animated: true)
    }

    /// Logout: removes the banner and forgets every snapshot.
    func reset() {
        unread = []
        dismissedIDs.removeAll()
        remove(animated: false)
    }

    /// Reuses the existing banner view with counts only.
    static func countsOnlySummary(_ unread: [NewsEventSummary]) -> ScreenEventsSummary {
        ScreenEventsSummary(
            events: unread.map {
                ScreenEvent(id: "news-event-\($0.eventId)", type: $0.eventType.display, title: $0.movie)
            }
        )
    }

    // MARK: Private

    private weak var hostView: UIView?
    private weak var banner: ScreenEventsSummaryBannerView?
    private var dismissedIDs = Set<Int>()

    private func show(_ summary: ScreenEventsSummary) {
        guard let hostView else { return }
        let banner = ScreenEventsSummaryBannerView()
        banner.configure(with: summary)
        banner.accessibilityIdentifier = "newsEvents.banner"
        banner.translatesAutoresizingMaskIntoConstraints = false
        let offset: CGFloat = placement == .top ? -18 : 18
        banner.alpha = 0
        banner.transform = CGAffineTransform(translationX: 0, y: offset)
        banner.onOpen = { [weak self] in
            guard let self else { return }
            let snapshots = unread
            remove(animated: true)
            onOpen?(snapshots)
        }
        banner.onDismiss = { [weak self] in
            guard let self else { return }
            dismissedIDs = Set(unread.map(\.eventId))
            remove(animated: true)
        }
        hostView.addSubview(banner)
        let guide = hostView.safeAreaLayoutGuide
        let vertical =
            switch placement {
            case .top: banner.topAnchor.constraint(equalTo: guide.topAnchor, constant: inset)
            case .bottom: banner.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -inset)
            }
        NSLayoutConstraint.activate([
            banner.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 14),
            banner.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -14),
            vertical,
        ])
        self.banner = banner
        UIView.animate(withDuration: 0.30, delay: 0, options: [.curveEaseOut]) {
            banner.alpha = 1
            banner.transform = .identity
        }
    }

    private func remove(animated: Bool) {
        guard let banner else { return }
        self.banner = nil
        banner.onOpen = nil
        banner.onDismiss = nil
        banner.isUserInteractionEnabled = false
        guard animated else {
            banner.removeFromSuperview()
            return
        }
        let offset: CGFloat = placement == .top ? -12 : 12
        UIView.animate(
            withDuration: 0.20,
            animations: {
                banner.alpha = 0
                banner.transform = CGAffineTransform(translationX: 0, y: offset)
            },
            completion: { _ in
                banner.removeFromSuperview()
            }
        )
    }
}
