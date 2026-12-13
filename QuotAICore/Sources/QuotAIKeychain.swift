import Foundation

/// Xcode Canvas previews run the real app process as their host (with
/// `XCODE_RUNNING_FOR_PREVIEWS=1`), so app startup — `@StateObject` stores,
/// polling, credential resolution — all executes inside the preview.
/// Secure stores check this first and no-op: the preview binary is not on
/// any Keychain item's ACL, so a read would prompt for the login password
/// on every rebuild, and a preview never needs real credentials anyway.
public enum PreviewEnvironment {
    public static var isRunningForPreviews: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}

/// Keychain item shape locked in Auth grilling — adapter stub for scaffold.
public enum QuotAIKeychain {
    public static let service = "dev.marotron.QuotAI"
    public static let account = "default"

    public struct Credentials: Codable, Equatable, Sendable {
        public var accessToken: String
        public var refreshToken: String
        public var cachedEmail: String?

        public init(accessToken: String, refreshToken: String, cachedEmail: String? = nil) {
            self.accessToken = accessToken
            self.refreshToken = refreshToken
            self.cachedEmail = cachedEmail
        }
    }
}
