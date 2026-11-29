import SwiftUI
import UIKit

/// 写真へのアクセスが拒否・制限されているときの案内
struct PermissionDeniedView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("写真へのアクセスが許可されていません")
                .font(.headline)
            Text("設定アプリでこのアプリの「写真」を「フルアクセス」または「制限付きアクセス」にしてください。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("設定を開く") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .navigationTitle("写真仕分け")
        .navigationBarTitleDisplayMode(.inline)
    }
}
