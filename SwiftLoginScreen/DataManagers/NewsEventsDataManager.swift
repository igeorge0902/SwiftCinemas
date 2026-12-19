// NewsEventsDataManager.swift
// Owns News Events request and NDJSON framing logic; holds no screen state.

import Foundation

/// Calls the login-gateway News Events endpoints for the session user.
///
/// The ViewModel owns the ordered list; this manager only performs requests,
/// decodes the details stream frames and logs failures through ``handleError(_:)``.
@MainActor
final class NewsEventsDataManager: SharedDataManager, HasAppServices {
    // MARK: Lifecycle

    private init() {}

    // MARK: Internal

    static let shared = NewsEventsDataManager()

    static var domain: String {
        "NewsEvents"
    }

    var appServices: AppServices!

    /// `GET /login/admin/news-events/summary`; `includeRead=true` returns read and unread rows.
    func summaries(includeRead: Bool = false) async throws -> [NewsEventSummary] {
        do {
            // Gateway omits the query item for false; sends includeRead=true for true.
            let response = try await gateway.getNewsEventsSummary(includeRead: includeRead)
            return response.eventSummaries
        } catch {
            throw handleError(error)
        }
    }

    /// Streams `POST /login/admin/news-events/details` for `ids`.
    ///
    /// - Returns: `true` only when the `complete` terminal was received; `false` when
    ///   the stream ended without a terminal (interrupted/incomplete).
    /// - Throws: ``NewsEventsError/detailsStreamFailed`` for an `error` terminal,
    ///   ``AppError/decodingFailed`` for a malformed frame, or the request error.
    func streamDetails(_ ids: [Int], onDetail: (NewsEventDetails) -> Void) async throws -> Bool {
        do {
            let lines = try await gateway.newsEventsDetailLines(eventIds: ids)
            return try await consumeDetails(lines, onDetail: onDetail)
        } catch {
            if Task.isCancelled {
                throw error
            }
            throw handleError(error)
        }
    }

    /// `POST /login/admin/news-events/mark-read`; `markedReadCount` is not a list of IDs.
    func markRead(_ ids: [Int]) async throws {
        do {
            _ = try await gateway.markNewsEventsRead(eventIds: ids)
        } catch {
            throw handleError(error)
        }
    }

    /// `DELETE /login/admin/news-events?eventId=<id>`; success is a bodyless `204`.
    func deleteMessage(_ id: Int) async throws {
        do {
            try await gateway.deleteNewsEventMessage(id)
        } catch {
            throw handleError(error)
        }
    }

    // MARK: Private

    private var gateway: LoginGatewayService {
        appServices.loginGateway
    }

    /// Decodes each whole NDJSON line as one ``NewsEventDetailFrame``.
    private func consumeDetails(
        _ lines: HTTPLineStream,
        onDetail: (NewsEventDetails) -> Void
    ) async throws -> Bool {
        defer { lines.cancel() }
        let decoder = JSONDecoder()
        for try await line in lines {
            if line.allSatisfy(\.isWhitespace) {
                continue
            }
            let frame: NewsEventDetailFrame
            do {
                frame = try decoder.decode(NewsEventDetailFrame.self, from: Data(line.utf8))
            } catch {
                throw AppError.decodingFailed
            }
            switch frame {
            case let .detail(details):
                onDetail(details)
            case .complete:
                return true
            case .error:
                throw NewsEventsError.detailsStreamFailed
            }
        }
        return false
    }
}
