#!/bin/sh
set -eu

# -----------------------------------------------------------------------------
# Antigravity 中文版 (antigravity-cn) — macOS 一键干净卸载器
# 绝不触碰官方 /Applications/Antigravity.app。
# -----------------------------------------------------------------------------

UID_NUM=$(/usr/bin/id -u)
LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"
VIEWER_DIR="${AG_CN_VIEWER_DIR:-$HOME/.local/share/antigravity-context-viewer}"
OPS_DIR="${AG_CN_OPS_DIR:-$HOME/.local/share/antigravity-zh-ops}"
LAUNCHER_APP="${AG_CN_LAUNCHER_APP:-/Applications/Antigravity 中文版.app}"
SKIP_LAUNCHCTL="${AG_CN_SKIP_LAUNCHCTL:-0}"

echo "==> 停止并移除 LaunchAgent 守护..."
for label in com.elviscjn.antigravity-context-meter com.antigravity-cn.autoupdate; do
  if [ "$SKIP_LAUNCHCTL" != "1" ]; then
    /bin/launchctl bootout "gui/$UID_NUM/$label" >/dev/null 2>&1 || true
  fi
  /bin/rm -f "$LAUNCH_AGENTS_DIR/${label}.plist"
done

if [ "$SKIP_LAUNCHCTL" != "1" ] && [ -f "$VIEWER_DIR/cli.js" ] && command -v node >/dev/null 2>&1; then
  node "$VIEWER_DIR/cli.js" stop-watch >/dev/null 2>&1 || true
fi

echo "==> 移除中文版启动器与本地运行时..."
/bin/rm -rf "$LAUNCHER_APP" "$VIEWER_DIR" "${VIEWER_DIR}.bak" "$OPS_DIR" "/tmp/antigravity-cn-launcher.lock"

echo ""
echo "✅ 卸载完成！官方 /Applications/Antigravity.app 未受任何影响。"
echo "   （如需同时删除个人统计与账号历史缓存，可手动移除 ~/Library/Application Support/AntigravityContextMeter）"
