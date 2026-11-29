import Photos
import SwiftUI

/// PHAsset の画像を表示する（読み込み中はインジケーター）
struct AssetImageView: View {
    let asset: PHAsset
    let targetSize: CGSize
    var contentMode: ContentMode = .fit

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: asset.localIdentifier) {
            image = nil
            let mode: PHImageContentMode = contentMode == .fit ? .aspectFit : .aspectFill
            for await loaded in ImageLoader.shared.images(for: asset, targetSize: targetSize, contentMode: mode) {
                image = loaded
            }
        }
    }
}
