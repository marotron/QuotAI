import SQLite3
import XCTest
@testable import QuotAICore

final class CursorSessionRecoveryTests: XCTestCase {
    private let stored = QuotAIKeychain.Credentials(accessToken: "stored", refreshToken: "old")
    private let editor = QuotAIKeychain.Credentials(accessToken: "imported", refreshToken: "fresh")

    @MainActor
    func testRejectedSavedSessionUsesAndValidatesImportEvenWhenSaveIsDenied() async throws {
        let stored = stored
        let editor = editor
        let importRead = expectation(description: "Editor session read")
        let save = expectation(description: "Verified editor session saved")
        var attempts: [QuotAIKeychain.Credentials] = []

        let recovery = CursorSessionRecovery()
        let result = try await recovery.fetch(
            forceReimport: false,
            load: { stored },
            importFromCursor: { importRead.fulfill(); return editor },
            save: { credentials in
                XCTAssertEqual(credentials, editor)
                save.fulfill()
                throw KeychainStore.StoreError.accessDenied
            }
        ) { credentials in
            attempts.append(credentials)
            if credentials == stored { throw CursorConnectClient.ClientError.refreshFailed }
            return self.result(credentials)
        }

        XCTAssertEqual(attempts, [stored, editor])
        XCTAssertEqual(result.credentials, editor)
        await fulfillment(of: [importRead, save], timeout: 1)

        let retry = try await recovery.fetch(
            forceReimport: false,
            load: { XCTFail("A verified in-memory session should take precedence"); return nil },
            importFromCursor: { XCTFail("A verified session needs no import"); return nil },
            save: { XCTAssertEqual($0, editor) }
        ) { credentials in
            XCTAssertEqual(credentials, editor)
            return self.result(credentials)
        }
        XCTAssertEqual(retry.credentials, editor)
    }

    @MainActor
    func testManualReauthTriesEditorFirstAndDoesNotRetrySameRejectedPair() async throws {
        let editor = editor
        let importRead = expectation(description: "Editor session read first")
        let storedRead = expectation(description: "Stored session read second")
        var attempts = 0

        do {
            _ = try await CursorSessionRecovery().fetch(
                forceReimport: true,
                load: {
                    storedRead.fulfill()
                    return QuotAIKeychain.Credentials(accessToken: editor.accessToken, refreshToken: editor.refreshToken)
                },
                importFromCursor: {
                    importRead.fulfill()
                    return editor
                },
                save: { _ in XCTFail("Rejected credentials must never be saved") }
            ) { _ in
                attempts += 1
                throw CursorConnectClient.ClientError.unauthorized
            }
            XCTFail("Expected sign-in rejection")
        } catch CursorSessionRecovery.Failure.rejectedSession {
            XCTAssertEqual(attempts, 1)
        }
        await fulfillment(of: [importRead, storedRead], timeout: 1, enforceOrder: true)
    }

    @MainActor
    func testMissingStoredPairPreservesEditorKeychainDenial() async throws {
        do {
            _ = try await CursorSessionRecovery().fetch(
                forceReimport: false,
                load: { nil },
                importFromCursor: { throw KeychainStore.StoreError.accessDenied },
                save: { _ in XCTFail("No session to save") }
            ) { credentials in
                XCTFail("No session to validate")
                return self.result(credentials)
            }
            XCTFail("Expected Keychain denial")
        } catch KeychainStore.StoreError.accessDenied {}
    }

    @MainActor
    func testUnchangedSavedPairSkipsEditorAndKeychainWrite() async throws {
        let stored = stored
        let result = try await CursorSessionRecovery().fetch(
            forceReimport: false,
            load: { stored },
            importFromCursor: { XCTFail("Valid saved pair needs no import"); return nil },
            save: { _ in XCTFail("Unchanged credentials need no write") }
        ) { self.result($0) }
        XCTAssertEqual(result.credentials, stored)
    }

    @MainActor
    func testSealedDatabasePairWithOpaqueRefreshTokenUsesOneSafeStorageRead() throws {
        let password = "test-only"
        let access = "eyJ0eXAiOiJKV1QifQ.eyJzdWIiOiJhY2Nlc3MifQ.example"
        let refresh = "test-only-opaque-refresh-token"
        let sealedAccess = try CursorSealedToken.seal(token: access, password: password)
        let sealedRefresh = try CursorSealedToken.seal(token: refresh, password: password)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("test state?#.vscdb")
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        let sql = """
            CREATE TABLE ItemTable (key TEXT PRIMARY KEY, value TEXT);
            INSERT INTO ItemTable VALUES ('cursorAuth/accessToken', '\(sealedAccess)'),
              ('cursorAuth/refreshToken', '\(sealedRefresh)'), ('cursorAuth/cachedEmail', 'test@example.invalid');
            """
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)

        var passwordReads = 0
        let credentials = try CursorVscdbImporter.importCredentials(from: url) {
            passwordReads += 1
            return password
        }
        XCTAssertEqual(passwordReads, 1)
        XCTAssertEqual(credentials, QuotAIKeychain.Credentials(
            accessToken: access, refreshToken: refresh, cachedEmail: "test@example.invalid"
        ))
        XCTAssertThrowsError(try CursorVscdbImporter.importCredentials(from: url) { nil }) { error in
            XCTAssertEqual(error as? CursorVscdbImporter.ImportError, .unreadableSession)
        }
    }

    private func result(_ credentials: QuotAIKeychain.Credentials) -> CursorConnectClient.FetchResult {
        CursorConnectClient.FetchResult(cursorModels: nil, otherModels: nil, grokBot: nil, credentials: credentials)
    }
}
