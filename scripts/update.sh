#!/bin/sh
set -eu

# -----------------------------------------------------------------------------
# Antigravity 中文版 (antigravity-cn) — macOS 一键平滑升级器
# 保留用户当前已选预设（A1/A2）与汉化开关（--no-chinese），
# 自动拉取 manifest.json 对应的最新已验证黄金基线并重新应用补丁。
# -----------------------------------------------------------------------------

REPO_RAW="https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main"
OPS_DIR="${AG_CN_OPS_DIR:-$HOME/.local/share/antigravity-zh-ops}"
STATE_FILE="$OPS_DIR/state.json"

PRESET="a1"
CHINESE_FLAG=""
EXTRA_TAG="${1:-}"

if [ -f "$STATE_FILE" ] && command -v node >/dev/null 2>&1; then
  PRESET=$(node -e "try{console.log(JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')).preset||'a1')}catch{console.log('a1')}" "$STATE_FILE")
  ZH=$(node -e "try{console.log(JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')).chineseEnabled===false?'0':'1')}catch{console.log('1')}" "$STATE_FILE")
  if [ "$ZH" = "0" ]; then
    CHINESE_FLAG="--no-chinese"
  fi
fi

TAG_ARG=""
if [ -n "$EXTRA_TAG" ]; then
  if [ "$EXTRA_TAG" = "--tag" ] && [ -n "${2:-}" ]; then
    TAG_ARG="--tag $2"
  else
    TAG_ARG="--tag $EXTRA_TAG"
  fi
fi

SCRIPT_DIR=""
if [ -n "${0:-}" ] && [ -f "$0" ]; then
  SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
fi

echo "==> 正在平滑升级 Antigravity 中文版 (保留 preset=$PRESET ${CHINESE_FLAG:+--no-chinese})..."
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/install.sh" ]; then
  # shellcheck disable=SC2086
  exec /bin/sh "$SCRIPT_DIR/install.sh" --preset "$PRESET" $CHINESE_FLAG $TAG_ARG
else
  TMP_INSTALL=$(/usr/bin/mktemp "/tmp/agy-cn-update.XXXXXX.sh")
  trap '/bin/rm -f "$TMP_INSTALL"' EXIT INT TERM
  /usr/bin/curl -fsSL --max-time 25 "$REPO_RAW/scripts/install.sh" -o "$TMP_INSTALL"
  # shellcheck disable=SC2086
  /bin/sh "$TMP_INSTALL" --preset "$PRESET" $CHINESE_FLAG $TAG_ARG
fi
