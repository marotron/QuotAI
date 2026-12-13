import QuotAICore

@MainActor
final class CursorSessionRecovery {
    private var unsavedCredentials: Credentials?

    func discardUnsavedCredentials() {
        unsavedCredentials = nil
    }

    typealias Credentials = QuotAIKeychain.Credentials

    enum Failure: Error {
        case noSession
        case rejectedSession
    }

    func fetch(
        forceReimport: Bool,
        load: @escaping @Sendable () throws -> Credentials? = { try KeychainStore.load() },
        importFromCursor: @escaping @Sendable () throws -> Credentials? = { try CursorVscdbImporter.importCredentials() },
        save: @escaping @Sendable (Credentials) throws -> Void = { try KeychainStore.save($0) },
        fetchMeters: (Credentials) async throws -> CursorConnectClient.FetchResult
    ) async throws -> CursorConnectClient.FetchResult {
        let pendingCredentials = unsavedCredentials
        let pending = (read: { @Sendable in pendingCredentials } as @Sendable () throws -> Credentials?, isEditor: false)
        let stored = (read: load, isEditor: false)
        let editor = (read: importFromCursor, isEditor: true)
        var rejected: Credentials?
        var accessDenied = false
        var sourceError: Error?

        for source in forceReimport ? [editor, pending, stored] : [pending, stored, editor] {
            let credentials: Credentials
            do {
                // SQLite and Security can block while Keychain waits for a response.
                guard let pair = try await Task.detached(priority: .userInitiated, operation: source.read).value,
                      !pair.accessToken.isEmpty, !pair.refreshToken.isEmpty,
                      !CursorSealedToken.isSealed(pair.accessToken), !CursorSealedToken.isSealed(pair.refreshToken)
                else { continue }
                credentials = pair
            } catch KeychainStore.StoreError.accessDenied {
                accessDenied = true
                continue
            } catch KeychainStore.StoreError.invalidData where !source.isEditor {
                continue
            } catch {
                if source.isEditor || sourceError == nil { sourceError = error }
                continue
            }

            if let rejected, rejected.accessToken == credentials.accessToken,
               rejected.refreshToken == credentials.refreshToken { continue }

            do {
                let result = try await fetchMeters(credentials)
                if source.isEditor || credentials == pendingCredentials || result.credentials != credentials {
                    let verified = result.credentials
                    // A failed Keychain write must not discard verified quota data.
                    let saved = await Task.detached(priority: .userInitiated) {
                        do {
                            try save(verified)
                            return true
                        } catch {
                            return false
                        }
                    }.value
                    unsavedCredentials = saved ? nil : verified
                }
                return result
            } catch CursorConnectClient.ClientError.unauthorized,
                    CursorConnectClient.ClientError.shouldLogout,
                    CursorConnectClient.ClientError.refreshFailed {
                if credentials == unsavedCredentials { unsavedCredentials = nil }
                rejected = credentials
            }
        }

        if accessDenied { throw KeychainStore.StoreError.accessDenied }
        if let sourceError { throw sourceError }
        throw rejected == nil ? Failure.noSession : Failure.rejectedSession
    }
}
