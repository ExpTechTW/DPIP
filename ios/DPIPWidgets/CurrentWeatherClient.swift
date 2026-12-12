import Foundation

enum CurrentWeatherClientError: Error, Equatable {
    case invalidCoordinate
    case invalidURL
    case invalidResponse
    case httpStatus(Int)
    case responseTooLarge
}

struct CurrentWeatherClient: Sendable {
    private static let scheme = "https"
    private static let host = "api.core-tnn1.exptech.dev"
    private static let realtimePath = "/api/v5/meteor/weather/realtime"

    private static let requestTimeout: TimeInterval = 6
    private static let maximumResponseSize = 128 * 1024

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func makeURL(latitude: Double, longitude: Double) throws -> URL {
        guard latitude.isFinite,
              longitude.isFinite,
              (-90.0...90.0).contains(latitude),
              (-180.0...180.0).contains(longitude)
        else {
            throw CurrentWeatherClientError.invalidCoordinate
        }

        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = Self.host
        components.path = "\(Self.realtimePath)/\(latitude),\(longitude)"

        guard let url = components.url else {
            throw CurrentWeatherClientError.invalidURL
        }

        return url
    }

    func fetch(
        latitude: Double,
        longitude: Double
    ) async throws -> CurrentWeatherRemoteDTO? {
        let url = try makeURL(
            latitude: latitude,
            longitude: longitude
        )

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = Self.requestTimeout

        let (data, response) = try await WeatherWidgetResponse.load(request, in: session, limit: Self.maximumResponseSize)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw CurrentWeatherClientError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            if let retry = WeatherWidgetRetryAfter(httpResponse) { throw retry }
            throw CurrentWeatherClientError.httpStatus(
                httpResponse.statusCode
            )
        }

        guard data.count <= Self.maximumResponseSize else {
            throw CurrentWeatherClientError.responseTooLarge
        }

        let jsonObject = try JSONSerialization.jsonObject(with: data)

        if let object = jsonObject as? [String: Any],
           object.isEmpty {
            return nil
        }

        return try JSONDecoder().decode(
            CurrentWeatherRemoteDTO.self,
            from: data
        )
    }
}

/// A per-task delegate keeps the status even if the server never finishes
/// its error body. Only didComplete releases the transport's flight permit.
/// The session serializes callbacks for this task.
final class WeatherWidgetResponse: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let limit: Int
    private let lock = NSLock()
    private weak var active: URLSessionDataTask?
    private var data = Data()
    private var response: URLResponse?
    private var completion: CheckedContinuation<(Data, URLResponse), Error>?

    private init(limit: Int) { self.limit = limit }

    static func load(_ request: URLRequest, in session: URLSession, limit: Int) async throws -> (Data, URLResponse) {
        let receiver = WeatherWidgetResponse(limit: limit)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                receiver.lock.withLock {
                    guard !Task.isCancelled else {
                        continuation.resume(throwing: CancellationError())
                        return
                    }
                    let task = session.dataTask(with: request)
                    receiver.completion = continuation
                    receiver.active = task
                    task.delegate = receiver
                    task.resume()
                }
            }
        } onCancel: {
            receiver.lock.withLock { receiver.active }?.cancel()
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        self.response = response
        completionHandler((response as? HTTPURLResponse)?.statusCode == 200 ? .allow : .cancel)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
        guard data.count <= limit else { return }
        data.append(chunk.prefix(limit + 1 - data.count))
        if data.count > limit { dataTask.cancel() }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        defer { completion = nil }
        if let response = response ?? task.response,
           (response as? HTTPURLResponse)?.statusCode != 200 || data.count > limit || error == nil {
            completion?.resume(returning: (data, response))
        } else {
            completion?.resume(throwing: error ?? URLError(.badServerResponse))
        }
    }
}
