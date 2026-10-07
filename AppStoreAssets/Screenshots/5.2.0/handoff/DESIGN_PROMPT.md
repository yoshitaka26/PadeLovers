# Claude Design依頼プロンプト（PADELOVERS / v5.2.0）

このフォルダ内の実UIスクリーンショットを素材に、App Store掲載用画像をデザインしてください。

## 納品契約（厳守）

- 実UI部分は再描画・生成・文字修正をせず、元画像のピクセルを保つ。許可するのは等比拡縮とクリッピングだけ。
- 背景、見出し、サブコピー、バッジ、装飾、デバイス枠だけを実UIの外側へ追加する。
- handoff直下のnamespaced入力だけを納品対象とし、出力ファイル名を完全に同じにする。ロケール名や連番を変更しない。
- 各画像は入力と同じキャンバス寸法、sRGBで書き出す。最終ファイルは見た目が不透明なだけでは不十分で、alphaチャンネル自体を一切含めない。
- export前に、背景・影・デバイス枠を含む全レイヤーを最終背景へflattenする。透明背景、透明余白、半透明ピクセル、完全不透明値だけを持つRGBA画像も禁止する。
- PNGはalphaなしのRGBとしてencodeし、RGBA、grayscale+alpha、`tRNS`チャンクを使わない。JPEGの場合もRGBで書き出す。
- 全ロケール・全端末で同じデザインシステムと掲載順を維持する。
- 個人情報、デバッグ表示、未実装機能、未確認の数値や優位性、Appleロゴを追加しない。
- `reference/`配下は現行公開デザインの参照入力であり、編集・納品・ZIPへの同梱をしない。
- 納品は下記で指定する単一ZIPだけにし、ZIP内のファイル名を変えず、画像以外の成果物を混在させない。

## 1ボタン納品契約

- 最終ZIP名: `padelovers__5.2.0__claude-design.zip`
- ローカル受取予定: `AppStoreAssets/Screenshots/5.2.0/incoming/padelovers__5.2.0__claude-design.zip`
- 納品契約: `AppStoreAssets/Screenshots/5.2.0/incoming/DELIVERY_TARGET.json`
- 期待画像数: 36枚
- 全完成画像をZIP直下へflatに格納し、サブフォルダー、`reference/`、Prompt、説明文、元画像を含めない。
- interactive previewを作る場合は、最終画面に`Download all 36 screenshots (.zip)`ボタンを1つ配置する。全画像の生成後に、encode済みファイルの形式・寸法・alphaチャンネル不在を1枚ずつ検証し、全件合格するまでボタンを無効化する。クリック1回で指定名のZIPを生成・ダウンロードする。
- 1枚でもalphaチャンネル、透明情報、形式違い、寸法違いがあればZIPを作成せず、download buttonも有効化しない。該当画像をalphaなしで再exportしてから全件を再検証する。
- 個別画像のdownload buttonを主導線として並べない。previewは許可するが、完成セットの取得操作は単一のZIP buttonへ集約する。
- 最終回答ではこのZIPを唯一のファイルartifactとして添付する。画像ごとの個別ダウンロードや複数ZIPを提示せず、1つのダウンロード操作で全画像を取得できる状態にする。
- ZIP生成に失敗した場合は個別画像で代替せず、失敗理由を報告して再生成する。

## 画像サイズ

- `iphone-6.3`: 1206 x 2622 px
- `iphone-6.9`: 1320 x 2868 px
- `ipad-13`: 2064 x 2752 px

## ブランド

- 正式表記: PADELOVERS
- 背景: #F47C7C → #F79C93
- アクセント: #FFFFFF
- 本文: #1F1A1A
- サブ: #4A3533
- 対象ユーザー: パデル・テニスなどのダブルスを、サークルや練習会で複数人・複数コートで楽しむ人と、その組み合わせを決める幹事
- トーン: 明るく親しみやすいが、子どもっぽくしない。スポーツの場で頼れる道具として信頼感を出す

## 現行公開デザインの分析と踏襲

