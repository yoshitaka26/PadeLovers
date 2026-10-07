#!/bin/bash
# App Store スクリーンショットを撮影して raw/ に配置し、handoff/ を生成する。
#
# manifest.json を正として scheme / device / locale / shot を読み取り、
# ロケール×デバイスごとに UITest（AppStoreScreenshotUITests）を実行し、
# .xcresult から添付画像を取り出して <order>-<shot-id>.<format> にリネームする。
#
# 使い方:
#   Scripts/AppStoreScreenshots/capture_app_store_screenshots.sh [--locale <id>] [--device <id>]
#   引数なしで manifest の全ロケール×全デバイスを撮影する。
#
# 前提: Xcode / xcrun / python3。fastlane などは使わない。
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="$PROJECT_ROOT/AppStoreAssets/Screenshots/manifest.json"

# ── 撮影の副産物の後始末 ──────────────────────────────────────────
# xcodebuild test は実行のたびに ~/Library/Developer/XCTestDevices へ
# 約5GBのシミュレータクローンを作るが、自動では消さない。撮影を重ねると
# 静かに100GB超まで膨らむため、成功・失敗にかかわらず EXIT で回収する。
# 失敗時に .xcresult を残すかどうかはヘルパー側で status を見て判断する。
_capture_cleanup() {
  local status="${1:-$?}"
  local helper
  for helper in "$PROJECT_ROOT/../DevDocs/scripts/screenshot_capture_cleanup.sh" \
                "$HOME/LocalDeveMyApp/DevDocs/scripts/screenshot_capture_cleanup.sh"; do
    if [[ -x "$helper" ]]; then
      "$helper" "$PROJECT_ROOT" "$status" || true
      break
    fi
  done
  return 0
}
trap _capture_cleanup EXIT

ONLY_LOCALE=""
ONLY_DEVICE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --locale) ONLY_LOCALE="$2"; shift 2 ;;
    --device) ONLY_DEVICE="$2"; shift 2 ;;
    *) echo "不明な引数: $1" >&2; exit 1 ;;
  esac
done

if [[ ! -f "$MANIFEST" ]]; then
  echo "manifest.json が見つかりません: $MANIFEST" >&2
  exit 1
fi

# manifest から必要な値を取り出すヘルパ（python3 で JSON を読む）
mval() { python3 -c "import json,sys; print(json.load(open('$MANIFEST'))$1)"; }

SCHEME="$(mval "['app']['scheme']")"
PROJECT_PATH="$PROJECT_ROOT/$(mval "['app']['container']['path']")"
CONTAINER_TYPE="$(mval "['app']['container']['type']")"
VERSION="$(mval "['release']['version']")"
ROOT_REL="$(mval "['paths']['root']")"
RAW_DIR="$(mval "['paths']['raw']")"
FORMAT="$(mval "['paths']['format']")"

if [[ "$CONTAINER_TYPE" == "workspace" ]]; then
  CONTAINER_FLAG="-workspace"
else
  CONTAINER_FLAG="-project"
fi

# シミュレータの外観・ステータスバーをそろえる（再起動すると上書きが消えるので毎回呼ぶ）
prepare_simulator() {
  local udid="$1"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  # シミュレータごとの外観設定に左右されないよう、ライトモードで撮る
  xcrun simctl ui "$udid" appearance light
  # ステータスバーを固定する（時刻・電波・電池が撮影ごとに変わらないように）
  xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active \
    --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
}

# iPadのステータスバーの日付はシステムの言語で表示されるため、撮影するロケールに合わせて切り替える。
# 言語の変更は再起動後に反映される。
set_simulator_language() {
  local udid="$1" lang="$2" locale="$3"
  local current
  current="$(xcrun simctl spawn "$udid" defaults read -g AppleLanguages 2>/dev/null | tr -d ' \n()"' | cut -d, -f1)"
  if [[ "$current" != "$lang" ]]; then
    xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array "$lang"
    xcrun simctl spawn "$udid" defaults write -g AppleLocale -string "$locale"
    xcrun simctl shutdown "$udid" 2>/dev/null || true
    prepare_simulator "$udid"
  fi
}

# SwiftLint のビルドフェーズがプロジェクト配下の .swift をすべて検査するため、DerivedData は外に置く
DERIVED="$HOME/Library/Developer/Xcode/DerivedData/PadeLovers-Screenshots"
WORK="$PROJECT_ROOT/build/screenshot-capture"
mkdir -p "$WORK"

# 撮影対象のロケール/デバイスの id を列挙
LOCALE_IDS=$(python3 -c "import json;print(' '.join(l['id'] for l in json.load(open('$MANIFEST'))['locales']))")
DEVICE_IDS=$(python3 -c "import json;print(' '.join(d['id'] for d in json.load(open('$MANIFEST'))['devices']))")

# 1 デバイスぶんの build-for-testing 済みフラグ（同じ .app を使い回す）
BUILT_DEVICES=""

