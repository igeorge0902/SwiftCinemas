// NewsEventsFlowCoordinator.swift
// Banner → summary panel → type list → event, plus the independent full list.

import UIKit

/// A screen that renders the flow's single ordered list.
@MainActor
protocol NewsEventsScreen: AnyObject {
    func render(_ state: NewsEventsViewModel.State)
}

/// Owns the unread banner and the two independent News Events flows.
///
/// - Banner flow: one banner tap seeds one ``NewsEventsViewModel`` from the banner's
///   original unread snapshots and starts exactly one details request. Type and event
///   navigation only filter that list; they never start another details request.
/// - Full list flow: `summaries(includeRead: true)` fetched independently of the banner.
///
/// Live screen-event toasts are not involved and stay independent.
@MainActor
final class NewsEventsFlowCoordinator: NSObject, UIAdaptivePresentationControllerDelegate {
    // MARK: Lifecycle

    init(
        host: UIViewController,
        data: NewsEventsDataManager,
        placement: NewsEventsBannerPresenter.Placement = .top,
        inset: CGFloat = 8
    ) {
        self.host = host
        self.data = data
        self.placement = placement
        self.inset = inset
        banner = NewsEventsBannerPresenter(hostView: host.view, placement: placement, inset: inset)
        super.init()
        banner.onOpen = { [weak self] unread in self?.openBannerFlow(with: unread) }
    }

    // MARK: Internal

    /// Asks the owner to refresh the unread banner (`summaries(includeRead: false)`).
    var onRefreshUnread: (() -> Void)?

    /// Latest unread summary for the banner. Ignored while a banner flow is open so the
    /// open flow keeps its original IDs.
    func updateUnread(_ unread: [NewsEventSummary]) {
        guard bannerFlow == nil else { return }
        banner.update(with: unread)
    }

    /// Opens the full list (all types, read and unread).
    func openFullList() {
        guard fullListFlow == nil, let presenter = topPresenter() else { return }
        let viewModel = NewsEventsViewModel(data: data)
        let flow = Flow(viewModel: viewModel)
        fullListFlow = flow
        bind(viewModel, to: flow)

        let list = NewsEventsListViewController(filter: nil, showsMarkAll: true)
        let nav = UINavigationController(rootViewController: list)
        configureList(list, nav: nav, in: flow)
        list.onMarkAllRead = { [weak self, weak flow, weak list] in
            guard let self, let flow else { return }
            let ids = flow.viewModel.state.unreadIDs
            guard !ids.isEmpty else { return }
            list?.setMarkingAll(true)
            markRead(ids, in: flow) { list?.setMarkingAll(false) }
        }
        list.onClose = { [weak self] in self?.closeFullList() }

        flow.nav = nav
        nav.presentationController?.delegate = self
        flow.attach(list)
        presenter.present(nav, animated: true)
        viewModel.loadFullList()
    }

    /// Logout: closes both flows, ignores every pending callback and removes the banner.
    func cancelAll() {
        let flows = [bannerFlow, fullListFlow]
        bannerFlow = nil
        fullListFlow = nil
        for flow in flows {
            flow?.tearDown()
        }
        banner.reset()
    }

