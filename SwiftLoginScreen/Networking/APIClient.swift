// APIClient.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import UIKit

protocol APIClientProtocol {
    func request<T: Decodable>(_ endpoint: Endpoint) async throws -> T
    func requestData(_ endpoint: Endpoint) async throws -> Data
    func requestData(_ endpoint: Endpoint, headers: HeaderProvider) async throws -> Data
}

/// View controllers that receive the shared ``APIClient`` from ``AppDelegate``.
protocol HasAPIClient: AnyObject {
    var apiClient: APIClient! { get set }
}

extension HasAPIClient where Self: UIViewController {
    /// Resolves the app-wide client from ``AppDelegate/services`` (call from `viewDidLoad` before using ``apiClient``).
    func injectAPIClientIfNeeded() {
        guard apiClient == nil else { return }
        apiClient = (UIApplication.shared.delegate as? AppDelegate)?.services.apiClient
    }
}

@MainActor
final class APIClient: APIClientProtocol {
    // MARK: Lifecycle

    init(
        baseURL: URL,
        session: URLSession = .sharedCustomSession,
        cache: ResponseCache = RealmResponseCache(),
        headers: HeaderProvider = SessionHeaderProvider()
    ) {
        self.baseURL = baseURL
        self.session = session
        self.cache = cache
        self.headers = headers
    }

    // MARK: Internal

    func request<T: Decodable & Sendable>(_ endpoint: Endpoint) async throws -> T {
        let data = try await requestData(endpoint)

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw AppError.decodingFailed
        }
    }

    func requestData(_ endpoint: Endpoint) async throws -> Data {
        try await requestData(endpoint, headers: headers)
    }

    func requestData(_ endpoint: Endpoint, headers headerProvider: HeaderProvider) async throws
        -> Data {
        if let key = endpoint.cacheKey, endpoint.method.uppercased() == "GET" {
            let cached = await MainActor.run {
                self.cache.cachedResponse(for: key)
            }
            if let cached {
                return cached
            }
        }

        let request = endpoint.buildRequest(baseURL: baseURL, headers: headerProvider.headers())

        let (data, response): (Data, URLResponse)

        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AppError.networkFailure(underlying: error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AppError.networkFailure(underlying: URLError(.badServerResponse))
        }

        switch http.statusCode {
        case 200 ... 299:
            if let key = endpoint.cacheKey, endpoint.method.uppercased() == "GET" {
                await MainActor.run {
                    self.cache.save(data, for: key)
                }
            }
            return data

        case 401, 403:
            throw AppError.authRequired

        case 300:
            throw AppError.activationRequired(voucherActive: false)

        default:
            throw AppError.httpError(
                statusCode: http.statusCode,
                message: String(data: data, encoding: .utf8) ?? ""
            )
        }
    }

    /// Streams a successful response body as whole `\n`-delimited lines (NDJSON).
    ///
    /// Builds the request and maps status codes exactly like ``requestData(_:headers:)``;
    /// an error status reads its (bounded) body for the message. Never cached. Callers
    /// stop a still-open stream with ``HTTPLineStream/cancel()``.
    func requestLines(_ endpoint: Endpoint, headers headerProvider: HeaderProvider) async throws
        -> HTTPLineStream {
        let request = endpoint.buildRequest(baseURL: baseURL, headers: headerProvider.headers())

        let (bytes, response): (URLSession.AsyncBytes, URLResponse)

        do {
            (bytes, response) = try await session.bytes(for: request)
        } catch {
            throw AppError.networkFailure(underlying: error)
        }

        guard let http = response as? HTTPURLResponse else {
            bytes.task.cancel()
            throw AppError.networkFailure(underlying: URLError(.badServerResponse))
        }

        switch http.statusCode {
        case 200 ... 299:
            return HTTPLineStream(bytes: bytes)

        case 401, 403:
            bytes.task.cancel()
            throw AppError.authRequired

        case 300:
            bytes.task.cancel()
            throw AppError.activationRequired(voucherActive: false)

        default:
            var body = Data()
            do {
                for try await byte in bytes {
                    body.append(byte)
                    if body.count >= 64 * 1024 {
                        break
                    }
                }
            } catch {
                // Keep what was read; the status code is the error.
            }
            bytes.task.cancel()
            throw AppError.httpError(
                statusCode: http.statusCode,
                message: String(data: body, encoding: .utf8) ?? ""
            )
        }
    }

    // MARK: Private

    /// private let session: URLSession
    private var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.httpShouldSetCookies = true
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 20

        let delegate = CustomURLSessionDelegate(
            allowedHosts: [
                URLManager.baseHost,
                "localhost",
                "igeorge1982.local",
            ]
        )

        return URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }()

    private let cache: ResponseCache
    private let headers: HeaderProvider
    private let baseURL: URL
}

// MARK: - HTTPLineStream

/// Whole `\n`-delimited lines of a streaming response body (NDJSON frames).
///
/// Splits only on LF (0x0A) and strips one trailing CR, so JSON string content such as
/// U+2028/U+2029 never splits a frame (unlike `AsyncBytes.lines`). A final unterminated
/// fragment is returned as the last line; invalid UTF-8 throws ``AppError/decodingFailed``.
struct HTTPLineStream: AsyncSequence, Sendable {
    // MARK: Lifecycle

    fileprivate init(bytes: URLSession.AsyncBytes) {
        self.bytes = bytes
    }

    // MARK: Internal

    typealias Element = String

    struct AsyncIterator: AsyncIteratorProtocol, Sendable {
        // MARK: Lifecycle

        fileprivate init(bytes: URLSession.AsyncBytes.Iterator) {
            self.bytes = bytes
        }

        // MARK: Internal

        mutating func next() async throws -> String? {
            guard !isFinished else { return nil }
            while true {
                let byte: UInt8?
                do {
                    byte = try await bytes.next()
                } catch is CancellationError {
                    isFinished = true
                    throw CancellationError()
                } catch {
                    isFinished = true
                    if Task.isCancelled {
                        throw CancellationError()
                    }
                    throw AppError.networkFailure(underlying: error)
                }
                guard let byte else {
                    isFinished = true
                    guard !buffer.isEmpty else { return nil }
                    return try takeLine()
                }
                if byte == 0x0A {
                    return try takeLine()
                }
                buffer.append(byte)
            }
        }

        // MARK: Private

        private var bytes: URLSession.AsyncBytes.Iterator
        private var buffer: [UInt8] = []
        private var isFinished = false

        private mutating func takeLine() throws -> String {
            var line = buffer
            buffer.removeAll(keepingCapacity: true)
            if line.last == 0x0D {
                line.removeLast()
            }
            guard let string = String(bytes: line, encoding: .utf8) else {
                isFinished = true
                throw AppError.decodingFailed
            }
            return string
        }
    }

    func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(bytes: bytes.makeAsyncIterator())
    }

    /// Cancels the underlying data task, ending a still-open stream.
    func cancel() {
        bytes.task.cancel()
    }

    // MARK: Private

    private let bytes: URLSession.AsyncBytes
}
