# ビルドとインストールの手順（Windows ＋ iPhone）

Mac を使わずに、Codemagic（クラウド）で未署名ビルドを作り、AltStore で自分の iPhone に入れる手順です。

## 1. Codemagic で未署名ビルドを作る

1. このリポジトリを自分の GitHub に用意する（フォークまたはコピー。`codemagic.yaml` がリポジトリ直下に来るように）。
2. https://codemagic.io に GitHub アカウントでログインする。
3. 「Add application」→ GitHub → 対象リポジトリを選ぶ。プロジェクトの種類を聞かれたら「iOS App」を選び、`codemagic.yaml` を使う設定にする。
   リポジトリが一覧に出ない場合は、GitHub 側で Codemagic のアプリにそのリポジトリへのアクセスを許可する。
4. 「Start new build」→ ブランチを選び、ワークフロー「iOS 未署名ビルド（AltStore用）」で開始する。
5. 完了したら、ビルド結果の「Artifacts」から `build.ipa` をダウンロードする。

`codemagic.yaml` は `CODE_SIGNING_ALLOWED=NO` でビルドし、`.app` を `Payload` フォルダに入れて zip にしたものを `build.ipa` として出します。署名は次の AltStore が行います。

失敗したときは、赤くなったステップのログで `error:` を含む行を確認してください。

## 2. AltStore で iPhone に入れる

公式の案内：https://faq.altstore.io

### Windows の準備（初回のみ）

1. iTunes と iCloud を、**Microsoft Store 版ではなく Apple から直接配布されている版**で入れる。
   Apple のサイトからは Microsoft Store に案内されることが多いので、AltStore の公式手順（Windows 版）に載っている直接ダウンロードのリンクを使う。
   Microsoft Store 版が入っている場合は、先にアンインストールする。
2. iCloud アプリへのサインインは必須ではない（古い版はサインインに失敗することがあるが、そのままでよい）。
3. https://altstore.io から AltServer（Windows 版）を入れて起動する。画面右下のタスクトレイにアイコンが出る。

### iPhone に AltStore を入れる（初回のみ）

4. iPhone を USB で接続し、「このコンピュータを信頼」を許可する。iTunes で「Wi-Fi 経由でこの iPhone と同期」をオンにする。
5. タスクトレイの AltServer →「Install AltStore」→ 自分の iPhone を選び、Apple ID でサインインする。
   - `Your account information was entered incorrectly. (-20970)` が出たら、まず入力を疑う。日本語入力がオンのままだと全角文字が混ざるので、半角英数に切り替えて入力し直す。アプリ用パスワードではなく、通常の Apple ID のパスワードを使う。
6. iPhone で「設定」→「プライバシーとセキュリティ」→「デベロッパモード」をオンにして再起動する。
   必要に応じて「設定」→「一般」→「VPNとデバイス管理」で自分の Apple ID を信頼する。

### アプリを入れる

7. `build.ipa` を iPhone の「ファイル」アプリに保存する（iCloud Drive やメール経由など）。
8. AltStore の「My Apps」→ 左上「＋」→ `build.ipa` を選んでインストールする。

### 無料 Apple ID の制約

- 署名は7日で切れる。PC の AltServer を起動し、同じ Wi-Fi で AltStore の「Refresh」を行う。
- 同時に入れられるアプリは3個まで（AltStore 自体を含む）。
- バンドルID（`com.example.photosorter`）は、インストール時に AltStore が自分用に書き換えるので、プロジェクト側の署名設定は不要。

## 3. 動作確認のポイント

1. 初回起動で写真アクセスの許可を求められる（「フルアクセス」「制限付き」「許可しない」それぞれの表示）
2. 古い順に写真が出る → 左右スワイプ／ボタンで仕分けでき、上部の枚数が増える
3. 「もどる」で直前の1枚が戻る
4. 「候補を確認」→ タップで外せる →「削除する」→ iOS の確認 → 写真アプリの「最近削除した項目」に入っている
5. アプリを終了 → 再起動して続きから始まる
6. 「全◯枚」が写真アプリの写真枚数（動画を除く）と一致する

## 4. 試し終わったら

- iPhone：アプリと AltStore を削除し、デベロッパモードをオフにする。
- Windows：使わなければ AltServer をアンインストールする。

## 設定値

`PhotoSorter/PhotoLibraryHelpers.swift` の `AppConfig`：

- `allowICloudDownload`：iCloud にだけある写真を表示するとき、OS による iCloud からの取得を許可するか（初期値 `true`）。取得は写真フレームワーク（OS）が行い、このアプリ自体は通信しません。
