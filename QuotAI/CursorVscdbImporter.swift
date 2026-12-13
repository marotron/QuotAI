import Foundation
import QuotAICore
import SQLite3

enum CursorVscdbImporter {
    enum ImportError: Error, Equatable {
        case databaseUnavailable
        case unreadableSession
    }

    static var defaultDatabaseURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Cursor/User/globalStorage/state.vscdb")
    }

    static func importCredentials(
        from databaseURL: URL = defaultDatabaseURL,
        readPassword: () throws -> String? = CursorSafeStorageKey.readPassword
    ) throws -> QuotAIKeychain.Credentials? {
        guard !PreviewEnvironment.isRunningForPreviews,
              FileManager.default.fileExists(atPath: databaseURL.path) else { return nil }

        let values = try readSession(from: databaseURL)
        guard let access = values["cursorAuth/accessToken"], let refresh = values["cursorAuth/refreshToken"] else {
            return nil
        }
        let password: String?
        if CursorSealedToken.isSealed(access) || CursorSealedToken.isSealed(refresh) {
            guard let safeStoragePassword = try readPassword() else { throw ImportError.unreadableSession }
            password = safeStoragePassword
        } else {
            password = nil
        }

        return try QuotAIKeychain.Credentials(
            accessToken: usableToken(access, password: password, open: CursorSealedToken.open),
            refreshToken: usableToken(refresh, password: password, open: CursorSealedToken.openRefreshToken),
            cachedEmail: values["cursorAuth/cachedEmail"]
        )
    }

    private static func readSession(from databaseURL: URL) throws -> [String: String] {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(databaseURL.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else {
            throw ImportError.databaseUnavailable
        }
        // Read the pair from one SQLite snapshot, in case Cursor rotates it during import.
        let query = """
            SELECT key, value FROM ItemTable
            WHERE key IN ('cursorAuth/accessToken', 'cursorAuth/refreshToken', 'cursorAuth/cachedEmail')
            """
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, query, -1, &stmt, nil) == SQLITE_OK else {
            throw ImportError.databaseUnavailable
        }

        var values: [String: String] = [:]
        var status = sqlite3_step(stmt)
        while status == SQLITE_ROW {
            if let key = sqlite3_column_text(stmt, 0), let raw = sqlite3_column_text(stmt, 1) {
                let value = String(cString: raw).trimmingCharacters(in: .whitespacesAndNewlines)
                if !value.isEmpty { values[String(cString: key)] = value }
            }
            status = sqlite3_step(stmt)
        }
        guard status == SQLITE_DONE else { throw ImportError.databaseUnavailable }
        return values
    }

    private static func usableToken(_ stored: String, password: String?, open: (String, String) -> String?) throws -> String {
        guard CursorSealedToken.isSealed(stored) else { return stored }
        guard let password, let token = open(stored, password) else {
            throw ImportError.unreadableSession
        }
        return token
    }
}
