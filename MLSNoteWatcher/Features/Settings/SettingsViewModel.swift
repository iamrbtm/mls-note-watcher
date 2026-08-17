import Foundation
import SwiftUI

@MainActor
protocol ApifyConnectionTesting {
    func testConnection(apiToken: String) async throws
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var tokenInput = ""
    @Published private(set) var hasToken = false
    @Published private(set) var isWorking = false
    @Published var statusMessage = ""

    private let credentialStore: CredentialStoring
    private let connectionTester: ApifyConnectionTesting

    init(
        credentialStore: CredentialStoring = KeychainService(),
        connectionTester: ApifyConnectionTesting = ApifyUserConnectionTester()
    ) {
        self.credentialStore = credentialStore
        self.connectionTester = connectionTester
    }

    func load() async {
        do {
            hasToken = try credentialStore.hasToken()
            statusMessage = hasToken ? "Apify token is stored in Keychain." : "Apify token required."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func saveToken() async {
        let token = tokenInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            statusMessage = "Enter an Apify API token."
            return
        }

        isWorking = true
        defer { isWorking = false }

        do {
            try credentialStore.saveToken(token)
            tokenInput = ""
            hasToken = true
            statusMessage = "Apify token saved in Keychain."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func testConnection() async {
        isWorking = true
        defer { isWorking = false }

        do {
            let token = try tokenForConnectionTest()
            try await connectionTester.testConnection(apiToken: token)
            statusMessage = "Apify connection succeeded."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func removeToken() async {
        isWorking = true
        defer { isWorking = false }

        do {
            try credentialStore.deleteToken()
            tokenInput = ""
            hasToken = false
            statusMessage = "Apify token removed."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func tokenForConnectionTest() throws -> String {
        let typedToken = tokenInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !typedToken.isEmpty {
            return typedToken
        }

        if let storedToken = try credentialStore.readToken(), !storedToken.isEmpty {
            return storedToken
        }

        throw SettingsError.missingToken
    }
}

enum SettingsError: Error, LocalizedError {
    case missingToken

    var errorDescription: String? {
        "Enter or save an Apify API token before testing the connection."
    }
}

struct ApifyUserConnectionTester: ApifyConnectionTesting {
    private let httpClient: HTTPClient

    init(httpClient: HTTPClient = URLSession.shared) {
        self.httpClient = httpClient
    }

    func testConnection(apiToken: String) async throws {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.apify.com"
        components.path = "/v2/users/me"

        guard let url = components.url else {
            throw ApifyServiceError.invalidRequestURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await httpClient.data(for: request)
        switch response.statusCode {
        case 200..<300:
            return
        case 401, 403:
            throw ApifyServiceError.authenticationFailed
        default:
            throw ApifyServiceError.requestFailed(response.statusCode)
        }
    }
}
