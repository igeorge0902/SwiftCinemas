// BackendServices.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import Foundation
import UIKit

// MARK: - App container

struct AppServices {
    let apiClient: APIClient
    let mbooks: MbooksService
    let loginGateway: LoginGatewayService
    let images: ImageResourceService
    let rapidMovieDatabase: RapidMovieDatabaseService
}

@MainActor
protocol HasAppServices: AnyObject {
    var appServices: AppServices! { get set }
}

@MainActor
extension HasAppServices {
    func inject(appServices: AppServices) {
        self.appServices = appServices
    }
}

@MainActor
extension HasAppServices where Self: UIViewController {
    func injectAppServicesIfNeeded() {
        guard appServices == nil else { return }
        appServices = (UIApplication.shared.delegate as? AppDelegate)?.services
    }
}

// MARK: - mbooks-1/rest/book (MbooksService)

@MainActor
final class MbooksService {
    // MARK: Lifecycle

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    // MARK: Internal

    /// Full URL string including query — matches legacy Realm `CachedResponse.url` keys.
    static func mbooksURLString(url: String, query: [String: String]?) -> String {
        var c = URLComponents(string: URLManager.mbooks(url))!
        if let q = query, !q.isEmpty {
            c.queryItems = q.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        return c.url!.absoluteString
    }

    func moviesPaging(query: [String: String]) async throws -> Data {
        try await get(url: "/movies/paging", query: query, realmCache: true)
    }

    func moviesSearch(query: [String: String]) async throws -> Data {
        try await get(url: "/movies/search", query: query, realmCache: false)
    }

    func adminMoviesOnVenuesCategorized(query: [String: String]?) async throws -> Data {
        try await get(url: "/admin/moviesonvenuescategorized", query: query, realmCache: true)
    }

    func adminMoviesOnVenuesSearch(query: [String: String]) async throws -> Data {
        try await get(url: "/admin/moviesonvenuessearch", query: query, realmCache: true)
    }

    func adminMoviesOnVenues() async throws -> Data {
        try await getExpectingJSONBodyHeader(
            url: "/admin/moviesonvenues", query: nil, realmCache: false
        )
    }

    func venue(movieId: String) async throws -> Data {
        try await get(url: "/venue/\(movieId)", query: nil, realmCache: true)
    }

    func locations() async throws -> Data {
        try await get(url: "/locations", query: nil, realmCache: false)
    }

    func locationsVenue(venuesId: String) async throws -> Data {
        try await get(url: "/locations/venue", query: ["venuesId": venuesId], realmCache: false)
    }

    func venueMovies(locationId: String) async throws -> Data {
        try await get(url: "/venue/movies", query: ["locationId": locationId], realmCache: false)
    }

    func dates(locationId: Int, movieId: Int) async throws -> Data {
        try await get(url: "/dates/\(locationId)/\(movieId)", query: nil, realmCache: false)
    }

    func dates(screenId: String) async throws -> Data {
        try await get(url: "/dates/\(screenId)", query: nil, realmCache: false)
    }

    func seats(screeningDateId: String) async throws -> Data {
        try await get(url: "/seats/\(screeningDateId)", query: nil, realmCache: false)
    }

    /// Trending movies endpoint used by HomeVC. Defaults to top 5 rows.
    func trendingMovies(limit: Int = 5, days: Int? = nil) async throws -> Data {
        var query: [String: String] = ["limit": String(limit)]
        if let days {
            query["days"] = String(days)
        }
        return try await get(url: "/trending-movies", query: query, realmCache: false)
    }

    func adminAddScreen(body: [String: Any]) async throws -> Data {
        try await postJSON(url: "/admin/addscreen", body: body)
    }

    func adminUpdateScreen(body: [String: Any]) async throws -> Data {
        try await postJSON(url: "/admin/updatescreen", body: body)
    }

    func adminDeleteScreen(body: [String: Any]) async throws -> Data {
        try await deleteJSON(url: "/admin/deletescreen", body: body)
    }

    // MARK: Private

    private let apiClient: APIClient
    private let session = SessionHeaderProvider()

    private func get(url: String, query: [String: String]?, realmCache: Bool) async throws -> Data {
        let items = query?.map { URLQueryItem(name: $0.key, value: $0.value) }
        let cacheKey =
            realmCache ? Self.mbooksURLString(url: URLManager.mbooks(url), query: query) : nil
        let endpoint = Endpoint(
            path: URLManager.mbooks(url), method: "GET", query: items, body: nil, cacheKey: cacheKey,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: session)
    }

    private func postJSON(url: String, body: [String: Any]) async throws -> Data {
        let data = try JSONSerialization.data(withJSONObject: body, options: [])
        let hp = MergedHeaderProvider(base: session, extra: ["Content-Type": "application/json"])
        let endpoint = Endpoint(
            path: URLManager.mbooks(url), method: "POST", query: nil, body: data, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: hp)
    }

    private func deleteJSON(url: String, body: [String: Any]) async throws -> Data {
        let data = try JSONSerialization.data(withJSONObject: body, options: [])
        let hp = MergedHeaderProvider(base: session, extra: ["Content-Type": "application/json"])
        let endpoint = Endpoint(
            path: URLManager.mbooks(url), method: "DELETE", query: nil, body: data, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: hp)
    }

    private func getExpectingJSONBodyHeader(url: String, query: [String: String]?, realmCache: Bool)
        async throws -> Data {
        let items = query?.map { URLQueryItem(name: $0.key, value: $0.value) }
        let cacheKey =
            realmCache ? Self.mbooksURLString(url: URLManager.mbooks(url), query: query) : nil
        let hp = MergedHeaderProvider(base: session, extra: ["Content-Type": "application/json"])
        let endpoint = Endpoint(
            path: URLManager.mbooks(url), method: "GET", query: items, body: nil, cacheKey: cacheKey,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: hp)
    }
}

// MARK: - /login (LoginGatewayService)

struct ScreenNews: Codable, Sendable {
    let enabled: Bool
}

@MainActor
final class LoginGatewayService {
    // MARK: Lifecycle

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    // MARK: Internal

