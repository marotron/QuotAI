import Foundation
import QuotAICore
import Security

enum KeychainStore {
    enum StoreError: Error {
        case accessDenied
        case unexpectedStatus(OSStatus)
        case invalidData

        init(status: OSStatus) {
            switch status {
            case errSecAuthFailed, errSecInteractionNotAllowed, errSecUserCanceled:
                self = .accessDenied
            default:
                self = .unexpectedStatus(status)
            }
        }
    }

    static func load() throws -> QuotAIKeychain.Credentials? {
        guard !PreviewEnvironment.isRunningForPreviews else { return nil }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: QuotAIKeychain.service,
            kSecAttrAccount as String: QuotAIKeychain.account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw StoreError(status: status) }
        guard let data = item as? Data else { throw StoreError.invalidData }
        do {
            return try JSONDecoder().decode(QuotAIKeychain.Credentials.self, from: data)
        } catch {
            throw StoreError.invalidData
        }
    }

    static func save(_ credentials: QuotAIKeychain.Credentials) throws {
        guard !PreviewEnvironment.isRunningForPreviews else { return }
        let data = try JSONEncoder().encode(credentials)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: QuotAIKeychain.service,
            kSecAttrAccount as String: QuotAIKeychain.account,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = query.merging(attributes) { _, value in value }
            status = SecItemAdd(item as CFDictionary, nil)
            if status == errSecDuplicateItem {
                status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            }
        }
        guard status == errSecSuccess else { throw StoreError(status: status) }
    }
}
