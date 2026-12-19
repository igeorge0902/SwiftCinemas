// NewsEventsViewModel.swift
// One ordered News Events list per flow (unread banner flow or full list flow).

import Foundation

/// Owns one ordered in-memory list seeded from summary snapshots.
///
/// Details from the single NDJSON request merge into the list by `eventId`; screens
/// filter the same list by `eventType`. Every async callback is guarded so late
/// results after replacement, retry, close, logout or deletion are ignored.
@MainActor
final class NewsEventsViewModel {
    // MARK: Lifecycle

    init(data: NewsEventsDataManager) {
        self.data = data
    }

    deinit {
        streamTask?.cancel()
        summaryTask?.cancel()
        reconcileTask?.cancel()
    }

    // MARK: Internal

    struct Item: Equatable {
        let summary: NewsEventSummary
        var detail: NewsEventDetails?
        var readStatus: NewsEventReadStatus

        var id: Int {
            summary.eventId
        }

        var type: NewsEventType {
            summary.eventType
        }

        var isUnread: Bool {
            readStatus == .unread
        }
    }

    /// State of the summary request (full list flow only; the banner flow is seeded directly).
    enum SummaryStatus: Equatable {
        case idle, loading, loaded, failed
    }

    /// State of the single details stream for the current list.
    enum DetailsStatus: Equatable {
        case idle, loading, complete, incomplete, failed
    }

    struct State {
        /// Summary order; details merge in place.
        var items: [Item] = []
        var summaryStatus: SummaryStatus = .idle
        var detailsStatus: DetailsStatus = .idle
    }

    private(set) var state = State()

    var onStateChange: ((State) -> Void)?
    var onError: ((Error) -> Void)?
    var onIncompleteStream: (() -> Void)?

    /// Banner tap: seed from the banner's original unread snapshots and start one details request.
    func openUnread(_ summaries: [NewsEventSummary]) {
        invalidateFlow()
        seed(summaries)
    }

    /// Full list: `summaries(includeRead: true)`, independent of the unread banner.
    func loadFullList() {
        invalidateFlow()
        requestedIDs.removeAll()
        state = State(summaryStatus: .loading)
        emit()
        let token = flowToken
        let data = data // capture the manager, not the ViewModel, across suspension
        summaryTask = Task { [weak self] in
            do {
                let summaries = try await data.summaries(includeRead: true)
                guard let self, token == flowToken else { return }
                seed(summaries)
            } catch {
                guard let self, token == flowToken else { return }
                state.summaryStatus = .failed
                emit()
                onError?(error)
            }
        }
    }

    /// Starts (or restarts) the single details request for the current list's IDs.
    func startDetails() {
        streamTask?.cancel() // retry replaces the prior stream
        streamTask = nil
        generation += 1
        let current = generation
        let ids = requestedIDs.sorted()
        guard !ids.isEmpty else {
            state.detailsStatus = .idle
            emit()
            return
        }
        state.detailsStatus = .loading
        emit()
        let data = data
        streamTask = Task { [weak self] in
            do {
                let complete = try await data.streamDetails(ids) { detail in
                    self?.merge(detail, generation: current)
                }
                guard let self, current == generation else { return }
                state.detailsStatus = complete ? .complete : .incomplete
                emit()
                if !complete {
                    onIncompleteStream?()
                }
            } catch {
                guard let self, current == generation else { return }
                state.detailsStatus = .failed
                emit()
                onError?(error)
            }
        }
    }

    /// Retries whatever failed: the full-list summary, otherwise the details stream.
    func retry() {
        if state.summaryStatus == .failed {
            loadFullList()
        } else {
            startDetails()
        }
    }

    /// Marks `ids` read; local state changes only after the request succeeds.
    ///
    /// - Throws: `CancellationError` when the flow was closed or replaced meanwhile.
    func markRead(_ ids: [Int]) async throws {
        guard !ids.isEmpty else { return }
        let token = flowToken
        do {
            try await data.markRead(ids)
        } catch {
            guard token == flowToken else { throw CancellationError() }
            throw error
        }
        guard token == flowToken else { throw CancellationError() }
        let marked = Set(ids)
        for index in state.items.indices where marked.contains(state.items[index].id) {
            state.items[index].readStatus = .read
        }
        emit()
    }

    /// Deletes the user's message for `id`; removes only that ID after the `204`.
    ///
    /// - Throws: `CancellationError` when the flow was closed or replaced meanwhile.
    func deleteMessage(_ id: Int) async throws {
        let token = flowToken
        do {
            try await data.deleteMessage(id) // remove only after successful 204
        } catch {
            guard token == flowToken else { throw CancellationError() }
            throw error
        }
        guard token == flowToken else { throw CancellationError() }
        requestedIDs.remove(id)
        state.items.removeAll { $0.id == id }
        emit()
    }