    func signIn(
        username: String,
        passwordHash: String,
        deviceId: String,
        systemVersion: String
    ) async throws {
        let post =
            "user=\(username)&pswrd=\(passwordHash)&deviceId=\(deviceId)&ios=\(systemVersion)" as NSString
        let postData = post.data(using: String.Encoding.ascii.rawValue)!

        let time = zeroTime(0).getCurrentMillis()
        let post_ =
            "/login/HelloWorld:user=\(username)&pswrd=\(passwordHash)&deviceId=\(deviceId):\(time):\(post.length)"

        let hmacHash = try NativeCrypto.loginHMAC(
            postPathAndBody: post_ as String,
            username: username,
            passwordHash: passwordHash
        )

        let endpoint = Endpoint(
            path: loginPath("HelloWorld"),
            method: "POST",
            body: postData,
            cacheKey: nil,
            absoluteURL: nil
        )

        let headerProvider = HMACLoginHeaderProvider(
            contentLength: String(postData.count),
            hmacHash: hmacHash,
            microTime: String(time)
        )

        let data = try await apiClient.requestData(endpoint, headers: headerProvider)

        guard !data.isEmpty else {
            throw AppError.decodingFailed
        }

        if let cookies = HTTPCookieStorage.shared.cookies {
            for cookie in cookies {
                print("Cookie_ name: \(cookie.name), Cookie_ value: \(cookie.value)")
            }
        }

        do {
            let jsonData =
                try JSONSerialization.jsonObject(with: data, options: .mutableContainers) as! NSDictionary
            let success = jsonData.value(forKey: "success") as! NSInteger
            let sessionID = jsonData.value(forKey: "JSESSIONID") as! NSString
            let xtoken = jsonData.value(forKey: "X-Token") as! NSString

            NSLog("sessionId ==> %@", sessionID)
            NSLog("Success: %ld", success)

            if success == 1 {
                NSLog("Login SUCCESS")
                let prefs = UserDefaults.standard
                prefs.set(username, forKey: "USERNAME")
                prefs.set(1, forKey: "ISLOGGEDIN")
                prefs.set(0, forKey: "ISWEBLOGGEDIN")
                prefs.setValue(sessionID, forKey: "JSESSIONID")
                prefs.setValue(deviceId, forKey: "deviceId")
                prefs.setValue(xtoken, forKey: "X-Token")
                prefs.synchronize()

                SecureStore.set(sessionID as String, for: "JSESSIONID")
                SecureStore.set(xtoken as String, for: "X-Token")
            }

            NSLog("got a 200")
        } catch {
            NSLog("JSON parsing error")
            throw AppError.decodingFailed
        }
    }

