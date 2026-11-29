import Foundation

/// 1枚ごとの仕分け結果
enum Decision: String, Codable {
    case keep
    case delete
}

/// 端末内に保存する仕分け状態（写真そのものは保存しない。写真のIDだけ）
struct SavedState: Codable {
    /// PHAsset.localIdentifier → 仕分け結果
    var decisions: [String: Decision] = [:]
    /// 「もどる」で取り消せる直前の1枚
    var lastSortedID: String?
}

/// Application Support 内の JSON ファイルに保存する
enum StateFile {
    private static var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("sorting-state.json")
    }

    static func load() -> SavedState {
        guard let data = try? Data(contentsOf: url),
              let state = try? JSONDecoder().decode(SavedState.self, from: data) else {
            return SavedState()
        }
        return state
    }

    static func save(_ state: SavedState) {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(state)
            try data.write(to: url, options: .atomic)
        } catch {
            print("仕分け状態の保存に失敗: \(error)")
        }
    }
}
