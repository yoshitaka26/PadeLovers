#!/bin/bash
# PadeLovers の検証。ビルドとテストを1回で行い、失敗したら0以外で終了する。
# Stop フック(Scripts/hooks/verify-on-stop.sh)、Skill spec-driven-dev の完了監査、
# Skill release-checklist、Skill ship-to-testflight から呼ぶ。手動でも実行できる。
# DevDocs/templates/verify から生成した。共通の直しは雛形にも入れる。
#
# 環境変数:
#   VERIFY_CONFIGURATION  Debug(既定) / Release
#   VERIFY_SIMULATOR      テストに使う機種名(既定: 利用可能な最新の iPhone Pro)
#   VERIFY_SKIP_TESTS     1 ならビルドまでで終える
set -uo pipefail
cd "$(dirname "$0")/.."

PROJECT="PadeLovers.xcworkspace"
SCHEME="PadeLovers"
TEST_SCHEME="PadeLovers"
SOURCE_DIR="PadeLovers"
# xcodeproj がアプリのフォルダ直下にあるときは、ビルド出力をプロジェクトの外に置く。
# 中に置くと、Xcode のスクリプトのサンドボックスや SwiftLint が SPM の取得物に当たってビルドが失敗する
DERIVED_DATA="$HOME/Library/Developer/Xcode/DerivedData/verify-PadeLovers"
CONFIGURATION="${VERIFY_CONFIGURATION:-Debug}"
# スクリーンショット撮影用の UI テストは時間がかかり、目的も掲載画像の撮影なので検証には使わない
UNIT_TEST_TARGETS="PadeLoversTests"

LOG_DIR="build/verify"
mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/last.log"
: > "$LOG"
failed=0

step() { echo "== $1" | tee -a "$LOG"; }

step "設定ファイルの検査"
while IFS= read -r f; do
  if ! plutil -lint "$f" >>"$LOG" 2>&1; then
    echo "plist が壊れている: $f" | tee -a "$LOG"; failed=1
  fi
done < <(find "$SOURCE_DIR" -name 'remote_config_defaults*.plist' -not -path '*/build/*')
if ! find "$SOURCE_DIR" -name '*.json' -not -path '*/build/*' -not -path '*.xcassets/*' -print0 \
    | /usr/bin/python3 -c '
import json, sys
bad = 0
for p in sys.stdin.buffer.read().decode().split("\0"):
    if not p:
        continue
    try:
        json.load(open(p, encoding="utf-8"))
    except Exception as e:
        print(f"JSON が壊れている: {p}: {e}")
        bad = 1
sys.exit(bad)' >>"$LOG" 2>&1; then
  echo "JSON が壊れている(詳細は下)" | tee -a "$LOG"; failed=1
fi

step "ビルド($CONFIGURATION, generic iOS Simulator)"
# 機種名を固定すると Xcode の更新で壊れるため、ビルドは generic を使う
if ! xcodebuild -workspace "$PROJECT" -scheme "$SCHEME" -configuration "$CONFIGURATION" \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$DERIVED_DATA" \
    -quiet build >>"$LOG" 2>&1; then
  echo "ビルドに失敗した" | tee -a "$LOG"; failed=1
fi

if [ -n "$UNIT_TEST_TARGETS" ] && [ "$failed" = 0 ] && [ "${VERIFY_SKIP_TESTS:-0}" != "1" ]; then
  DEVICE="${VERIFY_SIMULATOR:-$(xcrun simctl list devices available | grep -oE 'iPhone [0-9]+ Pro' | sort -V | tail -1)}"
  step "単体テスト($DEVICE)"
  only=""
  for t in $UNIT_TEST_TARGETS; do only="$only -only-testing:$t"; done
  # 並列実行にすると元の機種の複製で動く。別のセッションが同じ機種で確認中でも画面を奪わない
  # shellcheck disable=SC2086
  if ! xcodebuild -workspace "$PROJECT" -scheme "$TEST_SCHEME" -destination "platform=iOS Simulator,name=${DEVICE}" \
      -derivedDataPath "$DERIVED_DATA" -parallel-testing-enabled YES -maximum-parallel-testing-workers 1 \
      $only -quiet test >>"$LOG" 2>&1; then
    echo "単体テストに失敗した" | tee -a "$LOG"; failed=1
  fi
fi

if [ "$failed" = 0 ]; then
  echo "VERIFY OK" | tee -a "$LOG"
else
  echo "---- 失敗の詳細(error を含む行、最大40行) ----"
  grep -E 'error:|❌|failed|壊れている' "$LOG" | head -40
  echo "VERIFY FAILED(全文: $LOG)"
fi
exit "$failed"
