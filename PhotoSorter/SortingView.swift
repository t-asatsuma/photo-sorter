import Photos
import SwiftUI

/// メイン画面：1枚ずつ表示してスワイプで仕分ける
struct SortingView: View {
    @EnvironmentObject private var store: SortingStore

    var body: some View {
        VStack(spacing: 0) {
            StatusHeader()
            if store.isLoading {
                Spacer()
                ProgressView("写真を読み込み中…")
                Spacer()
            } else if store.totalCount == 0 {
                ContentUnavailableView("写真がありません",
                                       systemImage: "photo",
                                       description: Text("表示できる写真が見つかりませんでした"))
            } else if let asset = store.currentAsset {
                SwipePanel(asset: asset)
            } else {
                FinishedView()
            }
        }
        .navigationTitle("写真仕分け")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("候補を確認") { ReviewView() }
                    .disabled(store.candidateIDs.isEmpty)
            }
        }
    }
}

/// 画面上部の枚数・容量表示
struct StatusHeader: View {
    @EnvironmentObject private var store: SortingStore

    var body: some View {
        VStack(spacing: 4) {
            Text("仕分け済み \(store.sortedCount)枚／全\(store.totalCount)枚")
                .font(.subheadline.weight(.semibold))
            Text(store.candidateSummary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if store.isLimited {
                Button("選択した写真のみ表示中・選び直す") {
                    presentLimitedLibraryPicker()
                }
                .font(.footnote)
            }
        }
        .monospacedDigit()
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }
}

/// 写真カード＋操作ボタン
struct SwipePanel: View {
    let asset: PHAsset

    @EnvironmentObject private var store: SortingStore
    @Environment(\.displayScale) private var displayScale
    @State private var offset: CGFloat = 0
    @State private var isCommitting = false

    private let threshold: CGFloat = 110

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                AssetImageView(
                    asset: asset,
                    targetSize: CGSize(width: geo.size.width * displayScale,
                                       height: geo.size.height * displayScale),
                    contentMode: .fit
                )
                .frame(width: geo.size.width, height: geo.size.height)
                .overlay(alignment: .topLeading) {
                    Stamp(text: "残す", color: .green)
                        .opacity(Double(max(0, offset) / threshold))
                }
                .overlay(alignment: .topTrailing) {
                    Stamp(text: "削除候補", color: .red)
                        .opacity(Double(max(0, -offset) / threshold))
                }
                .contentShape(Rectangle())
                .offset(x: offset)
                .rotationEffect(.degrees(Double(offset / 25)))
                .gesture(dragGesture)
            }
            .padding(.horizontal)

            if let date = asset.creationDate {
                Text(date.formatted(date: .long, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Button { commit(.delete) } label: {
                    Label("削除候補", systemImage: "trash").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.red)

                Button { store.undo() } label: {
                    Label("もどる", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
                .disabled(!store.canUndo || isCommitting)

                Button { commit(.keep) } label: {
                    Label("残す", systemImage: "checkmark").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
            .controlSize(.large)
            .disabled(isCommitting)
            .padding()
        }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if !isCommitting { offset = value.translation.width }
            }
            .onEnded { value in
                let moved = value.translation.width
                let predicted = value.predictedEndTranslation.width
                if moved > threshold || predicted > threshold * 2 {
                    commit(.keep)
                } else if moved < -threshold || predicted < -threshold * 2 {
                    commit(.delete)
                } else {
                    withAnimation(.spring(duration: 0.3)) { offset = 0 }
                }
            }
    }

    /// カードを画面外に飛ばしてから仕分けを確定する
    private func commit(_ decision: Decision) {
        guard !isCommitting else { return }
        isCommitting = true
        withAnimation(.easeIn(duration: 0.18)) {
            offset = decision == .keep ? 1000 : -1000
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            store.decide(decision)
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { offset = 0 }
            isCommitting = false
        }
    }
}

private struct Stamp: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.title2.weight(.heavy))
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 3))
            .padding(16)
    }
}

/// すべて仕分け終わったとき
private struct FinishedView: View {
    @EnvironmentObject private var store: SortingStore

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle")
                .font(.system(size: 56))
                .foregroundStyle(.green)
            Text("すべて仕分けました")
                .font(.headline)
            if !store.candidateIDs.isEmpty {
                NavigationLink("削除候補を確認する") { ReviewView() }
                    .buttonStyle(.borderedProminent)
            }
            Button {
                store.undo()
            } label: {
                Label("もどる", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(.bordered)
            .disabled(!store.canUndo)
            Spacer()
        }
        .padding()
    }
}