    // MARK: UIAdaptivePresentationControllerDelegate

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        // Interactive (swipe) dismissal of the full list closes that whole flow.
        guard let flow = fullListFlow, presentationController.presentedViewController === flow.nav
        else { return }
        closeFullList()
    }

    // MARK: Private

    /// One open flow: its ViewModel, the screens rendering it, and its containers.
    @MainActor
    private final class Flow {
        // MARK: Lifecycle

        init(viewModel: NewsEventsViewModel) {
            self.viewModel = viewModel
        }

        // MARK: Internal

        let viewModel: NewsEventsViewModel
        weak var panel: NewsEventsSummaryViewController?
        weak var nav: UINavigationController?

        func attach(_ screen: NewsEventsScreen) {
            screens.add(screen as AnyObject)
            screen.render(viewModel.state)
        }

        func render(_ state: NewsEventsViewModel.State) {
            for case let screen as NewsEventsScreen in screens.allObjects {
                screen.render(state)
            }
        }

        /// Invalidates the ViewModel first so late callbacks are ignored, then removes UI.
        func tearDown() {
            viewModel.onStateChange = nil
            viewModel.onError = nil
            viewModel.onIncompleteStream = nil
            viewModel.close()
            screens.removeAllObjects()
            if let nav, let presenting = nav.presentingViewController {
                presenting.dismiss(animated: true)
            }
            if let panel {
                panel.willMove(toParent: nil)
                panel.view.removeFromSuperview()
                panel.removeFromParent()
            }
        }

        // MARK: Private

        private let screens = NSHashTable<AnyObject>.weakObjects()
    }

    private static let errorTitle = "News events"

    private weak var host: UIViewController?
    private let data: NewsEventsDataManager
    private let placement: NewsEventsBannerPresenter.Placement
    private let inset: CGFloat
    private let banner: NewsEventsBannerPresenter
    private var bannerFlow: Flow?
    private var fullListFlow: Flow?

    // MARK: Banner flow

    private func openBannerFlow(with unread: [NewsEventSummary]) {
        guard bannerFlow == nil, !unread.isEmpty, let host, host.isViewLoaded else { return }
        banner.hide()
        let viewModel = NewsEventsViewModel(data: data)
        let flow = Flow(viewModel: viewModel)
        bannerFlow = flow
        bind(viewModel, to: flow)

        let windowHeight = host.view.window?.bounds.height ?? host.view.bounds.height
        let panel = NewsEventsSummaryViewController(windowHeight: windowHeight)
        flow.panel = panel
        panel.onSelectType = { [weak self, weak flow] type in
            guard let self, let flow else { return }
            showTypeList(type, in: flow)
        }
        panel.onMarkAllRead = { [weak self, weak flow, weak panel] in
            guard let self, let flow else { return }
            // Current summary's unread IDs, independent of any visible type.
            let ids = flow.viewModel.state.unreadIDs
            guard !ids.isEmpty else { return }
            panel?.setMarkingAll(true)
            markRead(ids, in: flow) { panel?.setMarkingAll(false) }
        }
        panel.onRetry = { [weak flow] in flow?.viewModel.retry() }
        panel.onClose = { [weak self] in self?.closeBannerFlow(refreshBanner: true) }

        host.addChild(panel)
        panel.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.addSubview(panel.view)
        let guide = host.view.safeAreaLayoutGuide
        let vertical =
            switch placement {
            case .top: panel.view.topAnchor.constraint(equalTo: guide.topAnchor, constant: inset)
            case .bottom:
                panel.view.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -inset)
            }
        NSLayoutConstraint.activate([
            panel.view.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 14),
            panel.view.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -14),
            vertical,
        ])
        panel.didMove(toParent: host)
        flow.attach(panel)
        viewModel.openUnread(unread)
    }

    private func closeBannerFlow(refreshBanner: Bool) {
        guard let flow = bannerFlow else { return }
        bannerFlow = nil
        flow.tearDown()
        if refreshBanner {
            onRefreshUnread?()
        }
    }

    /// Type list for the banner flow: filters the same list, no new details request.
    private func showTypeList(_ type: NewsEventType, in flow: Flow) {
        guard flow.nav?.presentingViewController == nil, let presenter = topPresenter() else { return }
        let list = NewsEventsListViewController(filter: type, showsMarkAll: false)
        let nav = UINavigationController(rootViewController: list)
        configureList(list, nav: nav, in: flow)
        list.onClose = { [weak nav] in
            nav?.presentingViewController?.dismiss(animated: true)
        }
        flow.nav = nav
        flow.attach(list)
        presenter.present(nav, animated: true)
    }

    // MARK: Shared navigation

    private func configureList(
        _ list: NewsEventsListViewController, nav: UINavigationController, in flow: Flow
    ) {
        list.onSelectEvent = { [weak self, weak flow, weak nav] eventId in
            guard let self, let flow, let nav else { return }
            openEvent(eventId, in: flow, nav: nav)
        }
        list.onDelete = { [weak self, weak flow] eventId in
            guard let self, let flow else { return }
            deleteMessage(eventId, in: flow)
        }
        list.onRetry = { [weak flow] in flow?.viewModel.retry() }
    }

    /// Opens one event from the flow's list; marks only that ID read when unread.
    private func openEvent(_ eventId: Int, in flow: Flow, nav: UINavigationController) {
        guard let item = flow.viewModel.state.item(id: eventId) else { return }
        if let top = nav.topViewController as? NewsEventDetailViewController, top.eventId == eventId {
            return
        }
        let detail = NewsEventDetailViewController(
            item: item, detailsStatus: flow.viewModel.state.detailsStatus
        )
        detail.onDelete = { [weak self, weak flow, weak detail] id in
            guard let self, let flow else { return }
            detail?.setDeleting(true)
            deleteMessage(id, in: flow) { detail?.setDeleting(false) }
        }
        flow.attach(detail)
        nav.pushViewController(detail, animated: true)
        if item.isUnread {
            markRead([eventId], in: flow)
        }
    }

    // MARK: Mutations

    private func markRead(_ ids: [Int], in flow: Flow, completion: (() -> Void)? = nil) {
        let viewModel = flow.viewModel
        Task { [weak self] in
            defer { completion?() }
            do {
                try await viewModel.markRead(ids)
                self?.didMutateNewsEvents()
            } catch is CancellationError {
                // Flow closed, replaced or logged out meanwhile: ignore.
            } catch {
                self?.presentError(error)
            }
        }
    }

    private func deleteMessage(_ eventId: Int, in flow: Flow, completion: (() -> Void)? = nil) {
        let viewModel = flow.viewModel
        Task { [weak self] in
            defer { completion?() }
            do {
                try await viewModel.deleteMessage(eventId)
                if
                    let nav = flow.nav,
                    let detail = nav.topViewController as? NewsEventDetailViewController,
                    detail.eventId == eventId {
                    nav.popViewController(animated: true)
                }
                self?.didMutateNewsEvents()
            } catch is CancellationError {
                // Flow closed, replaced or logged out meanwhile: ignore.
            } catch {
                self?.presentError(error)
            }
        }
    }

    /// After a successful mark-read/delete: reconcile an open full list with a fresh
    /// `summaries(includeRead: true)` and refresh the unread banner separately (the
    /// banner stays hidden while a banner flow is open, so it refreshes on close).
    private func didMutateNewsEvents() {
        fullListFlow?.viewModel.reconcile()
        if bannerFlow == nil {
            onRefreshUnread?()
        }
    }

    // MARK: Full list

    private func closeFullList() {
        guard let flow = fullListFlow else { return }
        fullListFlow = nil
        flow.tearDown()
        if bannerFlow == nil {
            onRefreshUnread?()
        }
    }

    // MARK: Helpers

    private func bind(_ viewModel: NewsEventsViewModel, to flow: Flow) {
        viewModel.onStateChange = { [weak flow] state in flow?.render(state) }
        viewModel.onError = { [weak self, weak viewModel] error in
            self?.presentError(error, retry: { viewModel?.retry() })
        }
        // An interrupted stream is shown inline with Retry; no alert.
        viewModel.onIncompleteStream = nil
    }

    /// Topmost visible controller for presentations and alerts.
    private func topPresenter() -> UIViewController? {
        guard let host, host.isViewLoaded else { return nil }
        var top: UIViewController = host
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        guard top.viewIfLoaded?.window != nil, !(top is UIAlertController) else { return nil }
        return top
    }

    private func presentError(_ error: Error, retry: (() -> Void)? = nil) {
        guard let presenter = topPresenter() else { return }
        if let appError = error as? AppError, case .activationRequired(voucherActive: false) = appError {
            presenter.presentAlert(
                withTitle: "Warning!", message: error.userMessage, action: .resendActivation
            )
            return
        }
        let alert = UIAlertController(
            title: Self.errorTitle, message: error.userMessage, preferredStyle: .alert
        )
        if let retry {
            alert.addAction(UIAlertAction(title: "Retry", style: .default) { _ in retry() })
        }
        alert.addAction(UIAlertAction(title: "OK", style: .cancel))
        presenter.present(alert, animated: true)
    }
}
