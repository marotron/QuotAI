import Foundation

/// Per-instance dismissal of live panel notices: a notice the user dismissed
/// stays hidden (persisted as newline-joined signatures in `@AppStorage`),
/// while a later notice of the same kind with a different signature appears.
public enum PanelNoticeDismissals: Sendable {
    public static let storageKey = "dismissedPanelNotices"

    /// Signature for a notice defined by its visible text (auth, refresh
    /// failure, usage blocked). Newlines are flattened so a signature never
    /// breaks the newline-joined persisted set.
    public static func textNotice(kind: String, title: String, body: String) -> String {
        [kind, title, body].map(flattened).joined(separator: "|")
    }

    public static func discrepancy(_ event: CursorDiscrepancyEvent) -> String {
        textNotice(kind: "discrepancy", title: event.notificationSignature, body: "")
    }

    public static func midWindowReset(eventID: String) -> String {
        textNotice(kind: "midWindowReset", title: eventID, body: "")
    }

    /// The model-deal notice as shown: every currently active deal signature,
    /// sorted. A deal arriving later changes the signature and re-shows it.
    public static func modelDeals(signatures: [String]) -> String {
        textNotice(
            kind: "modelDeal",
            title: signatures.sorted().joined(separator: ","),
            body: ""
        )
    }

    public static func isDismissed(_ signature: String, dismissed: Set<String>) -> Bool {
        dismissed.contains(signature)
    }

    public static func adding(_ signature: String, to dismissed: Set<String>) -> Set<String> {
        dismissed.union([signature])
    }

    private static func flattened(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }
}
