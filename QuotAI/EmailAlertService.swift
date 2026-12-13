import Foundation
import Network
import QuotAICore
import Security

/// SMTP email settings and Keychain password.
enum EmailAlertService {
    static let passwordAccount = "smtp-password"

    struct Config: Equatable {
        var host: String
        var port: Int
        var username: String
        var fromAddress: String
        var toAddress: String
        var useTLS: Bool
    }

    enum SendError: Error, LocalizedError {
        case missingPassword
        case missingConfig
        case smtp(String)

        var errorDescription: String? {
            switch self {
            case .missingPassword: return "SMTP password is not saved in Keychain."
            case .missingConfig: return "Fill in host, from, and to addresses."
            case .smtp(let message): return message
            }
        }
    }

    static func loadPassword() -> String? {
        guard !PreviewEnvironment.isRunningForPreviews else { return nil }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: QuotAIKeychain.service,
            kSecAttrAccount as String: passwordAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func savePassword(_ password: String) throws {
        guard !PreviewEnvironment.isRunningForPreviews else { return }
        let data = Data(password.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: QuotAIKeychain.service,
            kSecAttrAccount as String: passwordAccount,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let existing = SecItemCopyMatching(query as CFDictionary, nil)
        if existing == errSecSuccess {
            let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            guard status == errSecSuccess else { throw KeychainStore.StoreError.unexpectedStatus(status) }
        } else if existing == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let status = SecItemAdd(add as CFDictionary, nil)
            guard status == errSecSuccess else { throw KeychainStore.StoreError.unexpectedStatus(status) }
        } else {
            throw KeychainStore.StoreError.unexpectedStatus(existing)
        }
    }

    static func validate(config: Config, subject: String) throws -> NWEndpoint.Port {
        guard !config.host.isEmpty, !config.fromAddress.isEmpty, !config.toAddress.isEmpty else {
            throw SendError.missingConfig
        }
        guard let rawPort = UInt16(exactly: config.port), rawPort != 0,
              let port = NWEndpoint.Port(rawValue: rawPort) else {
            throw SendError.smtp("Enter an SMTP port from 1 to 65535.")
        }
        guard config.useTLS else {
            throw SendError.smtp("Enable implicit TLS (usually port 465). STARTTLS is unavailable.")
        }

        let forbiddenAddressCharacters = CharacterSet.controlCharacters
            .union(.newlines)
            .union(CharacterSet(charactersIn: "<>"))
        guard config.fromAddress.rangeOfCharacter(from: forbiddenAddressCharacters) == nil,
              config.toAddress.rangeOfCharacter(from: forbiddenAddressCharacters) == nil,
              subject.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else {
            throw SendError.smtp("Enter valid SMTP addresses and a single-line subject.")
        }
        return port
    }

    static func send(config: Config, subject: String, body: String) async throws {
        let port = try validate(config: config, subject: subject)
        guard let password = loadPassword(), !password.isEmpty else {
            throw SendError.missingPassword
        }
        let connection = NWConnection(host: NWEndpoint.Host(config.host), port: port, using: .tls)
        let transport = SMTPTransport(connection: connection)
        defer { connection.cancel() }

        try await withTaskCancellationHandler {
            try await transport.start()
            try await transport.expect([220], stage: "greeting")

            try await transport.command("EHLO quotai.local", expecting: [250], stage: "EHLO")
            try await transport.command("AUTH LOGIN", expecting: [334], stage: "AUTH LOGIN")
            let username = config.username.isEmpty ? config.fromAddress : config.username
            try await transport.command(Data(username.utf8).base64EncodedString(), expecting: [334], stage: "username")
            try await transport.command(Data(password.utf8).base64EncodedString(), expecting: [235], stage: "authentication")

            try await transport.command("MAIL FROM:<\(config.fromAddress)>", expecting: [250], stage: "sender")
            try await transport.command("RCPT TO:<\(config.toAddress)>", expecting: [250, 251, 252], stage: "recipient")
            try await transport.command("DATA", expecting: [354], stage: "DATA")

            let message = [
                "From: \(config.fromAddress)",
                "To: \(config.toAddress)",
                "Subject: \(subject)",
                "Content-Type: text/plain; charset=utf-8",
                "",
                smtpBody(body),
                ".",
                "",
            ].joined(separator: "\r\n")
            try await transport.write(message, stage: "message upload")
            try await transport.expect([250], stage: "message acceptance")

            // The message has been accepted. A slow or failed QUIT cannot undo that.
            try? await transport.write("QUIT\r\n", stage: "QUIT", timeout: .seconds(2))
        } onCancel: {
            connection.cancel()
        }
    }

    static func smtpBody(_ body: String) -> String {
        body.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
            .map { $0.hasPrefix(".") ? "." + $0 : $0 }
            .joined(separator: "\r\n")
    }
}

/// Parses complete SMTP replies and retains any bytes belonging to a later reply.
struct SMTPReplyBuffer {
    private var unread = Data()
    private var multilineCode: Int?
    private var replyBytes = 0