- 踏襲戦略: `redesign`
- 方針: 現行を比較材料として問題点を分析したうえで、新しい方向性へ再設計する。変更したブランド要素と理由を明示する。
- 参照する公開版: 5.0.0
- Baseline: `AppStoreAssets/Screenshots/remote/published/current.json`
- 参照画像: 16枚
- 生成前に参照画像をlocale・端末familyごとに比較し、背景、配色、タイポグラフィ階層、端末枠、UIの拡大率とcrop、余白、装飾、掲載順を分析する。
- 現行の強いbrand signalを特定して残し、古い弱点を理由なく複製しない。新しいraw UIと確定コピーを現行画像より優先する。
- iPhone/iPadのdisplay typeが新旧で異なる場合は、同じlocale・device familyの参照として使い、寸法やresource IDを転用しない。
- 必ず維持する要素: コーラル（#F47C7C）の背景色。既存ユーザーが一覧で見分けられるブランド色として残す / 上部に大きな見出し、下に端末画面という縦の構成 / 親しみやすく明るい語り口
- 改善する要素: 公開中の4枚は5.0.0で作り直す前の旧画面（アイコン並びのホーム・旧試合画面）で、現在のアプリと一致しないため全面差し替える / 先頭画像を機能の入口一覧ではなく、実際の組み合わせ画面と結果の価値で始める / 絵文字頼みの見出しをやめ、小さい表示でも読める短い見出しと補足に分ける / 端末画面の上部が見出しで隠れないよう、UIを大きく見せる

### 公開版参照画像

- `reference/published/ja/APP_IPAD_PRO_129/01-354f2688-10c8-42f4-b925-a565e6a43371.png` (ja / APP_IPAD_PRO_129 / order 1)
- `reference/published/ja/APP_IPAD_PRO_129/02-df983e25-04fc-4353-93e5-0f6e39164108.png` (ja / APP_IPAD_PRO_129 / order 2)
- `reference/published/ja/APP_IPAD_PRO_129/03-94919af9-42ef-40f8-bcaa-602d36c38498.png` (ja / APP_IPAD_PRO_129 / order 3)
- `reference/published/ja/APP_IPAD_PRO_129/04-a3053483-4f84-4b75-9114-6924c899ee15.png` (ja / APP_IPAD_PRO_129 / order 4)
- `reference/published/ja/APP_IPAD_PRO_3GEN_129/01-a24417b0-fe8a-4305-b522-c2b3d519c3b6.png` (ja / APP_IPAD_PRO_3GEN_129 / order 1)
- `reference/published/ja/APP_IPAD_PRO_3GEN_129/02-572a143b-d8e1-430b-99fb-743a9e9ef3b2.png` (ja / APP_IPAD_PRO_3GEN_129 / order 2)
- `reference/published/ja/APP_IPAD_PRO_3GEN_129/03-87221db0-5217-454b-8ed2-415222ed3b2b.png` (ja / APP_IPAD_PRO_3GEN_129 / order 3)
- `reference/published/ja/APP_IPAD_PRO_3GEN_129/04-dc01d96e-c959-4d04-a3b0-a55a46b7ec43.png` (ja / APP_IPAD_PRO_3GEN_129 / order 4)
- `reference/published/ja/APP_IPHONE_55/01-567acb82-1848-450f-bdda-d8bd125f6424.png` (ja / APP_IPHONE_55 / order 1)
- `reference/published/ja/APP_IPHONE_55/02-4d12199c-a53c-4d6c-9d2d-c8d323eb6b00.png` (ja / APP_IPHONE_55 / order 2)
- `reference/published/ja/APP_IPHONE_55/03-9fc98699-f3d7-4484-8a15-4294e4ffaeb9.png` (ja / APP_IPHONE_55 / order 3)
- `reference/published/ja/APP_IPHONE_55/04-3aa3f408-968a-44b7-b26b-a5bbe41c2654.png` (ja / APP_IPHONE_55 / order 4)
- `reference/published/ja/APP_IPHONE_67/01-16f2d54a-ba66-4e65-934e-cebbe66744c0.png` (ja / APP_IPHONE_67 / order 1)
- `reference/published/ja/APP_IPHONE_67/02-d0a76d89-f6b0-4f24-ae46-ef1fc4fbfdc7.png` (ja / APP_IPHONE_67 / order 2)
- `reference/published/ja/APP_IPHONE_67/03-7c13f574-131d-4693-b4ca-2e93264b58a7.png` (ja / APP_IPHONE_67 / order 3)
- `reference/published/ja/APP_IPHONE_67/04-bb220581-8106-49a2-a74e-fc0dc58468f4.png` (ja / APP_IPHONE_67 / order 4)

