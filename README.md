# 写真仕分け（iPhone 向け試作アプリ）

写真ライブラリの写真を1枚ずつ表示し、スワイプで「残す／削除候補」に仕分けるアプリです。
仕分けが終わったら削除候補を一覧で見直し、まとめて削除できます。

> **試作段階です。** App Store では配布していません。自分の iPhone でビルドして試す前提のものです。

## スクリーンショット

撮影前です。撮る画面と置き場所は [docs/screenshots/README.md](docs/screenshots/README.md) にまとめています。

| 仕分けの完了画面 | 削除候補の確認（候補なし） | アクセス拒否時の案内 |
|---|---|---|
| ![仕分けの完了画面](docs/screenshots/01-finished.png) | ![削除候補の確認](docs/screenshots/02-review-empty.png) | ![アクセス拒否時の案内](docs/screenshots/03-permission-denied.png) |

## できること

| 操作 | 動き |
|---|---|
| 右スワイプ／「残す」 | 残す |
| 左スワイプ／「削除候補」 | 削除候補に入れる |
| 「もどる」 | 直前の1枚だけ取り消す |
| 右上「候補を確認」 | 削除候補の一覧。タップすると候補から外せる |
| 確認画面「◯枚を削除する」 | iOS の確認を経て、写真アプリの「最近削除した項目」へ移動 |

- 写真は作成日時の古い順に出ます。対象は写真のみで、動画は含みません。
- 画面上部に「仕分け済み ◯枚／全◯枚」と「削除候補 ◯枚」を表示します。
- 写真へのアクセスが「制限付き」でも、選んだ写真の範囲で動きます。
- アプリを閉じても、次に開いたときに続きから再開します。

## 設計で大事にしたこと

- **広告なし・課金なし**
- **通信なし**：写真を端末の外に送りません。仕分けの記録（どの写真をどう仕分けたか）も端末の中だけに保存します。写真そのものはコピーしません。
- **公開 API のみ**：Apple の標準フレームワーク（SwiftUI・PhotoKit）だけを使い、外部ライブラリや非公開 API は使っていません。

## 動かし方（要約）

Mac がなくても、Windows から自分の iPhone に入れて試せます。

1. このリポジトリを [Codemagic](https://codemagic.io) につなぎ、ワークフロー「iOS 未署名ビルド（AltStore用）」を実行する
2. 成果物の `build.ipa` をダウンロードする
3. [AltStore](https://altstore.io) を使い、無料の Apple ID で署名して iPhone に入れる

詳しい手順とつまずきやすい点は [docs/setup.md](docs/setup.md) にあります。

## 注意

- 試作段階のため、予告なく動きが変わることがあります。
- **容量（MB）は表示しません。** 枚数だけを表示します。写真の容量を取る公開 API がないためです。
- 削除した写真は、iOS の標準どおり写真アプリの「最近削除した項目」に移ります（一定期間は戻せます）。
- 初めて試すときは、写真へのアクセスを「制限付き」にして少ない枚数で試すことをおすすめします。

## フォルダ構成

```
.
├── codemagic.yaml                 … Codemagic の未署名ビルド設定
├── README.md
├── docs/
│   ├── setup.md                   … ビルドとインストールの詳しい手順
│   └── screenshots/               … スクリーンショットの置き場
├── PhotoSorter.xcodeproj/         … Xcode プロジェクト（署名設定は入れていない）
└── PhotoSorter/                   … ソースコード
    ├── PhotoSorterApp.swift       … アプリの入口
    ├── ContentView.swift          … 許可状態による画面切り替え
    ├── PermissionDeniedView.swift … アクセス拒否時の案内
    ├── SortingView.swift          … メイン画面（表示・スワイプ・ボタン・上部の枚数）
    ├── ReviewView.swift           … 削除候補の確認・削除
    ├── AssetImageView.swift       … 写真の表示
    ├── SortingStore.swift         … 仕分け状態・枚数の管理、削除処理
    ├── PhotoLibraryHelpers.swift  … 画像読み込み、ライブラリ変更の監視、設定値
    └── StateFile.swift            … 仕分け状態の保存・読み込み（JSON）
```

動作環境：iOS 17 以降の iPhone（縦画面）。Swift / SwiftUI。