    mutating func append(_ bytes: Data) {
        unread.append(bytes)
    }

    mutating func nextCode() throws -> Int? {
        while let lineEnd = unread.firstIndex(of: 0x0A) {
            let length = unread.distance(from: unread.startIndex, to: lineEnd)
            replyBytes += length + 1
            guard replyBytes <= 65_536, (4...511).contains(length) else { throw malformedReply }
            let line = Array(unread.prefix(length))
            unread.removeFirst(length + 1)
            guard line.last == 0x0D, line.prefix(3).allSatisfy({ (0x30...0x39).contains($0) }) else {
                throw malformedReply
            }

            let code = Int(line[0] - 0x30) * 100 + Int(line[1] - 0x30) * 10 + Int(line[2] - 0x30)
            let separator = line[3]
            guard (200...599).contains(code), multilineCode == nil || multilineCode == code,
                  separator == 0x20 || separator == 0x2D || length == 4 else {
                throw malformedReply
            }
            if separator == 0x2D {
                multilineCode = code
            } else {
                multilineCode = nil
                replyBytes = 0
                return code
            }
        }
        guard unread.count < 512, replyBytes + unread.count < 65_536 else { throw malformedReply }
        return nil
    }

    private var malformedReply: EmailAlertService.SendError {
        .smtp("The SMTP server sent an invalid or oversized reply.")
    }
}

private actor SMTPTransport {
    private let connection: NWConnection
    private var replies = SMTPReplyBuffer()

    init(connection: NWConnection) {
        self.connection = connection
    }

    func start() async throws {
        try await withDeadline(stage: "connection", timeout: .seconds(30)) { [connection] in
            try Task.checkCancellation()
            let ready = AsyncThrowingStream<Void, Error> { stream in
                connection.stateUpdateHandler = { state in
                    switch state {
                    case .ready:
                        stream.yield(())
                        stream.finish()
                    case .failed(let error):
                        stream.finish(throwing: error)
                    case .cancelled:
                        stream.finish(throwing: CancellationError())
                    default:
                        break
                    }
                }
                connection.start(queue: DispatchQueue(label: "dev.marotron.QuotAI.smtp"))
            }
            var updates = ready.makeAsyncIterator()
            guard try await updates.next() != nil else { throw CancellationError() }
        }
    }

    func command(_ line: String, expecting codes: [Int], stage: String) async throws {
        try await write(line + "\r\n", stage: stage)
        try await expect(codes, stage: stage)
    }

    func expect(_ codes: [Int], stage: String) async throws {
        let code = try await withDeadline(stage: stage, timeout: .seconds(30)) {
            try await self.readReply()
        }
        guard codes.contains(code) else {
            throw EmailAlertService.SendError.smtp("SMTP \(stage) failed (server reply \(code)).")
        }
    }

    func write(_ text: String, stage: String, timeout: Duration = .seconds(30)) async throws {
        try await withDeadline(stage: stage, timeout: timeout) { [connection] in
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                connection.send(content: Data(text.utf8), completion: .contentProcessed { error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume()
                    }
                })
            }
        }
    }

    private func readReply() async throws -> Int {
        while true {
            if let code = try replies.nextCode() { return code }
            let data = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, _, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else if let data, !data.isEmpty {
                        continuation.resume(returning: data)
                    } else {
                        continuation.resume(throwing: EmailAlertService.SendError.smtp("The SMTP server closed the connection."))
                    }
                }
            }
            replies.append(data)
        }
    }

    private func withDeadline<T: Sendable>(
        stage: String, timeout: Duration, operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask(operation: operation)
            group.addTask {
                try await Task.sleep(for: timeout)
                throw EmailAlertService.SendError.smtp("SMTP \(stage) timed out.")
            }

            defer { group.cancelAll() }
            do {
                guard let result = try await group.next() else { throw CancellationError() }
                return result
            } catch {
                // Cancel the pending Network operation before the group waits for it.
                connection.cancel()
                throw error
            }
        }
    }
}
