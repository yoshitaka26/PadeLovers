#!/bin/bash
# Claude Code の Stop フック。ビルドに関わる変更があるときだけ Scripts/verify.sh を実行する。
# DevDocs/templates/verify から生成した。共通の直しは雛形にも入れる。
#
# 終了コード 0: 止まってよい / 2: stderr の内容を Claude に渡して作業を続けさせる
# SKIP_VERIFY_HOOK=1 で無効にできる。
#
# 判定を「HEAD の比較」ではなく「基準 HEAD から見た作業ツリーの内容」にしているのは、
# 検証後にそのままコミットしただけで、同じ内容をもう一度ビルドしないため。
set -uo pipefail

[ "${SKIP_VERIFY_HOOK:-0}" = "1" ] && exit 0
cd "$(dirname "$0")/../.." || exit 0
git rev-parse --verify -q HEAD >/dev/null || exit 0

STATE_DIR="build/verify"
STATE_FILE="$STATE_DIR/hook-state"       # 1行目: 基準 HEAD / 2行目: 検証済みの内容のハッシュ
FAIL_FILE="$STATE_DIR/hook-failures"     # 続けて失敗した回数
GIVE_UP_FILE="$STATE_DIR/hook-gave-up"   # 打ち切りを伝えた印。次の Stop を通すために使う
MAX_FAILURES=3
mkdir -p "$STATE_DIR"

# アプリのビルドに関わる場所だけを見る。AppStoreAssets や Scripts の JSON は掲載素材の管理用で、
# これらの変更のたびに数分のビルドを走らせても得るものがない
PATHSPECS=(
  ':(glob)PadeLovers/**/*.swift'
  ':(glob)**/project.pbxproj'
  ':(glob)PadeLovers/**/*.plist'
  ':(glob)PadeLovers/**/*.json'
  ':(glob)PadeLovers/**/*.xcstrings'
)

# $1 の HEAD から見て、未追跡を含めて変わっている対象ファイルの内容をハッシュにする。変更がなければ空を返す
content_hash() {
  local paths
  # quotepath を切らないと日本語のファイル名がエスケープされ、実在しないパスとして扱ってしまう
  paths="$( { git -c core.quotepath=off diff --name-only --no-renames "$1" -- "${PATHSPECS[@]}"
              git -c core.quotepath=off ls-files --others --exclude-standard -- "${PATHSPECS[@]}"; } | LC_ALL=C sort -u )"
  [ -z "$paths" ] && return 0
  while IFS= read -r p; do
    if [ -f "$p" ]; then
      printf '%s %s\n' "$p" "$(git hash-object --no-filters -- "$p")"
    else
      printf '%s deleted\n' "$p"
    fi
  done <<<"$paths" | shasum -a 256 | cut -d' ' -f1
}

save_state() { printf '%s\n%s\n' "$1" "$2" > "$STATE_FILE"; }
reset_failures() { rm -f "$FAIL_FILE" "$GIVE_UP_FILE"; }

# 前回の Stop で打ち切りを伝えたので、今回は通す(無限ループ防止)
if [ -f "$GIVE_UP_FILE" ]; then
  reset_failures
  exit 0
fi

head_now="$(git rev-parse HEAD)"

if [ -f "$STATE_FILE" ]; then
  base_head="$(sed -n 1p "$STATE_FILE")"
  saved_hash="$(sed -n 2p "$STATE_FILE")"
  # 基準の HEAD が履歴から消えていたら比較できないので、状態なしとして扱う
  git cat-file -e "${base_head:-none}^{commit}" 2>/dev/null || { base_head=""; saved_hash=""; }
else
  base_head=""
  saved_hash=""
fi

if [ -n "$base_head" ]; then
  current_hash="$(content_hash "$base_head")"
  if [ "$current_hash" = "$saved_hash" ]; then
    reset_failures
    exit 0
  fi
else
  # 初回は、変更が無ければ今の HEAD を基準として記録するだけにする
  current_hash="$(content_hash "$head_now")"
  if [ -z "$current_hash" ]; then
    save_state "$head_now" ""
    reset_failures
    exit 0
  fi
fi

# 検証の前に内容を控える。ビルド中に編集された場合は、次の Stop で検証し直される
hash_for_new_head="$(content_hash "$head_now")"

# フックではビルドまでにする。テストまで走らせると、高負荷時に1回9分ほど Stop を止め、シミュレータの複製も起動する
# (2026-11-05 AstroMaster の実測: ビルドだけ 102 秒、テスト込み 522 秒)。テストは完了監査と配信前の verify.sh で通す。
# 含めたいときは VERIFY_SKIP_TESTS=0 を渡す
if output="$(VERIFY_SKIP_TESTS="${VERIFY_SKIP_TESTS:-1}" ./Scripts/verify.sh 2>&1)"; then
  save_state "$head_now" "$hash_for_new_head"
  reset_failures
  exit 0
fi

failures="$(cat "$FAIL_FILE" 2>/dev/null || echo 0)"
failures=$((failures + 1))

{
  echo "Scripts/verify.sh が失敗した($failures/$MAX_FAILURES 回目)。"
  echo "$output"
} >&2

if [ "$failures" -ge "$MAX_FAILURES" ]; then
  echo "${MAX_FAILURES}回続けて失敗した。これ以上直さず、失敗の内容をユーザーに報告して終了すること。" >&2
  rm -f "$FAIL_FILE"
  : > "$GIVE_UP_FILE"
else
  echo "$failures" > "$FAIL_FILE"
fi
exit 2
