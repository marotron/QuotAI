import Foundation
import QuotAICore

enum HistoryPreviewSnapshot {
    static func readSnapshot() throws -> (store: PaceHistorySampleStore, accountID: String?) {
        let live = PaceHistorySampleStore.defaultFileURL
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let copy = folder.appendingPathComponent(live.lastPathComponent)
        try FileManager.default.copyItem(at: live, to: copy)
        let archive = live.deletingLastPathComponent().appendingPathComponent("pace-history-archive.json")
        if FileManager.default.fileExists(atPath: archive.path) {
            try FileManager.default.copyItem(at: archive, to: folder.appendingPathComponent(archive.lastPathComponent))
        }
        let store = PaceHistorySampleStore(fileURL: copy)
        let saved = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: copy)).samples
        // Select the newest saved Codex account without opening the Keychain.
        let account = saved.filter {
            if case .codex = $0.meterId { return true }
            return false
        }.max { $0.timestamp < $1.timestamp }?.accountID
        return (store, account)
    }

    private struct Snapshot: Decodable { let samples: [PaceHistorySample] }
}
