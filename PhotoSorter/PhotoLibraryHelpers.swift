import Photos
import PhotosUI
import UIKit

/// 試作用の設定（仕様確認の結果でここを切り替える）
enum AppConfig {
    /// iCloud にだけある写真を表示するとき、iCloud からの取得を許可するか。
    /// 取得は写真フレームワーク（OS）が行い、このアプリ自体は通信しない。
    static let allowICloudDownload = true
}

/// 写真1枚の容量
enum SizeInfo: Equatable {
    case known(Int64)
    case unknown
}

enum AssetSize {
    /// 写真に含まれる全リソース（元画像・編集後画像・Live Photo の動画など）の合計バイト数。
    /// 1つでも取れないものがあれば推定せず nil を返す。
    /// 注意：fileSize は PHAssetResource の公開APIではない（KVCで読む）。
    /// キーが無い場合はクラッシュしないよう事前に確認し、「容量不明」扱いにする。
    static func bytes(of asset: PHAsset) -> Int64? {
        let resources = PHAssetResource.assetResources(for: asset)
        guard !resources.isEmpty else { return nil }
        let selector = NSSelectorFromString("fileSize")
        var total: Int64 = 0
        for resource in resources {
            guard resource.responds(to: selector),
                  let number = resource.value(forKey: "fileSize") as? NSNumber else {
                return nil
            }
            total += number.int64Value
        }
        return total
    }

    /// 1MB = 1,000,000 バイト（iPhone の設定アプリと同じ十進表記）
    static func formatMB(_ bytes: Int64) -> String {
        String(format: "%.1fMB", Double(bytes) / 1_000_000)
    }
}

/// 画像の読み込み。低画質→高画質の順に届くので AsyncStream で流す
final class ImageLoader {
    static let shared = ImageLoader()
    private let manager = PHCachingImageManager()

    func images(for asset: PHAsset,
                targetSize: CGSize,
                contentMode: PHImageContentMode) -> AsyncStream<UIImage> {
        let manager = self.manager
        return AsyncStream { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .opportunistic
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = AppConfig.allowICloudDownload

            let requestID = manager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: contentMode,
                options: options
            ) { image, info in
                if let image {
                    continuation.yield(image)
                }
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if !isDegraded {
                    continuation.finish()
                }
            }
            continuation.onTermination = { _ in
                manager.cancelImageRequest(requestID)
            }
        }
    }
}

/// 写真ライブラリの変更（削除・追加・制限付きアクセスの選択変更）を受け取る
final class LibraryChangeObserver: NSObject, PHPhotoLibraryChangeObserver {
    private weak var store: SortingStore?

    init(store: SortingStore) {
        self.store = store
    }

    func photoLibraryDidChange(_ changeInstance: PHChange) {
        let store = self.store
        Task { @MainActor in
            store?.scheduleReload()
        }
    }
}

/// スレッドをまたいで渡すための入れ物（PhotoKit のオブジェクトは読み取り専用で使う）
final class UncheckedBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

/// 制限付きアクセス時に「表示する写真を選び直す」画面を出す
@MainActor
func presentLimitedLibraryPicker() {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let activeScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    guard let scene = activeScene,
          var top = scene.keyWindow?.rootViewController else { return }
    while let presented = top.presentedViewController {
        top = presented
    }
    PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top)
}