    func logOut() async throws -> Data {
        let endpoint = Endpoint(
            path: logoutPath("logout"), method: "GET", query: nil, body: nil, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: session)
    }

    func getUser() async throws -> Data {
        let endpoint = Endpoint(
            path: loginPath("admin"), method: "GET", query: nil, body: nil, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: session)
    }

    func getNewsScreen() async throws -> ScreenNews {
        let endpoint = Endpoint(
            path: loginPath("admin/newsSettings/screen"), method: "GET", query: nil, body: nil,
            cacheKey: nil, absoluteURL: nil
        )
        let data = try await apiClient.requestData(endpoint, headers: session)
        return try decodeNewsScreen(from: data)
    }

    func putNewsScreen(enabled: Bool) async throws -> ScreenNews {
        let body = try JSONEncoder().encode(ScreenNews(enabled: enabled))
        let headers = MergedHeaderProvider(base: session, extra: ["Content-Type": "application/json"])
        let endpoint = Endpoint(
            path: loginPath("admin/newsSettings/screen"), method: "PUT", query: nil, body: body,
            cacheKey: nil, absoluteURL: nil
        )
        let data = try await apiClient.requestData(endpoint, headers: headers)
        return try decodeNewsScreen(from: data)
    }

    // MARK: News Events

    /// `GET /login/admin/news-events/summary`; sends `includeRead=true` only when requested.
    func getNewsEventsSummary(includeRead: Bool) async throws -> NewsEventsSummaryResponse {
        let query = includeRead ? [URLQueryItem(name: "includeRead", value: "true")] : nil
        let endpoint = Endpoint(
            path: loginPath("admin/news-events/summary"), method: "GET", query: query, body: nil,
            cacheKey: nil, absoluteURL: nil
        )
        let data = try await apiClient.requestData(endpoint, headers: session)
        return try decodeNewsEvents(NewsEventsSummaryResponse.self, from: data)
    }

    /// `POST /login/admin/news-events/details` `{"eventIds":[…]}`; the gateway streams NDJSON lines.
    func newsEventsDetailLines(eventIds: [Int]) async throws -> HTTPLineStream {
        let body = try JSONEncoder().encode(NewsEventIDsRequest(eventIds: eventIds))
        let headers = MergedHeaderProvider(base: session, extra: ["Content-Type": "application/json"])
        let endpoint = Endpoint(
            path: loginPath("admin/news-events/details"), method: "POST", query: nil, body: body,
            cacheKey: nil, absoluteURL: nil
        )
        return try await apiClient.requestLines(endpoint, headers: headers)
    }

    /// `POST /login/admin/news-events/mark-read` `{"eventIds":[…]}` → `{"markedReadCount":n}`.
    func markNewsEventsRead(eventIds: [Int]) async throws -> MarkReadResponse {
        let body = try JSONEncoder().encode(NewsEventIDsRequest(eventIds: eventIds))
        let headers = MergedHeaderProvider(base: session, extra: ["Content-Type": "application/json"])
        let endpoint = Endpoint(
            path: loginPath("admin/news-events/mark-read"), method: "POST", query: nil, body: body,
            cacheKey: nil, absoluteURL: nil
        )
        let data = try await apiClient.requestData(endpoint, headers: headers)
        return try decodeNewsEvents(MarkReadResponse.self, from: data)
    }

    /// `DELETE /login/admin/news-events?eventId=<id>`; success is a bodyless `204` (status only).
    func deleteNewsEventMessage(_ eventId: Int) async throws {
        let endpoint = Endpoint(
            path: loginPath("admin/news-events"),
            method: "DELETE",
            query: [URLQueryItem(name: "eventId", value: String(eventId))],
            body: nil,
            cacheKey: nil,
            absoluteURL: nil
        )
        _ = try await apiClient.requestData(endpoint, headers: session)
    }

