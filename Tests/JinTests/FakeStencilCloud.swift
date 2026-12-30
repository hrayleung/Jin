import XCTest
@testable import Jin

/// A stand-in for Stencil Cloud and its file host. It answers from a closure and records what it was sent.
final class FakeStencilCloud: @unchecked Sendable {
    struct Request: Sendable {
        let method: String
        let url: URL
        let headers: [String: String]
        let body: Data

        /// `POST /v1/media/jobs`
        var route: String { "\(method) \(url.path)" }
        var json: [String: JSONValue]? { (try? JSONDecoder().decode(JSONValue.self, from: body))?.objectValue }

        func query(_ name: String) -> String? {
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
        }
    }

    struct Answer: Sendable {
        var status = 200
        var contentType = "application/json"
        var body = Data()
        var delay: TimeInterval = 0

        static func json(_ text: String, status: Int = 200, delay: TimeInterval = 0) -> Answer {
            Answer(status: status, body: Data(text.utf8), delay: delay)
        }

        static func file(_ data: Data, _ contentType: String) -> Answer {
            Answer(contentType: contentType, body: data)
        }
    }

    let host = "\(UUID().uuidString.lowercased()).cloud.test"
    var origin: String { "https://\(host)" }
    /// Where uploads and results live. It must never see the API key.
    var fileHost: String { "https://files.\(host)" }

    private let answer: @Sendable (Request) throws -> Answer
    private let lock = NSLock()
    private var recorded: [Request] = []

    init(answer: @escaping @Sendable (Request) throws -> Answer) {
        self.answer = answer
        FakeStencilCloudProtocol.register(self)
    }

    var requests: [Request] { lock.withLock { recorded } }

    func requests(_ route: String) -> [Request] { requests.filter { $0.route == route } }

    var networkManager: NetworkManager {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeStencilCloudProtocol.self]
        return NetworkManager(configuration: configuration)
    }

    func mediaClient() -> OMPPassMediaClient {
        OMPPassMediaClient(
            baseURL: origin,
            apiKey: "sk-omp-test",
            networkManager: networkManager,
            timing: .init(firstPoll: .milliseconds(1), longestPoll: .milliseconds(2), retry: .milliseconds(1))
        )
    }

    fileprivate func respond(to request: Request) throws -> Answer {
        lock.withLock { recorded.append(request) }
        return try answer(request)
    }
}

/// Counts calls from a `@Sendable` answer closure.
final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    /// 1 for the first call.
    func next() -> Int {
        lock.withLock {
            count += 1
            return count
        }
    }
}

private final class FakeStencilCloudProtocol: URLProtocol {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var clouds: [String: FakeStencilCloud] = [:]

    static func register(_ cloud: FakeStencilCloud) {
        lock.withLock { clouds[cloud.host] = cloud }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, let host = url.host,
              let cloud = Self.lock.withLock({ Self.clouds.first { host == $0.key || host.hasSuffix(".\($0.key)") }?.value }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        do {
            let answer = try cloud.respond(to: .init(
                method: request.httpMethod ?? "GET", url: url, headers: request.allHTTPHeaderFields ?? [:], body: bodyData()
            ))
            let response = HTTPURLResponse(
                url: url, statusCode: answer.status, httpVersion: nil, headerFields: ["Content-Type": answer.contentType]
            )!
            // Stubbed requests share this thread, so keep delays short.
            if answer.delay > 0 { Thread.sleep(forTimeInterval: answer.delay) }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: answer.body)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    private func bodyData() -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 {
            data.append(buffer, count: count)
        }
        return data
    }
}
