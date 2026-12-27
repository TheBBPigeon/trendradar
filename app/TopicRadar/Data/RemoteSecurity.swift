import CryptoKit
import Foundation

/// Outbound URL policy shared by seed validation and SwiftUI link surfaces.
enum RadarURLPolicy {
    private static let videoHosts = ["bilibili.com", "b23.tv"]
    private static let coverHosts = ["hdslb.com", "biliimg.com", "bilibili.com"]
    private static let repositoryHosts = ["github.com"]

    static func videoURL(_ raw: String) -> URL? {
        allowedHTTPSURL(raw, hosts: videoHosts)
    }

    static func coverURL(_ raw: String) -> URL? {
        guard !raw.isEmpty else { return nil }
        return allowedHTTPSURL(raw, hosts: coverHosts)
    }

    static func repositoryURL(_ raw: String) -> URL? {
        allowedHTTPSURL(raw, hosts: repositoryHosts)
    }

    private static func allowedHTTPSURL(_ raw: String, hosts: [String]) -> URL? {
        guard let url = URL(string: raw),
              url.user == nil,
              url.password == nil,
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              !host.isEmpty,
              hosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") }),
              (url.port ?? 443) == 443 else {
            return nil
        }
        return url
    }
}

enum RemoteIntegrity {
    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// One origin plus a path prefix. Relative files, redirects and final response
/// URLs must remain inside this scope.
struct RemoteURLScope: Equatable {
    let scheme: String
    let host: String
    let port: Int
    let basePath: String

    init?(baseURL: URL) {
        guard baseURL.user == nil,
              baseURL.password == nil,
              baseURL.query == nil,
              baseURL.fragment == nil,
              let rawScheme = baseURL.scheme?.lowercased(),
              rawScheme == "https" || rawScheme == "http",
              let rawHost = baseURL.host?.lowercased(),
              !rawHost.isEmpty else {
            return nil
        }
        if rawScheme == "http", !["127.0.0.1", "localhost", "::1", "[::1]"].contains(rawHost) {
            return nil
        }

        scheme = rawScheme
        host = rawHost
        port = baseURL.port ?? (rawScheme == "https" ? 443 : 80)
        let path = baseURL.path.isEmpty ? "/" : baseURL.path
        basePath = path.hasSuffix("/") ? path : path + "/"
    }

    func contains(_ url: URL) -> Bool {
        guard url.user == nil,
              url.password == nil,
              let rawScheme = url.scheme?.lowercased(),
              let rawHost = url.host?.lowercased() else {
            return false
        }
        let effectivePort = url.port ?? (rawScheme == "https" ? 443 : 80)
        return rawScheme == scheme
            && rawHost == host
            && effectivePort == port
            && url.path.hasPrefix(basePath)
    }
}

/// URLSession delegate that buffers a bounded response and rejects redirects
/// outside the configured origin and path prefix.
final class BoundedHTTPClient: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let scope: RemoteURLScope
    private let limit: Int
    private let label: String
    private let configuration: URLSessionConfiguration
    private let timeout: TimeInterval

    private let lock = NSLock()
    private var continuation: CheckedContinuation<(Data, URLResponse), Error>?
    private var task: URLSessionDataTask?
    private var session: URLSession?
    private var response: URLResponse?
    private var buffer = Data()
    private var failure: Error?
    private var redirectCount = 0
    private var finished = false

    init(
        scope: RemoteURLScope,
        limit: Int,
        label: String,
        configuration: URLSessionConfiguration,
        timeout: TimeInterval
    ) {
        self.scope = scope
        self.limit = limit
        self.label = label
        self.configuration = configuration
        self.timeout = timeout
    }

    func fetch(_ url: URL) async throws -> (Data, URLResponse) {
        guard scope.contains(url) else { throw TopicRadarDataError.untrustedRemoteURL }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = timeout

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(Data, URLResponse), Error>) in
                lock.lock()
                self.continuation = continuation

                let config = (configuration.copy() as? URLSessionConfiguration) ?? .ephemeral
                config.timeoutIntervalForRequest = timeout
                config.timeoutIntervalForResource = max(timeout * 4, 60)
                config.requestCachePolicy = .reloadIgnoringLocalCacheData
                config.urlCache = nil
                config.httpCookieStorage = nil
                config.httpShouldSetCookies = false

                let newSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)
                let newTask = newSession.dataTask(with: request)
                self.session = newSession
                self.task = newTask
                lock.unlock()

                newTask.resume()
                if Task.isCancelled {
                    newTask.cancel()
                }
            }
        } onCancel: {
            lock.lock()
            let task = self.task
            lock.unlock()
            task?.cancel()
        }
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        lock.lock()
        if finished || failure != nil {
            lock.unlock()
            completionHandler(.cancel)
            return
        }
        self.response = response

        guard let responseURL = response.url, scope.contains(responseURL) else {
            failure = TopicRadarDataError.untrustedRemoteURL
            lock.unlock()
            completionHandler(.cancel)
            return
        }
        guard let http = response as? HTTPURLResponse else {
            failure = TopicRadarDataError.badResponse("\(label) 不是 HTTP 响应")
            lock.unlock()
            completionHandler(.cancel)
            return
        }
        guard (200..<300).contains(http.statusCode) else {
            failure = TopicRadarDataError.badResponse("\(label) HTTP \(http.statusCode)")
            lock.unlock()
            completionHandler(.cancel)
            return
        }
        if response.expectedContentLength > Int64(limit) {
            failure = TopicRadarDataError.responseTooLarge(label, limit)
            lock.unlock()
            completionHandler(.cancel)
            return
        }
        lock.unlock()
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        guard !finished, failure == nil else {
            lock.unlock()
            return
        }
        if data.count > limit - buffer.count {
            failure = TopicRadarDataError.responseTooLarge(label, limit)
            let task = dataTask
            lock.unlock()
            task.cancel()
            return
        }
        buffer.append(data)
        lock.unlock()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let url = request.url, scope.contains(url) else {
            lock.lock()
            if failure == nil { failure = TopicRadarDataError.untrustedRemoteURL }
            let terminalError = failure ?? TopicRadarDataError.untrustedRemoteURL
            lock.unlock()
            completionHandler(nil)
            finish(.failure(terminalError))
            return
        }

        lock.lock()
        redirectCount += 1
        let tooMany = redirectCount > 3
        if tooMany, failure == nil {
            failure = TopicRadarDataError.untrustedRemoteURL
        }
        let terminalError = failure
        lock.unlock()
        if tooMany {
            completionHandler(nil)
            finish(.failure(terminalError ?? TopicRadarDataError.untrustedRemoteURL))
        } else {
            completionHandler(request)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        lock.lock()
        let terminalError = failure ?? error
        let response = self.response
        let data = buffer
        lock.unlock()

        if let terminalError {
            finish(.failure(terminalError))
        } else if let response {
            finish(.success((data, response)))
        } else {
            finish(.failure(TopicRadarDataError.badResponse("\(label) 没有响应")))
        }
    }

    private func finish(_ result: Result<(Data, URLResponse), Error>) {
        lock.lock()
        if finished {
            lock.unlock()
            return
        }
        finished = true
        let continuation = self.continuation
        self.continuation = nil
        let session = self.session
        self.session = nil
        self.task = nil
        lock.unlock()

        session?.invalidateAndCancel()
        continuation?.resume(with: result)
    }
}