    func getCheckOut() async throws -> Data {
        let endpoint = Endpoint(
            path: loginPath("CheckOut"), method: "GET", query: nil, body: nil, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: session)
    }

    func postCheckOut(body: Data) async throws -> Data {
        let hp = MergedHeaderProvider(
            base: session,
            extra: [
                "Content-Type": "application/x-www-form-urlencoded",
                "Content-Length": "\(body.count)",
            ]
        )
        let endpoint = Endpoint(
            path: loginPath("CheckOut"), method: "POST", query: nil, body: body, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: hp)
    }

    func getAllPurchases() async throws -> Data {
        let endpoint = Endpoint(
            path: loginPath("GetAllPurchases"),
            method: "GET",
            query: [URLQueryItem(name: "book", value: "GetAllPurchases")],
            body: nil,
            cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: session)
    }

    func getManagePurchases(purchaseId: String) async throws -> Data {
        let endpoint = Endpoint(
            path: loginPath("ManagePurchases"),
            method: "GET",
            query: [URLQueryItem(name: "purchaseId", value: purchaseId)],
            body: nil,
            cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: session)
    }

    func postManagePurchases(body: Data) async throws -> Data {
        let hp = MergedHeaderProvider(
            base: session,
            extra: [
                "Content-Type": "application/x-www-form-urlencoded",
                "Content-Length": "\(body.count)",
            ]
        )
        let endpoint = Endpoint(
            path: loginPath("ManagePurchases"), method: "POST", query: nil, body: body, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: hp)
    }

    func postActivation(deviceId: String, user: String) async throws -> Data {
        let json: [String: Any] = [
            "deviceId": deviceId,
            "user": user,
        ]

        let body = try JSONSerialization.data(withJSONObject: json, options: [])

        let hp = MergedHeaderProvider(
            base: session,
            extra: [
                "Content-Type": "application/json",
            ]
        )

        let endpoint = Endpoint(
            path: loginPath("activation"), method: "POST", query: nil, body: body, cacheKey: nil,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: hp)
    }

    // MARK: Private

    private let apiClient: APIClient
    private let session = SessionHeaderProvider()

    private func decodeNewsScreen(from data: Data) throws -> ScreenNews {
        do {
            return try JSONDecoder().decode(ScreenNews.self, from: data)
        } catch {
            throw AppError.decodingFailed
        }
    }

    private func decodeNewsEvents<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw AppError.decodingFailed
        }
    }

    private func loginPath(_ url: String) -> String {
        let s = url.hasPrefix("/") ? String(url.dropFirst()) : url
        return "login/\(s)"
    }

    private func logoutPath(_ url: String) -> String {
        let s = url.hasPrefix("/") ? String(url.dropFirst()) : url
        return "login/\(s)"
    }
}

// MARK: - simple-service-webapp images (ImageResourceService)

@MainActor
final class ImageResourceService {
    // MARK: Lifecycle

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    // MARK: Internal

    func getData(urlString: String, realmCache: Bool) async throws -> Data {
        let cacheKey = realmCache ? URLManager.image(urlString) : nil
        let endpoint = Endpoint(
            path: URLManager.image(urlString), method: "GET", body: nil, cacheKey: cacheKey,
            absoluteURL: nil
        )
        return try await apiClient.requestData(endpoint, headers: MinimalGETHeaderProvider())
    }

    // MARK: Private

    private let apiClient: APIClient
}

// MARK: - RapidAPI IMDb (RapidMovieDatabaseService)

@MainActor
final class RapidMovieDatabaseService {
    // MARK: Lifecycle

    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }

    // MARK: Internal

    func imdbTitle(imdbId: String, realmCache: Bool) async throws -> Data {
        var c = URLComponents(string: "https://movie-database-imdb-alternative.p.rapidapi.com")!
        c.queryItems = [URLQueryItem(name: "i", value: imdbId)]
        guard let url = c.url else { throw AppError.decodingFailed }
        let key = realmCache ? url.absoluteString : nil
        let endpoint = Endpoint(
            path: "", method: "GET", query: nil, body: nil, cacheKey: key, absoluteURL: url
        )
        return try await apiClient.requestData(endpoint, headers: RapidMovieDatabaseHeaderProvider())
    }

    // MARK: Private

    private let apiClient: APIClient
}