## ASO・conversion設計

- 目的: App Store product-page conversion（日本語の既存市場と、英語圏のパデル・テニス愛好者の新規市場）
- 主要価値: 参加者とコートを選ぶだけで、試合回数が偏らないダブルスの組み合わせを自動で作れる
- App Previewがない場合に検索結果へ出る先頭1〜3枚だけでも、対象ユーザー、主要価値、利用イメージまたは差別化が伝わる構成にする。
- 先頭画像は単独でもアプリの本質が分かるheroとして扱い、サムネイル相当の小さい表示でも見出しと実UIの主役が読める階層にする。
- 後続画像は1枚につき1つの主要benefitまたはfeatureへ集中し、同じ主張の言い換えだけで枚数を増やさない。
- 画像内keywordの詰め込みを検索順位施策として扱わない。画像は価値理解とconversion、keywords等はmetadataの課題として分離する。
- コピーは下記Manifest値を厳守する。ASO briefとコピーが矛盾する場合は勝手に書き換えず、生成前に問題として報告する。

### 先頭3枚の役割

- `matches` / `primary-value`: 誰のためのアプリかと、組み合わせを自動で公平に作ってくれる結果を一目で伝える
- `start` / `core-flow`: 人数とコートを選ぶだけで始められる手軽さを見せる
- `setup` / `differentiator`: 固定ペアや休憩など、現場の事情に合わせられる柔軟さで他の組み合わせアプリと差をつける
- 差別化要因: 試合回数の少ない人を優先し、同じペア・同じ対戦が続きにくい組み合わせを自動で作る / 固定ペアを最大10組まで登録し、一時停止・再開できる / 試合中の交代・入れ替え・休憩をその場で反映できる / 名前の登録なしで4〜16人の乱数表（Number Rotation）を作れる / アカウント不要で、通信のない場所でも使える
- 使用可能な根拠: 試合画面：2面の進行中の試合、固定ペア表示、経過時間、待機中の選手と試合回数（実画面） / 開始画面：人数・コート数・記録の設定だけで組み合わせを作るフォーム（実画面） / 試合設定：固定ペアの有効・一時停止と参加者のオン・オフ（実画面） / 選手の操作：待機中・同じ試合・別コートに分かれた交代候補（実画面） / 最終結果：同率を尊重した表彰台と全員の成績（実画面） / 乱数表：8人・全210試合の対戦表と現在の試合（実画面）
- 検証仮説: 先頭画像を旧ホーム（機能の入口一覧）から、実際の試合画面と『組み合わせはおまかせ』という結果訴求に変えると、検索結果からのページ閲覧→ダウンロード転換率が上がる

### ローカライズ方針

- **ja**: 「試合」「組み合わせ」「乱数表」はパデル・テニス愛好者が使う言葉のまま。短い見出し＋補足の2段で、見出しは2行以内
- **en-US**: 2ペアの1ゲームは match、1日の集まりは session。乱数表は独自名の Number Rotation と呼ぶ。Americano・Mexicano とは名乗らない。見出しは sentence case で2行以内

## アプリ固有の注意事項

- アプリ画面は撮影画像をそのまま使い、文字・選手名・数値・ボタンを描き直さない
- Americano・Mexicanoなど他の大会形式の名前を、見出し・装飾・バッジに使わない
- 絵文字は使わない（公開中の旧スクショの絵文字は引き継がない）
- iPhoneとiPadで同じテンプレートを使い、6枚すべてで見出しの位置と書体をそろえる
- 実装にない機能（アカウント、オンライン共有、通知、大会運営、ランキングの公開など）を示唆しない
- 日本語と英語で同じ主張にそろえ、片方の言語だけ情報を足さない

## 掲載順とコピー（ja / en-US）

