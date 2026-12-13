import Foundation
import QuotAICore
import Security

/// Electron safeStorage password Cursor keeps for sealed editor tokens.
enum CursorSafeStorageKey {
    static let service = "Cursor Safe Storage"
    static let account = "Cursor Key"

    /// Keychain password used to open `cursor-safe-storage:v1:` cells.
    static func readPassword() throws -> String? {
        guard !PreviewEnvironment.isRunningForPreviews else { return nil }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainStore.StoreError(status: status) }
        guard let data = item as? Data,
              let password = String(data: data, encoding: .utf8), !password.isEmpty
        else {
            throw KeychainStore.StoreError.invalidData
        }
        return password
    }
}
