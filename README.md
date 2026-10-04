# PadeLovers パデラバ

![Pod Platform](https://img.shields.io/cocoapods/p/AMClockView.svg?style=flat)
![License](https://img.shields.io/github/license/Yoshitaka-hub/PadelLessonLog)
![Commit Msg](https://img.shields.io/badge/Commit%20message-en__US-brightgreen.svg)
![Code Cmnt](https://img.shields.io/badge/code%20comment-Ja-brightgreen.svg)

![216](https://user-images.githubusercontent.com/63494353/150513474-1710d5a3-9f97-4646-b4f1-1b95cad90d12.png)

## 📱 アプリ概要

🎾 スペイン発祥のラケットスポーツ **「パデル（Padel）」** の **試合マッチングアプリ**です。

複数人で集まってパデル（またはテニス等のダブルス）をプレイするとき、「誰と誰を組ませて、どのコートで試合をするか」を毎回手作業で決めるのは大変です。PadeLovers はこの**組み合わせ決め（マッチメイク）を自動化**し、

- 全員の**出場回数がなるべく均等**になるように、
- **同じペア・同じ顔ぶれが連続しにくい**ように、

試合を自動で組み続けてくれます。サーバー通信は不要で、すべて端末内で完結します。

**App Store にて公開中** 👉 [PadeLovers](https://apps.apple.com/jp/app/padelovers/id1538873089 "App Store")

---

## 🗺 用語

| 用語 | 意味 |
| --- | --- |
| **プレイヤー (Player)** | 試合に参加する個人。出場回数やペア履歴を持つ。 |
| **コート (Court)** | 試合を行う場所。同時に走る試合数 = ON のコート数。 |
| **試合 (Game)** | 1 コートで行われる 2 対 2 のダブルス 1 試合。 |
| **ドライブ / バック (drive / back)** | ダブルスの 2 ポジション。各チームが drive・back に 1 人ずつ。 |
| **チーム A / チーム B** | 1 試合内の対戦する 2 ペア（`driveA`+`backA` vs `driveB`+`backB`）。 |
| **固定ペア** | 「この 2 人は必ず同じペアで組ませる」という制約。同じ選手の重複なしで最大10組。 |
| **マスタープレイヤー** | 端末に保存される常連メンバーの名簿。毎回入力し直さなくてよい。 |

---

## ✨ 主な機能

### 1. 試合の自動マッチメイク

参加プレイヤーとコートを設定すると、ボタン 1 つで 2 対 2 の組み合わせを自動生成します。マッチングは以下を考慮します。

- **出場回数の均等化**：出場回数が最も少ないプレイヤーから優先的に選出。待ち時間・試合数の偏りを抑えます。
- **ペアの重複回避**：味方・対戦相手になった回数を累積し、SportsPairing の重み付き評価で重複を抑えます。
- **固定ペアの尊重**：固定ペアに設定された 2 人は必ず同じチームになります。
- **コート割当**：空いている ON のコートに試合を割り当てます。

### 2. 2 つのゲームモード

ホームの「新しく試合を始める」で、人数または名簿・コート数・組み合わせ方法を一画面で選びます。

| モード | 画面 | 特徴 | 永続化 |
| --- | --- | --- | --- |
| **通常モード（Default）** | `DefaultGameTabView` | 試合設定 → 組合せ → 結果（スコア記録）まで一連で管理。Core Data に保存され、後から履歴を振り返れる。固定ペア・ドライブ/バックのポジション・スコア記録に対応。 | あり (Core Data) |
| **ミックスモード（Mix）** | `MixGameTabView` | その場でサッと回すための軽量モード。メモリ上で完結し、保存しない。プレイヤーの ON/OFF・入れ替え・ランダム入れ替えが手軽。 | なし（メモリのみ） |

### 3. スコア記録・試合結果

通常モードでは、各試合のスコアを記録し、プレイヤーごと／試合ごとの結果を一覧で確認できます（`GameResultViewController`, `RecordScoreViewController`）。

### 4. プレイヤーの途中入れ替え

試合中・待機中のプレイヤーを柔軟に入れ替えできます。

- **待機中のプレイヤーと交代**（指定 or ランダム）
- **同じ試合内でのポジション入れ替え**
- **別の試合のプレイヤーと入れ替え**

### 5. 乱数表（総当たり表）

アプリのデータとは独立した便利ツール。**4〜8 人**の人数を指定すると、背番号ベースの**総当たり（ラウンドロビン）対戦表**を生成します（`RandomNumberTableManager`）。アプリにメンバー登録していない集まりでも、その場で公平な対戦順を作れます。

### 6. マスターデータ管理

常連メンバーやコート名を「マスターデータ」として端末に保存。毎回の試合セットアップを高速化します（`CommonDataViewController`, `MasterPlayerDataBrain`）。

---

## 🧭 画面構成

ホームは「試合・メンバー・記録」の3タブです。

| 入口 | 役割 |
| --- | --- |
| 試合 | 保存した通常モードの再開、新規作成、乱数表 |
| メンバー | 常連の名簿・コート名の登録と編集 |
| 記録 | 保存した試合の閲覧 |
| 右上の設定 | アプリ設定・使い方 |

## 🔄 基本的な使い方

1. **新しく試合を始める**を押す。
2. **人数だけで始める**（4〜21人）または**名簿から選ぶ**で参加者を決める。
3. 使用するコート数（最大3面、4人につき1面）を選ぶ。
4. **ペアまで決める**（保存あり）または**4人だけ選ぶ**（保存なし）を選び、**組み合わせを作る**。すぐに試合画面が開く。
5. 固定ペアは開始前にも指定できる。開始後は試合設定から追加・解除する。変更は次の生成から反映され、進行中の試合は変更しない。
6. 終了・交代・再生成を行う。通常モードはホームへ戻っても保存され、**続きから**で再開できる。

名簿なしの開始でも既存名簿は上書きしません。「4人だけ選ぶ」はメモリ内で動作し、終了・アプリ再起動後の再開には対応しません。

---

## 🧮 マッチングの仕組み（アルゴリズム概要）

生成エンジンには [SportsPairing 0.2.0](https://github.com/yoshitaka26/SportsPairing) を SPM で固定参照しています。
`SportsPairingAdapter` がアプリのデータとライブラリの値型を変換し、既存の画面・Core Data・RxSwift は維持しています。

### 1 試合を組むときの流れ

1. 参加 ON かつ試合中でないプレイヤーを候補にする。
2. 出場回数の公平性を優先し、その中で重複が少ない組み合わせを評価する。
3. 通常モードでは固定ペアを維持し、チームと drive / back を割り当てる。固定ペアの片方が参加できなければ相方も待機する。
4. 生成に成功したら、空きコートの試合として反映する。生成できない場合は空の試合を作らない。

### 履歴と保存

- 通常モードは、セッション内の終了試合に残る4人のID・チームから味方回数と対戦回数を集計する。再起動後も同じ記録から復元する。
- 出場回数は既存の値を使用し、途中参加時の補正・手動調整を維持する。
- ミックスモードはチームを固定しないため、同じ試合に参加した回数をメモリ上で累積する。セッションを終了すると破棄する。
- 交代した場合は終了時の参加者に履歴を反映し、取消では加算しない。一巡による履歴リセットは行わない。
- Core Data の保存形式は変更しない。旧 `pair1` / `pair2` はそのまま保持し、生成には使用しない。
- 乱数表も SportsPairing を利用する。画面上の対応人数は従来どおり4〜8人で、並び順は旧版と異なる。

---

## 🏗 アーキテクチャ

- **UI**：SwiftUI（ホーム・ミックスモード等）と UIKit（通常モードの一部画面）が併存。SwiftUI から UIKit 画面を `UIViewControllerRepresentable`（`*Representable.swift`）でホストするハイブリッド構成。
- **状態管理**：UIKit 側は RxSwift / RxCocoa を用いた MVVM（`BaseViewModel` 系）。SwiftUI 側は `ObservableObject` + Combine（`MixGameViewModel` 等）。
- **永続化**：Core Data。3組目以降の固定ペアは試合IDをキーにUserDefaultsのJSONへ追加保存（旧データの移行なし）。主なエンティティは `Padel`（セッション）/ `Player` / `Game` / `Court` / `Score` / `PairingA` `PairingB`（固定ペア）/ `MasterPlayer` `MasterPlayerGroup`（常連名簿）。
- **データアクセス**：`CoreDataManager`（`CoreDataManagerable` プロトコル準拠）が読み書きを集約。
- **外部通信**：原則なし（`API/` 配下に天気取得の仕組みはあるが、コア機能は端末内で完結）。

### 主なディレクトリ

```
PadeLovers/
├── Home/                # ホーム画面 (SwiftUI)
├── MixGameView/         # ミックスモード (SwiftUI + Combine)
├── DefaultGameTabView.swift  # 通常モードのタブ (SwiftUI)
├── UIKitScreen/         # 通常モードの各画面 (UIKit + Rx)
│   ├── GameView/        #   試合設定・組合せ・結果・スコア記録
│   ├── CommonData/      #   マスターデータ（プレイヤー/コート）
│   └── RandomNumberTable/  # 乱数表（総当たり表）
├── Service/             # ロジック層
│   ├── GameOrganizeManager.swift   # ★通常モードのマッチング中核
│   ├── RandomNumberTableManager.swift  # 総当たり表生成
│   ├── CoreDataManager.swift
│   └── ...
├── Entity/              # Core Data エンティティ + 拡張
├── Extensions/          # 各種拡張
└── API/                 # 外部 API（補助的）
```

---

## 🛠 開発環境

- macOS / Xcode（最新版を推奨）
- Swift 5.5+
- 依存管理：CocoaPods

## 📙 使用ライブラリ

- [SportsPairing](https://github.com/yoshitaka26/SportsPairing)（SPM、0.2.0固定）
- [SwiftLint](https://cocoapods.org/pods/SwiftLint)
- [RxSwift](https://cocoapods.org/pods/RxSwift)
- [RxCocoa](https://cocoapods.org/pods/RxCocoa)

## 🏗 ビルド手順

1. Xcode をインストールする。
2. このリポジトリを clone する。
3. CocoaPods をインストールする。
4. `pod install` を実行してライブラリを導入する。
5. `PadeLovers.xcworkspace` を開く。

## 🌲 ブランチ運用

- 開発は `main` ブランチに集約する。
- 新規ブランチの作成・他ブランチへの切り替えは、ユーザーが明示的に指示した場合のみ行う。
- コミットはユーザーの許可不要。作業の区切りごとに、意味のある単位で積極的にコミットする。
- プッシュはユーザーの許可を得てから行う。
- 公開済みバージョンはタグで識別し、通常の開発ではリリースブランチを作成しない。
- 旧 `master`・`develop`・`release-*` は履歴参照用とし、開発には使用しない。

## 🖥 接続環境

外部サーバとの通信なし（コア機能は端末内で完結）。

---

## 🖋 Author

- Yoshitaka
- Twitter: https://twitter.com/os_yoshi

## ♠️ License

"PadeLovers" is under [MIT license](https://opensource.org/licenses/MIT).

### 固定ペアの条件
- 4人・1面から固定ペアを利用可能。固定ペアが増えても必要人数を余分に加算しない。
- 同じ人の複数ペア登録・自分同士のペアは不可。通常モードで最大10組。
- 片方が休憩中・別コートの試合中なら相方も待機。休憩に切り替えても保存した固定ペアは解除しない。
- 開始前の参加者選択から外した人の下書きペアは解除する。開始後の固定ペアは明示的に解除するまで保持する。
- 最初の2組は既存のPairingA/B、3組目以降のみ追加設定として保存。既存ストアの変換やCore Dataモデルの変更は行わない。
