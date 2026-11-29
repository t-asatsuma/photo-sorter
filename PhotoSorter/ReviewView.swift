import SwiftUI

/// 削除候補の確認画面：タップで候補から外す／まとめて削除
struct ReviewView: View {
    @EnvironmentObject private var store: SortingStore
    @State private var isDeleting = false
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 2)]

    var body: some View {
        Group {
            if store.candidateIDs.isEmpty {
                ContentUnavailableView("削除候補はありません",
                                       systemImage: "checkmark.circle",
                                       description: Text("左スワイプした写真がここに並びます"))
            } else {
                ScrollView {
                    Text("タップすると候補から外します")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                    LazyVGrid(columns: columns, spacing: 2) {
                        ForEach(store.candidateIDs, id: \.self) { id in
                            Thumbnail(id: id)
                        }
                    }
                }
                .safeAreaInset(edge: .bottom) { deleteBar }
            }
        }
        .navigationTitle("削除候補の確認")
        .navigationBarTitleDisplayMode(.inline)
        .alert("削除できませんでした",
               isPresented: Binding(get: { errorMessage != nil },
                                    set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var deleteBar: some View {
        VStack(spacing: 6) {
            Text(store.candidateSummary)
                .font(.subheadline)
                .monospacedDigit()
            Button(role: .destructive) {
                Task {
                    isDeleting = true
                    errorMessage = await store.deleteCandidates()
                    isDeleting = false
                }
            } label: {
                Text(isDeleting ? "削除中…" : "\(store.candidateIDs.count)枚を削除する")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .controlSize(.large)
            .disabled(isDeleting)
            Text("「最近削除した項目」に移動します")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.bar)
    }
}

private struct Thumbnail: View {
    let id: String
    @EnvironmentObject private var store: SortingStore

    var body: some View {
        Button {
            store.removeFromCandidates(id)
        } label: {
            Color.gray.opacity(0.15)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let asset = store.asset(for: id) {
                        AssetImageView(asset: asset,
                                       targetSize: CGSize(width: 300, height: 300),
                                       contentMode: .fill)
                    }
                }
                .clipped()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