for DEVICE_ID in $DEVICE_IDS; do
  [[ -n "$ONLY_DEVICE" && "$ONLY_DEVICE" != "$DEVICE_ID" ]] && continue
  SIM_NAME="$(python3 -c "import json;print(next(d['simulator'] for d in json.load(open('$MANIFEST'))['devices'] if d['id']=='$DEVICE_ID'))")"
  # 同名の機種が複数あっても撮影先が揺れないよう、最初に見つかった1台のUDIDで指定する
  SIM_UDID="$(xcrun simctl list devices available | grep -F "    $SIM_NAME (" | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}')"
  if [[ -z "$SIM_UDID" ]]; then
    echo "シミュレータが見つかりません: $SIM_NAME（xcrun simctl list devices available で確認）" >&2
    exit 1
  fi
  DEST="platform=iOS Simulator,id=$SIM_UDID"

  prepare_simulator "$SIM_UDID"

  # デバイスごとに 1 回だけビルド
  if [[ " $BUILT_DEVICES " != *" $DEVICE_ID "* ]]; then
    echo "▶︎ build-for-testing: $SIM_NAME"
    xcodebuild build-for-testing \
      -scheme "$SCHEME" "$CONTAINER_FLAG" "$PROJECT_PATH" \
      -destination "$DEST" -derivedDataPath "$DERIVED" \
      -quiet
    BUILT_DEVICES="$BUILT_DEVICES $DEVICE_ID"
  fi

  for LOCALE_ID in $LOCALE_IDS; do
    [[ -n "$ONLY_LOCALE" && "$ONLY_LOCALE" != "$LOCALE_ID" ]] && continue
    LANG_CODE="$(python3 -c "import json;print(next(l['appleLanguages'][0] for l in json.load(open('$MANIFEST'))['locales'] if l['id']=='$LOCALE_ID'))")"
    LOCALE_CODE="$(python3 -c "import json;print(next(l['appleLocale'] for l in json.load(open('$MANIFEST'))['locales'] if l['id']=='$LOCALE_ID'))")"

    echo "▶︎ capture: locale=$LOCALE_ID device=$DEVICE_ID"
    set_simulator_language "$SIM_UDID" "$LANG_CODE" "$LOCALE_CODE"
    RESULT="$WORK/$LOCALE_ID-$DEVICE_ID.xcresult"
    rm -rf "$RESULT"

    # TEST_RUNNER_ 接頭辞の環境変数はテストランナーへ引き継がれる（Xcode が接頭辞を外す）
    TEST_RUNNER_SCREENSHOT_LANGUAGE="$LANG_CODE" \
    TEST_RUNNER_SCREENSHOT_LOCALE="$LOCALE_CODE" \
    xcodebuild test-without-building \
      -scheme "$SCHEME" "$CONTAINER_FLAG" "$PROJECT_PATH" \
      -destination "$DEST" -derivedDataPath "$DERIVED" \
      -resultBundlePath "$RESULT" \
      -only-testing:PadeLoversUITests \
      -quiet

    # 添付を取り出す
    EXPORT="$WORK/$LOCALE_ID-$DEVICE_ID-attachments"
    rm -rf "$EXPORT"; mkdir -p "$EXPORT"
    xcrun xcresulttool export attachments --path "$RESULT" --output-path "$EXPORT"

    # rawはロケール・デバイス別に保持し、handoff生成時だけフラット化する。
    OUT_DIR="$PROJECT_ROOT/$ROOT_REL/$VERSION/$LOCALE_ID/$DEVICE_ID/$RAW_DIR"
    mkdir -p "$OUT_DIR"

    # export の manifest.json を解析。添付名の shot-id で manifest の掲載順を引き、
    # <order>-<shot>.png としてrawへ出力する。
    python3 - "$EXPORT" "$OUT_DIR" "$FORMAT" "$MANIFEST" <<'PY'
import json, os, sys, shutil, re
export_dir, out_dir, fmt, man = sys.argv[1:5]
order_by_id = {s["id"]: s["order"] for s in json.load(open(man))["shots"]}
manifest = json.load(open(os.path.join(export_dir, "manifest.json")))
# 添付名 "<NN>-<shot-id>_<n>_<uuid>.png" から shot-id を取り出す。
pattern = re.compile(r"^\d{2}-([a-z0-9-]+?)(?:_\d+_[0-9A-Fa-f-]+)?$")
count = 0
for test in manifest:
    for att in test.get("attachments", []):
        name = att.get("suggestedHumanReadableName") or att.get("name") or ""
        m = pattern.match(os.path.splitext(name)[0])
        exported = att.get("exportedFileName")
        if not m or not exported:
            continue
        sid = m.group(1)
        order = order_by_id.get(sid)
        if order is None:
            continue
        dst = os.path.join(out_dir, f"{order:02d}-{sid}.{fmt}")
        shutil.copyfile(os.path.join(export_dir, exported), dst)
        print(f"  saved {os.path.basename(dst)}")
        count += 1
if count == 0:
    print("  ⚠️ 添付が見つかりませんでした。", file=sys.stderr); sys.exit(1)
PY
  done
done

# 依頼プロンプトとnamespaced画像をhandoffへ生成する。
BUNDLE_ARGS=(--manifest "$MANIFEST")
if [[ -n "$ONLY_LOCALE" || -n "$ONLY_DEVICE" ]]; then
  BUNDLE_ARGS+=(--allow-incomplete)
fi
python3 "$(dirname "${BASH_SOURCE[0]}")/bundle_handoff.py" "${BUNDLE_ARGS[@]}"

echo "✅ 撮影とhandoff生成が完了しました。manifestのpaths.handoffをClaude Designへ渡してください。"
