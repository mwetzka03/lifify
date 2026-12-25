import Foundation
import LififyCore

/// Why a Yummai call gave no usable answer. The codes follow the Yummai nutrition API guide.
public enum YummaiError: Error, Equatable, Sendable {
    /// No key is stored in the Keychain.
    case notConfigured
    /// 401: the key is missing, wrong, or revoked.
    case unauthorized
    /// 400: `from` or `to` is wrong, swapped, or spans more than 93 days.
    case invalidRange
    /// 429: more than 60 calls per minute. The value is the `Retry-After` header in seconds.
    case rateLimited(retryAfter: Int?)
    /// Any other status than 200.
    case server(status: Int)
    /// The period holds more than 3000 meals and even one day does not fit.
    case truncated
    /// No answer arrived.
    case network
    /// The answer is not the JSON the guide describes.
    case malformed
}

/// The Yummai key in the Keychain. It is entered under the nutrition settings and never leaves the device.
public enum YummaiKey {
    public static let account = "yummai.api.key"

    /// Says whether a key is stored.
    public static var isStored: Bool { !(read() ?? "").isEmpty }

    /// Reads the stored key.
    public static func read() -> String? {
        KeychainStore.string(account: account)
    }

    /// Stores the key typed by the person. Spaces around it are dropped.
    public static func save(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            clear()
        } else {
            KeychainStore.set(trimmed, account: account)
        }
    }

    /// Deletes the stored key.
    public static func clear() {
        KeychainStore.remove(account: account)
    }
}

/// Loads the Yummai nutrition diary. Tests replace it with a stub.
public protocol YummaiFetching: Sendable {
    /// Loads the meals of `from` to `to`, both as `JJJJ-MM-TT`, at most 93 days.
    func load(from: String, to: String) async throws -> YummaiResponse
}

/// The real client. The key goes only into the `Authorization` header, never into the URL or a log.
public struct YummaiClient: YummaiFetching {
    public static let endpoint = "https://europe-west1-savora-76a31.cloudfunctions.net/nutritionApi"

    private let session: URLSession
    private let readKey: @Sendable () -> String?

    /// - Parameters:
    ///   - session: The session to use. Tests pass one with a stubbed protocol.
    ///   - readKey: Where the key comes from. By default the Keychain.
    public init(session: URLSession = .shared, readKey: @escaping @Sendable () -> String? = { YummaiKey.read() }) {
        self.session = session
        self.readKey = readKey
    }

    public func load(from: String, to: String) async throws -> YummaiResponse {
        guard let key = readKey(), !key.isEmpty else { throw YummaiError.notConfigured }
        let (data, response) = try await send(request(from: from, to: to, key: key))
        try Self.check(response)
        guard let decoded = try? JSONDecoder().decode(YummaiResponse.self, from: data) else { throw YummaiError.malformed }
        return decoded
    }

    /// Builds the GET request with the key in the header.
    private func request(from: String, to: String, key: String) -> URLRequest {
        var components = URLComponents(string: Self.endpoint)!
        components.queryItems = [URLQueryItem(name: "from", value: from), URLQueryItem(name: "to", value: to)]
        var request = URLRequest(url: components.url!, timeoutInterval: 60)
        request.httpMethod = "GET"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        return request
    }

    /// Sends the request and turns a transport failure into `.network`.
    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw YummaiError.network }
            return (data, http)
        } catch let error as YummaiError {
            throw error
        } catch {
            throw YummaiError.network
        }
    }

    /// Only status 200 passes. The other codes are mapped as the guide lists them.
    static func check(_ response: HTTPURLResponse) throws {
        switch response.statusCode {
        case 200: return
        case 400: throw YummaiError.invalidRange
        case 401: throw YummaiError.unauthorized
        case 429: throw YummaiError.rateLimited(retryAfter: response.value(forHTTPHeaderField: "Retry-After").flatMap { Int($0) })
        default: throw YummaiError.server(status: response.statusCode)
        }
    }
}
