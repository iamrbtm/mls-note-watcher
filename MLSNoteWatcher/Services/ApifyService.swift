import Foundation
import OSLog

protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

extension URLSession: HTTPClient {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await self.data(for: request, delegate: nil)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ApifyServiceError.invalidResponse
        }
        return (data, httpResponse)
    }
}

enum ApifyServiceError: Error, Equatable, LocalizedError {
    case invalidResponse
    case authenticationFailed
    case requestFailed(Int)
    case invalidRequestURL

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Apify returned an invalid response."
        case .authenticationFailed:
            return "Apify authentication failed. Check the API token in Settings."
        case let .requestFailed(statusCode):
            return "Apify request failed with HTTP \(statusCode)."
        case .invalidRequestURL:
            return "The Apify request URL could not be created."
        }
    }
}

struct ApifyService: PropertyResolving {
    private let apiToken: String
    private let httpClient: HTTPClient
    private let logger = Logger(subsystem: "com.jeremyguill.MLSNoteWatcher", category: "ApifyService")

    init(apiToken: String, httpClient: HTTPClient = URLSession.shared) {
        self.apiToken = apiToken
        self.httpClient = httpClient
    }

    func resolve(mlsNumber: String) async throws -> PropertyListing? {
        let request = try makeRequest(mlsNumber: mlsNumber)
        logger.info("Starting Apify Realtracs lookup for MLS \(mlsNumber, privacy: .public)")

        let (data, response) = try await httpClient.data(for: request)

        switch response.statusCode {
        case 200..<300:
            return try ApifyListingDecoder.decodeExactListing(from: data, mlsNumber: mlsNumber)
        case 401, 403:
            throw ApifyServiceError.authenticationFailed
        default:
            throw ApifyServiceError.requestFailed(response.statusCode)
        }
    }

    private func makeRequest(mlsNumber: String) throws -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.apify.com"
        components.path = "/v2/acts/getdataforme~realtracs-discovery-parser-spider/run-sync-get-dataset-items"

        guard let url = components.url else {
            throw ApifyServiceError.invalidRequestURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 120
        request.httpBody = try JSONEncoder().encode(
            ApifyActorInput(Urls: [realtracsSearchURL(mlsNumber: mlsNumber).absoluteString])
        )
        return request
    }

    private func realtracsSearchURL(mlsNumber: String) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "www.realtracs.com"
        components.path = "/listings/search"
        components.queryItems = [URLQueryItem(name: "mlsNumbers", value: mlsNumber)]
        return components.url!
    }
}

private struct ApifyActorInput: Encodable {
    let Urls: [String]
}
