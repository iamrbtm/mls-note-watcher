import Foundation
import Security

protocol CredentialStoring {
    func saveToken(_ token: String) throws
    func readToken() throws -> String?
    func deleteToken() throws
    func hasToken() throws -> Bool
}

struct KeychainService: CredentialStoring {
    private let service: String
    private let account: String

    init(
        service: String = "com.jeremyguill.MLSNoteWatcher",
        account: String = "apify-api-token"
    ) {
        self.service = service
        self.account = account
    }

    func saveToken(_ token: String) throws {
        let data = Data(token.utf8)
        try deleteToken(ignoringMissing: true)

        var query = baseQuery()
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unhandledStatus(status)
        }
    }

    func readToken() throws -> String? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecItemNotFound {
            return nil
        }

        guard status == errSecSuccess else {
            throw KeychainError.unhandledStatus(status)
        }

        guard let data = item as? Data else {
            throw KeychainError.invalidData
        }

        return String(data: data, encoding: .utf8)
    }

    func deleteToken() throws {
        try deleteToken(ignoringMissing: false)
    }

    func hasToken() throws -> Bool {
        try readToken() != nil
    }

    private func deleteToken(ignoringMissing: Bool) throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        if status == errSecSuccess || (ignoringMissing && status == errSecItemNotFound) || status == errSecItemNotFound {
            return
        }
        throw KeychainError.unhandledStatus(status)
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

enum KeychainError: Error, Equatable, LocalizedError {
    case invalidData
    case unhandledStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .invalidData:
            return "The stored Apify token could not be read."
        case let .unhandledStatus(status):
            return "Keychain operation failed with status \(status)."
        }
    }
}

