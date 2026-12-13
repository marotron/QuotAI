import Foundation
import XCTest

final class SMTPTests: XCTestCase {
    func testPortAndHeaderValidationRunsBeforeKeychainAccess() async {
        var config = EmailAlertService.Config(
            host: "smtp.example.invalid", port: 465, username: "",
            fromAddress: "sender@example.invalid", toAddress: "recipient@example.invalid", useTLS: true
        )
        for invalidPort in [-1, 0, 65_536] {
            config.port = invalidPort
            do {
                try await EmailAlertService.send(config: config, subject: "Test", body: "")
                XCTFail("Expected invalid port to fail")
            } catch {
                XCTAssertEqual(error.localizedDescription, "Enter an SMTP port from 1 to 65535.")
            }
        }
        config.port = 65_535
        XCTAssertNoThrow(try EmailAlertService.validate(config: config, subject: "Test"))
        XCTAssertThrowsError(try EmailAlertService.validate(config: config, subject: "First\nSecond"))
        config.fromAddress.append("\r\n")
        XCTAssertThrowsError(try EmailAlertService.validate(config: config, subject: "Test"))
    }

    func testCompleteMultilineReplyCanSpanReadsAndPreservesFollowingReply() throws {
        var replies = SMTPReplyBuffer()
        replies.append(Data("250-first\r\n250 la".utf8))
        XCTAssertNil(try replies.nextCode())
        replies.append(Data("st\r\n334\r\n".utf8))
        XCTAssertEqual(try replies.nextCode(), 250)
        XCTAssertEqual(try replies.nextCode(), 334)
        XCTAssertNil(try replies.nextCode())
    }

    func testInvalidMultilineReplyAndOversizedLineAreRejected() {
        var inconsistent = SMTPReplyBuffer()
        inconsistent.append(Data("250-first\r\n251 last\r\n".utf8))
        XCTAssertThrowsError(try inconsistent.nextCode())

        var oversized = SMTPReplyBuffer()
        oversized.append(Data(("250 " + String(repeating: "x", count: 508)).utf8))
        XCTAssertThrowsError(try oversized.nextCode())
    }

    func testBodyNormalizesLineEndingsAndEscapesLeadingDots() {
        XCTAssertEqual(EmailAlertService.smtpBody("One\n.Two\r.\r\nThree"), "One\r\n..Two\r\n..\r\nThree")
    }
}
