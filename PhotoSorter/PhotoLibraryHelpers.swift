import Photos
import PhotosUI
import UIKit

/// 試作用の設定（仕様確認の結果でここを切り替える）
enum AppConfig {
    /// iCloud にだけある写真を表示するとき、iCloud からの取得を許可するか。
    /// 取得は写真フレームワーク（OS）が行い、このアプリ自体は通信しない。
    static let allowICloudDownload = true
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
