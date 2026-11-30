// NewsEventModels.swift
// News Events wire models (login gateway `/login/admin/news-events/...`).

import Foundation

/// The forwarded user's state for one event (`events_states.state`).
enum NewsEventReadStatus: String, Decodable, Sendable {
    case read, unread
}

/// Wire `eventType`; display reuses the existing EventBanners ``ScreenEventType``.
/// An unknown or missing value is invalid, not a fourth event type.
enum NewsEventType: String, Decodable, CaseIterable, Sendable {
    case created, updated, deleted

    var display: ScreenEventType {
        switch self {
        case .created: .added
        case .updated: .updated
        case .deleted: .deleted
        }
    }
}

/// One row of `GET /login/admin/news-events/summary`.
struct NewsEventSummary: Decodable, Equatable, Sendable {
    let eventId: Int
    let readStatus: NewsEventReadStatus
    let eventType: NewsEventType
    /// UTC event creation timestamp (separate from the screening `date`).
    let eventCreatedAt: String
    /// Stored title string, never a movie object.
    let movie: String
    let venue: String
    let screeningId: String
    let screeningDatesId: String
    /// Stored screening date/time (`yyyy-MM-dd HH:mm:ss`, no implied timezone).
    let date: String
}

struct NewsEventsSummaryResponse: Decodable, Sendable {
    let eventSummaries: [NewsEventSummary]
}

/// Current movie details resolved by mbook; never present for `deleted` events.
struct NewsEventMovieDetails: Decodable, Equatable, Sendable {
    let movieId: String
    let title: String
    let description: String?
    let thumbnailImage: String?
    let largeImage: String?
    let imdbUrl: String?
    let category: String?
}

/// One `eventDetails` object from a `detail` NDJSON frame.
/// It does not carry the summary-only `readStatus` and `eventCreatedAt` fields.
struct NewsEventDetails: Decodable, Equatable, Sendable {
    let eventId: Int
    let eventType: NewsEventType
    let movie: String
    let date: String
    let venue: String
    let screeningId: String
    let screeningDatesId: String
    /// Null or absent when the screening or movie no longer resolves.
    let movieDetails: NewsEventMovieDetails?
}

/// `POST /login/admin/news-events/mark-read` success body.
struct MarkReadResponse: Decodable, Sendable {
    /// Number of unread → read transitions, not the number of IDs submitted.
    let markedReadCount: Int
}

/// Shared body for the details and mark-read POSTs: `{"eventIds":[…]}`.
struct NewsEventIDsRequest: Encodable, Sendable {
    let eventIds: [Int]
}

/// One NDJSON line of the gateway details stream.
///
/// `detail` requires a non-null `eventDetails` object; the `complete` and `error`
/// terminals require the `eventDetails` key to be absent. Unknown or missing
/// `recordType` values and malformed frames are rejected.
enum NewsEventDetailFrame: Decodable, Sendable {
    case detail(NewsEventDetails)
    case complete
    case error

    // MARK: Lifecycle

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let recordType = try container.decode(RecordType.self, forKey: .recordType)
        switch recordType {
        case .detail:
            self = try .detail(container.decode(NewsEventDetails.self, forKey: .eventDetails))
        case .complete, .error:
            guard !container.contains(.eventDetails) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .eventDetails,
                    in: container,
                    debugDescription: "Terminal frames must not carry eventDetails"
                )
            }
            self = recordType == .complete ? .complete : .error
        }
    }

    // MARK: Private

    private enum CodingKeys: String, CodingKey {
        case recordType, eventDetails
    }

    private enum RecordType: String, Decodable {
        case detail, complete, error
    }
}

/// Feature errors that are not transport, status or decoding failures.
enum NewsEventsError: LocalizedError {
    /// The details stream ended with an `{"recordType":"error"}` terminal.
    case detailsStreamFailed

    var errorDescription: String? {
        switch self {
        case .detailsStreamFailed:
            "Movie details could not be loaded. Please try again."
        }
    }
}
