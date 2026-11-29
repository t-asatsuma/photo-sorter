import Photos
import SwiftUI

/// アクセス許可の状態に応じて画面を切り替える
struct ContentView: View {
    @EnvironmentObject private var store: SortingStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            switch store.authorization {
            case .authorized, .limited:
                SortingView()
            case .notDetermined:
                ProgressView("準備中…")
            default:
                PermissionDeniedView()
            }
        }
        .task { await store.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await store.refreshAuthorization() }
            }
        }
    }
}
