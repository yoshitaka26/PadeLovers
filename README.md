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
| **固定ペア (Pairing A / B)** | 「この 2 人は必ず同じペアで組ませる」という制約。最大 2 組。 |
| **マスタープレイヤー** | 端末に保存される常連メンバーの名簿。毎回入力し直さなくてよい。 |

---

## ✨ 主な機能

### 1. 試合の自動マッチメイク

参加プレイヤーとコートを設定すると、ボタン 1 つで 2 対 2 の組み合わせを自動生成します。マッチングは以下を考慮します。

- **出場回数の均等化**：出場回数が最も少ないプレイヤーから優先的に選出。待ち時間・試合数の偏りを抑えます。
- **ペアの重複回避**：直近で同じペアを組んだ相手を避けて選びます。全員と一巡したら履歴をリセットして次の一巡へ。
- **固定ペアの尊重**：固定ペア（Pairing A / B）に設定された 2 人は必ず同じチームになります。
- **コート割当**：空いている ON のコートに試合を割り当てます。

### 2. 2 つのゲームモード

ホーム画面の「試合開始」から、2 種類のマッチング体験を選べます。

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

## 🧭 画面構成（ホームメニュー）

ホーム（`HomeView`）は 6 つのメニューで構成されています。

| メニュー | 画面 | 役割 |
| --- | --- | --- |
| 試合設定 | `CommonDataView` | マスタープレイヤー・コートの登録／編集 |
| 試合記録 | `PadelDataView` | 過去の試合データの閲覧 |
| 試合開始 | `StartGameView` | モード選択 → 通常 / ミックスのマッチングへ |
| 乱数表 | `RandomNumberTableView` | 4〜8 人の総当たり表を生成 |
| 使い方 | `HowToUseView` | 使い方ガイド（Notion を WebView 表示） |
| 各種設定 | `MainSettingView` | アプリ設定 |

---

## 🔄 基本的な使い方（通常モード）

1. **試合設定**でメンバー（マスタープレイヤー）とコートを用意する。
2. **試合開始 → 通常モード**を選ぶ。
3. 「試合設定」タブで、
   - 今日参加するプレイヤーを ON にする、
   - 使うコートを ON にする、
   - 必要なら**固定ペア**（Pairing A / B）を設定する。
4. マッチメイクを実行 → 「試合組合せ」タブに 2 対 2 の組み合わせが表示される。
5. 試合を行い、終了時にスコアを記録する。終了すると各プレイヤーの**出場回数とペア履歴が更新**され、次の組み合わせに反映される。
6. 必要に応じてプレイヤーを入れ替えたり、組み合わせを再生成する。

---

## 🧮 マッチングの仕組み（アルゴリズム概要）

中核ロジックは [`GameOrganizeManager`](PadeLovers/Service/GameOrganizeManager.swift)（通常モード）と
[`MixGameViewModel`](PadeLovers/MixGameView/MixGameViewModel.swift)（ミックスモード）にあります。考え方は共通です。

### 1 試合を組むときの流れ

1. **候補の母集団**：今プレイ可能（参加 ON かつ試合に出ていない）なプレイヤーを集める。
2. **出場回数の最小者から選ぶ**：候補のうち**出場回数が最小**のプレイヤー群からランダムに 1 人選ぶ（`getMinCountsWithPlayers` / `makeCandidates`）。
3. **ペア重複を避けて残り 3 人を選ぶ**：直前に選んだ人が「最近組んだ相手」(`pair1` / `pairedPlayers`) を避けつつ、同じく出場回数最小の中から順に選出（`filterCandidates`）。避けると候補がいなくなる場合は制約を緩める。
4. **固定ペアの適用**：選ばれたプレイヤーが固定ペアに属していれば、その相方を必ず同じチームに入れる。
5. **ポジション割当（通常モード）**：4 人を `driveA / backA`（チーム A）と `driveB / backB`（チーム B）に割り当てる。
6. **コート割当**：空いている ON のコートに試合を登録する。

### 試合終了時の履歴更新

- 出場した 4 人の**出場回数を +1**。
- 各プレイヤーの**ペア履歴**（一緒に組んだ／対戦した相手）を更新。
- **全員と組み終えたら履歴をリセット**し、次の一巡で再び新鮮な組み合わせを作れるようにする（`pair1`/`pair2` のローテーション、または `pairedPlayers` のクリア）。

> 💡 このロジックは PadeLovers の心臓部であり、**汎用ダブルス・マッチングライブラリ
> [SportsPairing](../SportsPairing/) として切り出し・標準化**を進めています。
> SportsPairing では上記の各観点（公平性／ペア重複／対戦重複／スキルバランス／サイド希望）を
> **チューニング可能な重み**として一般化し、複数アプリで再利用できるようにしています。

---

## 🏗 アーキテクチャ

- **UI**：SwiftUI（ホーム・ミックスモード等）と UIKit（通常モードの一部画面）が併存。SwiftUI から UIKit 画面を `UIViewControllerRepresentable`（`*Representable.swift`）でホストするハイブリッド構成。
- **状態管理**：UIKit 側は RxSwift / RxCocoa を用いた MVVM（`BaseViewModel` 系）。SwiftUI 側は `ObservableObject` + Combine（`MixGameViewModel` 等）。
- **永続化**：Core Data。主なエンティティは `Padel`（セッション）/ `Player` / `Game` / `Court` / `Score` / `PairingA` `PairingB`（固定ペア）/ `MasterPlayer` `MasterPlayerGroup`（常連名簿）。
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