    /// Reconciles an open list with `summaries(includeRead: true)` after a mutation.
    ///
    /// Updates read state (read never reverts to unread locally) and drops IDs that no
    /// longer exist; it never adds IDs and never starts another details request.
    /// Failures are logged by the data manager only.
    func reconcile() {
        guard state.summaryStatus == .loaded else { return }
        reconcileTask?.cancel()
        let token = flowToken
        let data = data
        reconcileTask = Task { [weak self] in
            guard
                let summaries = try? await data.summaries(includeRead: true),
                !Task.isCancelled,
                let self, token == flowToken
            else { return }
            var fresh: [Int: NewsEventSummary] = [:]
            for summary in summaries where fresh[summary.eventId] == nil {
                fresh[summary.eventId] = summary
            }
            let vanished = Set(state.items.map(\.id)).subtracting(fresh.keys)
            requestedIDs.subtract(vanished)
            state.items = state.items.compactMap { item in
                guard let summary = fresh[item.id] else { return nil }
                var item = item
                if item.readStatus == .unread {
                    item.readStatus = summary.readStatus
                }
                return item
            }
            emit()
        }
    }

    /// Closes the whole flow: invalidates and cancels every pending callback.
    func close() {
        invalidateFlow()
        requestedIDs.removeAll()
        state = State()
        emit()
    }

    // MARK: Private

    private let data: NewsEventsDataManager
    private var requestedIDs = Set<Int>()
    /// Details-stream generation; bumped on retry, replacement and close.
    private var generation = 0
    /// Whole-flow token; bumped on replacement and close.
    private var flowToken = 0
    private var streamTask: Task<Void, Never>?
    private var summaryTask: Task<Void, Never>?
    private var reconcileTask: Task<Void, Never>?

    private func seed(_ summaries: [NewsEventSummary]) {
        state.items = summaries.map { Item(summary: $0, readStatus: $0.readStatus) }
        state.summaryStatus = .loaded
        state.detailsStatus = .idle
        requestedIDs = Set(state.items.map(\.id))
        emit()
        startDetails()
    }

    private func merge(_ detail: NewsEventDetails, generation current: Int) {
        guard
            current == generation, requestedIDs.contains(detail.eventId),
            let index = state.items.firstIndex(where: { $0.id == detail.eventId })
        else { return }
        state.items[index].detail = detail
        emit()
    }

    /// Invalidates callbacks before cancellation.
    private func invalidateFlow() {
        flowToken += 1
        generation += 1
        streamTask?.cancel()
        streamTask = nil
        summaryTask?.cancel()
        summaryTask = nil
        reconcileTask?.cancel()
        reconcileTask = nil
    }

    private func emit() {
        onStateChange?(state)
    }
}

// MARK: - State queries

extension NewsEventsViewModel.State {
    /// Types present in the list, in Added / Updated / Deleted order.
    var presentTypes: [NewsEventType] {
        NewsEventType.allCases.filter { type in items.contains { $0.type == type } }
    }

    /// Unread IDs of the current list (used by mark-all, independent of the visible type).
    var unreadIDs: [Int] {
        items.filter(\.isUnread).map(\.id)
    }

    /// All items when `type` is nil, otherwise the items of that type in list order.
    func items(of type: NewsEventType?) -> [NewsEventsViewModel.Item] {
        guard let type else { return items }
        return items.filter { $0.type == type }
    }

    func item(id: Int) -> NewsEventsViewModel.Item? {
        items.first { $0.id == id }
    }
}

// MARK: - Display helpers

extension NewsEventsViewModel.Item {
    /// Stored snapshot venue and screening date.
    var snapshotLine: String {
        [summary.venue, summary.date].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// One-line movie details status for lists; `nil` for `deleted` (never waits for lookup).
    func movieDetailsLine(detailsStatus: NewsEventsViewModel.DetailsStatus) -> String? {
        guard type != .deleted else { return nil }
        if let detail {
            guard let movie = detail.movieDetails else { return "Movie details unavailable" }
            let category = movie.category.flatMap { $0.isEmpty ? nil : $0 }
            return ["Current: \(movie.title)", category].compactMap(\.self).joined(separator: " · ")
        }
        switch detailsStatus {
        case .idle, .loading:
            return "Loading movie details…"
        case .complete:
            return "Movie details unavailable"
        case .incomplete:
            return "Movie details were interrupted."
        case .failed:
            return "Movie details could not be loaded."
        }
    }
}
