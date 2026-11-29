import Photos
import SwiftUI

/// 仕分けの状態と写真ライブラリをまとめて管理する
@MainActor
final class SortingStore: ObservableObject {
    @Published private(set) var authorization = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published private(set) var isLoading = true
    @Published private(set) var totalCount = 0
    @Published private(set) var sortedCount = 0
    @Published private(set) var candidateIDs: [String] = []
    @Published private(set) var currentAsset: PHAsset?
    @Published private(set) var canUndo = false
    @Published private(set) var sizes: [String: SizeInfo] = [:]

    private var fetchResult: PHFetchResult<PHAsset>?
    private var orderedIDs: [String] = []
    private var indexByID: [String: Int] = [:]
    private var state = StateFile.load()
    private var currentID: String?
    private var changeObserver: LibraryChangeObserver?
    private var reloadTask: Task<Void, Never>?

    var isAuthorized: Bool { authorization == .authorized || authorization == .limited }
    var isLimited: Bool { authorization == .limited }

    // MARK: - 起動・読み込み

    func start() async {
        if authorization == .notDetermined {
            authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        }
        guard isAuthorized else { return }
        if changeObserver == nil {
            let observer = LibraryChangeObserver(store: self)
            PHPhotoLibrary.shared().register(observer)
            changeObserver = observer
        }
        await reload()
    }

    /// 設定アプリから戻ってきたときなどに許可状態を確認し直す
    func refreshAuthorization() async {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status != authorization else { return }
        authorization = status
        if isAuthorized { await start() }
    }

    /// ライブラリの変更通知は連続で来ることがあるので、少し待ってからまとめて読み直す
    func scheduleReload() {
        reloadTask?.cancel()
        reloadTask = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await self.reload()
        }
    }

    /// 写真（動画を除く）を作成日時の古い順に取得する
    func reload() async {
        let box = await Task.detached(priority: .userInitiated) { () -> UncheckedBox<(PHFetchResult<PHAsset>, [String])> in
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
            let result = PHAsset.fetchAssets(with: .image, options: options)
            var ids: [String] = []
            ids.reserveCapacity(result.count)
            result.enumerateObjects { asset, _, _ in ids.append(asset.localIdentifier) }
            return UncheckedBox((result, ids))
        }.value
        let (result, ids) = box.value

        fetchResult = result
        orderedIDs = ids
        indexByID = Dictionary(ids.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        totalCount = ids.count

        // 表示中の写真がまだ未仕分けで存在するなら、そのまま続ける
        let stillShowing = currentID.map { indexByID[$0] != nil && state.decisions[$0] == nil } ?? false
        if !stillShowing {
            currentID = firstUnsortedID()
        }
        refreshDerived()
        computeSizes(for: candidateIDs.filter { sizes[$0] == nil })
        isLoading = false
    }

    func asset(for id: String) -> PHAsset? {
        guard let index = indexByID[id], let result = fetchResult, index < result.count else { return nil }
        return result.object(at: index)
    }

    // MARK: - 仕分け

    func decide(_ decision: Decision) {
        guard let id = currentID else { return }
        state.decisions[id] = decision
        state.lastSortedID = id
        StateFile.save(state)
        currentID = firstUnsortedID()
        refreshDerived()
        if decision == .delete { computeSizes(for: [id]) }
    }

    /// 直前の1枚だけ仕分けを取り消す
    func undo() {
        guard canUndo, let id = state.lastSortedID else { return }
        state.decisions[id] = nil
        state.lastSortedID = nil
        StateFile.save(state)
        currentID = id
        refreshDerived()
    }

    /// 確認画面で候補から外す（「残す」として扱う）
    func removeFromCandidates(_ id: String) {
        guard state.decisions[id] == .delete else { return }
        state.decisions[id] = .keep
        StateFile.save(state)
        refreshDerived()
    }

    /// 削除候補を写真ライブラリから削除する。OS の確認ダイアログが出る。
    /// 失敗時はエラーメッセージを返す（ユーザーがキャンセルした場合は nil）。
    func deleteCandidates() async -> String? {
        let ids = candidateIDs
        guard !ids.isEmpty else { return nil }
        let assets = UncheckedBox(PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil))
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets.value)
            }
        } catch {
            if let photosError = error as? PHPhotosError, photosError.code == .userCancelled {
                return nil
            }
            return error.localizedDescription
        }
        for id in ids {
            state.decisions[id] = nil
            sizes[id] = nil
        }
        if let last = state.lastSortedID, ids.contains(last) {
            state.lastSortedID = nil
        }
        StateFile.save(state)
        await reload()
        return nil
    }

    // MARK: - 表示用

    /// 例：「削除候補 5枚・合計23.4MB」
    var candidateSummary: String {
        let count = candidateIDs.count
        guard count > 0 else { return "削除候補 0枚" }
        var total: Int64 = 0
        for id in candidateIDs {
            switch sizes[id] {
            case .known(let bytes): total += bytes
            case .unknown: return "削除候補 \(count)枚（容量不明）"
            case nil: return "削除候補 \(count)枚（容量を計算中）"
            }
        }
        return "削除候補 \(count)枚・合計\(AssetSize.formatMB(total))"
    }

    // MARK: - 内部処理

    private func firstUnsortedID() -> String? {
        orderedIDs.first { state.decisions[$0] == nil }
    }

    /// 枚数・候補一覧など、表示に使う値をまとめて計算し直す。
    /// 数えるのは「今ライブラリに存在して、このアプリから見える写真」だけ。
    private func refreshDerived() {
        var sorted = 0
        var candidates: [String] = []
        for id in orderedIDs {
            guard let decision = state.decisions[id] else { continue }
            sorted += 1
            if decision == .delete { candidates.append(id) }
        }
        sortedCount = sorted
        candidateIDs = candidates
        currentAsset = currentID.flatMap { asset(for: $0) }
        if let last = state.lastSortedID {
            canUndo = indexByID[last] != nil && state.decisions[last] != nil
        } else {
            canUndo = false
        }
    }

    private func computeSizes(for ids: [String]) {
        guard !ids.isEmpty else { return }
        let store = self
        Task.detached(priority: .utility) {
            var result: [String: SizeInfo] = [:]
            let fetched = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
            fetched.enumerateObjects { asset, _, _ in
                if let bytes = AssetSize.bytes(of: asset) {
                    result[asset.localIdentifier] = .known(bytes)
                } else {
                    result[asset.localIdentifier] = .unknown
                }
            }
            for id in ids where result[id] == nil {
                result[id] = .unknown
            }
            let finished = result
            await store.mergeSizes(finished)
        }
    }

    private func mergeSizes(_ newSizes: [String: SizeInfo]) {
        sizes.merge(newSizes) { _, new in new }
    }
}
