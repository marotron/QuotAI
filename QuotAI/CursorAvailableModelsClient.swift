import Foundation
import QuotAICore

/// Bounded, fail-silent read of the Cursor picker catalog. This is picker
/// metadata only — it never runs a model or consumes quota.
enum CursorAvailableModelsClient {
    /// The request flags Cursor's own picker sends (minus user-added models,
    /// which only echo back BYOK entries the snapshot ignores as hidden/extra).
    static func requestBody() -> [String: Any] {
        [
            "isNightly": false,
            "excludeMaxNamedModels": true,
            "additionalModelNames": [String](),
            "useModelParameters": true,
            "useReactModelPicker": true,
        ]
    }

    static func fetch(
        accessToken: String, session: URLSession = .shared
    ) async throws -> [CursorCatalogModel] {
        var request = URLRequest(
            url: URL(string: "https://api2.cursor.sh/aiserver.v1.AiService/AvailableModels")!
        )
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("1", forHTTPHeaderField: "Connect-Protocol-Version")
        request.timeoutInterval = 20
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody())

        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200,
              data.count <= CursorAvailableModels.maxPayloadBytes
        else { throw CocoaError(.fileReadUnknown) }
        return try CursorAvailableModels.parse(data)
    }
}