見出し内の改行位置を維持してください。

### 01-matches

- **ja** 見出し: `組み合わせは / アプリにおまかせ` / サブ: `試合回数をそろえて、ダブルスを自動で作成`
- **en-US** 見出し: `Fair doubles, / made for you` / サブ: `Auto-pairing keeps everyone's match count even`

### 02-start

- **ja** 見出し: `人数とコートを / 選ぶだけ` / サブ: `名前の登録なしで、すぐに始められる`
- **en-US** 見出し: `Pick players & courts. / That's it.` / サブ: `Start right away. No names needed.`

### 03-setup

- **ja** 見出し: `固定ペアも / 休憩も自由に` / サブ: `固定ペアは最大10組。参加のオン・オフもその場で`
- **en-US** 見出し: `Fixed pairs, / your way` / サブ: `Up to 10 fixed pairs. Sit players out anytime.`

### 04-swap

- **ja** 見出し: `急なメンバー変更も / すぐ対応` / サブ: `交代・入れ替えは選手名をタップするだけ`
- **en-US** 見出し: `Swap players / in a tap` / サブ: `Late arrivals and early leavers, handled mid-session`

### 05-standings

- **ja** 見出し: `勝敗を記録して / 順位を発表` / サブ: `最終結果はPDFで保存・共有`
- **en-US** 見出し: `Record results, / crown the winners` / サブ: `Final standings with a podium. Share as PDF.`

### 06-rotation

- **ja** 見出し: `名前なしでも / 乱数表ですぐ` / サブ: `4〜16人の対戦表を自動で作成`
- **en-US** 見出し: `No names? / Use Number Rotation` / サブ: `Instant match tables for 4–16 players`

## 素材チェック

- `ja__iphone-6.3__01-matches.png`: OK
- `ja__iphone-6.3__02-start.png`: OK
- `ja__iphone-6.3__03-setup.png`: OK
- `ja__iphone-6.3__04-swap.png`: OK
- `ja__iphone-6.3__05-standings.png`: OK
- `ja__iphone-6.3__06-rotation.png`: OK
- `ja__iphone-6.9__01-matches.png`: OK
- `ja__iphone-6.9__02-start.png`: OK
- `ja__iphone-6.9__03-setup.png`: OK
- `ja__iphone-6.9__04-swap.png`: OK
- `ja__iphone-6.9__05-standings.png`: OK
- `ja__iphone-6.9__06-rotation.png`: OK
- `ja__ipad-13__01-matches.png`: OK
- `ja__ipad-13__02-start.png`: OK
- `ja__ipad-13__03-setup.png`: OK
- `ja__ipad-13__04-swap.png`: OK
- `ja__ipad-13__05-standings.png`: OK
- `ja__ipad-13__06-rotation.png`: OK
- `en-US__iphone-6.3__01-matches.png`: OK
- `en-US__iphone-6.3__02-start.png`: OK
- `en-US__iphone-6.3__03-setup.png`: OK
- `en-US__iphone-6.3__04-swap.png`: OK
- `en-US__iphone-6.3__05-standings.png`: OK
- `en-US__iphone-6.3__06-rotation.png`: OK
- `en-US__iphone-6.9__01-matches.png`: OK
- `en-US__iphone-6.9__02-start.png`: OK
- `en-US__iphone-6.9__03-setup.png`: OK
- `en-US__iphone-6.9__04-swap.png`: OK
- `en-US__iphone-6.9__05-standings.png`: OK
- `en-US__iphone-6.9__06-rotation.png`: OK
- `en-US__ipad-13__01-matches.png`: OK
- `en-US__ipad-13__02-start.png`: OK
- `en-US__ipad-13__03-setup.png`: OK
- `en-US__ipad-13__04-swap.png`: OK
- `en-US__ipad-13__05-standings.png`: OK
- `en-US__ipad-13__06-rotation.png`: OK

新規UI素材: 36/36枚。
公開版参照素材: 16枚。

## 公式設計根拠

- https://developer.apple.com/app-store/product-page/
- https://developer.apple.com/app-store/discoverability/
- https://developer.apple.com/app-store/product-page-optimization/
