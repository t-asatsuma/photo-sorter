# 写真仕分け（試作・案件ID A-003）

写真ライブラリの写真を古い順に1枚ずつ表示し、スワイプで「残す／削除候補」に仕分ける iOS アプリの試作です。
Mac を使わず、Codemagic（クラウド）で未署名ビルド → AltStore で自分の iPhone に入れる前提で構成しています。

- 対象：iOS 17 以降 / iPhone（縦画面）
- Swift / SwiftUI、標準フレームワークのみ（PhotoKit）
- 通信・広告・課金・解析なし。仕分け状態（写真のIDだけ）を端末内に保存します

## できること

| 操作 | 動き |
|---|---|
| 右スワイプ／「残す」 | 残す |
| 左スワイプ／「削除候補」 | 削除候補に入れる |
| 「もどる」 | 直前の1枚だけ取り消す |
| 右上「候補を確認」 | 削除候補の一覧。タップで候補から外す（「残す」扱いになる） |
| 確認画面「◯枚を削除する」 | iOS の確認ダイアログを経て「最近削除した項目」へ移動 |

- 画面上部に「仕分け済み ◯枚／全◯枚」と「削除候補 ◯枚・合計◯MB」を表示します。
  容量が1枚でも取得できない場合は、推定せず「容量不明」と表示します。
- 写真へのアクセスが「制限付き」の場合は、選んだ写真の範囲で動作します（上部のリンクから選び直し可）。
- 拒否された場合は、設定アプリへの案内を表示します。
- アプリを閉じても、次回は続きから再開します。

## フォルダ構成

```
.
├── codemagic.yaml                 … Codemagic の未署名ビルド設定
├── README.md
├── PhotoSorter.xcodeproj/         … Xcode プロジェクト（署名設定は入れていない）
└── PhotoSorter/                   … ソースコード
    ├── PhotoSorterApp.swift       … アプリの入口
    ├── ContentView.swift          … 許可状態による画面切り替え
    ├── PermissionDeniedView.swift … 拒否時の案内
    ├── SortingView.swift          … メイン画面（表示・スワイプ・ボタン・上部の枚数）
    ├── ReviewView.swift           … 削除候補の確認・削除
    ├── AssetImageView.swift       … 写真の表示
    ├── SortingStore.swift         … 仕分け状態・枚数・容量の管理、削除処理
    ├── PhotoLibraryHelpers.swift  … 画像読み込み、容量取得、ライブラリ変更の監視、設定値
    └── StateFile.swift            … 仕分け状態の保存・読み込み（JSON）
```

Info.plist はビルド設定から自動生成しています（写真アクセスの説明文もビルド設定内）。

## Codemagic でのビルド手順

1. このフォルダ一式を GitHub リポジトリに置く（`codemagic.yaml` がリポジトリ直下に来るように）。
2. https://codemagic.io に GitHub アカウントでサインアップ／ログインする。
3. 「Add application」→ GitHub → 対象リポジトリを選ぶ。プロジェクトの種類を聞かれたら「iOS App」、設定方法は `codemagic.yaml` を使う側を選ぶ。
4. アプリ画面で「Start new build」→ ブランチを選び、ワークフロー「iOS 未署名ビルド（AltStore用）」を選んで開始。
5. 完了したらビルド結果の「Artifacts」から `build.ipa` をダウンロードする。

失敗した場合は、赤くなったステップのログ末尾（`error:` を含む行）を共有してください。

## AltStore での入れ方（要約・Windows）

詳しくは公式の案内（https://faq.altstore.io ）を参照してください。流れは次のとおりです。

1. Apple 公式サイト版の iTunes と iCloud（Microsoft Store 版ではないもの）を Windows に入れる。
2. AltStore 公式サイトから AltServer（Windows 版）を入れて起動する（タスクトレイに常駐）。
3. iPhone を USB で接続し、「このコンピュータを信頼」を許可。iTunes で「Wi-Fi 経由でこの iPhone と同期」をオンにする。
4. タスクトレイの AltServer → 「Install AltStore」→ 自分の iPhone を選び、無料の Apple ID でサインイン。
5. iPhone で「設定」→「プライバシーとセキュリティ」→「デベロッパモード」をオンにして再起動（初回のみ）。
   必要に応じて「設定」→「一般」→「VPNとデバイス管理」で自分の Apple ID を信頼する。
6. `build.ipa` を iPhone に移し（「ファイル」アプリに保存など）、AltStore の「My Apps」→ 左上「＋」から選んでインストール。

無料 Apple ID の制約：署名は7日で切れるため、PC の AltServer と同じ Wi-Fi につないで AltStore で「Refresh」が必要です。同時に入れられるアプリは3個まで（AltStore 自体を含む）です。
AltStore はインストール時にバンドルID（`com.example.photosorter`）の末尾に自分のチームIDを付けるので、プロジェクト側に署名設定は不要です。

## 動作確認のポイント（受け入れ条件）

1. 初回起動で写真アクセスの許可を求められる（「フルアクセス」「制限付き」「許可しない」それぞれの表示）
2. 古い順に写真が出る → 左右スワイプ／ボタンで仕分けでき、上部の数字が増える
3. 「もどる」で直前の1枚が戻る
4. 「候補を確認」→ タップで外せる →「削除する」→ iOS の確認 → 写真アプリの「最近削除した項目」に入っている
5. アプリをスワイプで終了 → 再起動して続きから始まる
6. 「全◯枚」が写真アプリの写真枚数（動画を除く）と一致する。容量は「設定」→「一般」→「iPhoneストレージ」の値とは集計方法が違うため、1枚単位で確認する

## 設定値（`PhotoLibraryHelpers.swift` の `AppConfig`）

- `allowICloudDownload`：iCloud にだけある写真を表示するとき、OS による iCloud からの取得を許可するか（初期値 true）

## 既知の注意点

- 容量は `PHAssetResource` の `fileSize` を読んでいます。これは Apple の非公開キーのため、将来の iOS で取れなくなった場合は「容量不明」になります（クラッシュはしません）。
- 容量は1枚に含まれる全データ（元画像・編集後画像・Live Photo の動画部分など）の合計です。
- 対象は写真のみで、動画は含みません。
