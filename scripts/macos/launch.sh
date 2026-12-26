#!/bin/sh
set -eu

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

APP_BUNDLE="/Applications/Antigravity.app"
APP_BIN="$APP_BUNDLE/Contents/MacOS/Antigravity"
CLI_JS="$HOME/.local/share/antigravity-context-viewer/cli.js"
PLIST="$HOME/Library/LaunchAgents/com.elviscjn.antigravity-context-meter.plist"
LABEL="com.elviscjn.antigravity-context-meter"
UID_NUM=$(/usr/bin/id -u)
LOG_FILE="$HOME/Library/Logs/antigravity-context-meter.log"
LOCK_FILE="/tmp/antigravity-cn-launcher.lock"
CDP_PORT="58321"

resolve_node() {
  for cand in /opt/homebrew/bin/node /usr/local/bin/node "$(command -v node 2>/dev/null || true)"; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  return 1
}

NODE_BIN=$(resolve_node || echo "node")

ensure_resident_daemon() {
  if ! /bin/ps -axo args= | /usr/bin/grep -Fq "antigravity-context-viewer/cli.js watch"; then
    if [ -f "$PLIST" ]; then
      /bin/launchctl bootstrap "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || \
      /bin/launchctl kickstart "gui/$UID_NUM/$LABEL" >/dev/null 2>&1 || true
    fi
  fi
}

MAIN_LINE=$(/bin/ps -axo pid=,args= | /usr/bin/grep -F "$APP_BIN" | /usr/bin/grep -v "Antigravity Helper" | /usr/bin/head -n 1 || true)
MAIN_PID=$(printf '%s\n' "$MAIN_LINE" | /usr/bin/awk '{print $1}')

# 状态 2：已运行且带调试端口（中文模式）-> 仅置前聚焦，绝不重启
if [ -n "$MAIN_LINE" ] && printf '%s\n' "$MAIN_LINE" | /usr/bin/grep -Fq -- "--remote-debugging-port="; then
  /usr/bin/open -a "$APP_BUNDLE"
  ensure_resident_daemon
  if /usr/bin/curl -fsS --noproxy '*' --max-time 1 "http://127.0.0.1:${CDP_PORT}/json/version" >/dev/null 2>&1; then
    if [ -f "$CLI_JS" ]; then
      nohup "$NODE_BIN" "$CLI_JS" live --no-launch --chinese >> "$LOG_FILE" 2>&1 </dev/null &
    fi
  fi
  exit 0
fi

# 5 秒防抖锁（保护状态 1 冷启动 与 状态 3 英文切中文）
NOW=$(/bin/date +%s)
if [ -f "$LOCK_FILE" ]; then
  LAST=$(/bin/cat "$LOCK_FILE" 2>/dev/null || echo 0)
  DIFF=$((NOW - LAST))
  if [ "$DIFF" -ge 0 ] && [ "$DIFF" -lt 5 ]; then
    exit 0
  fi
fi
echo "$NOW" > "$LOCK_FILE"

ensure_resident_daemon

# 状态 3：正在以英文原版模式运行（无调试端口）-> 优雅退出后带 CDP 端口重开
if [ -n "$MAIN_PID" ]; then
  /bin/kill -TERM "$MAIN_PID" >/dev/null 2>&1 || true
  i=0
  while [ "$i" -lt 20 ]; do
    if ! /bin/ps -p "$MAIN_PID" >/dev/null 2>&1; then
      break
    fi
    /bin/sleep 0.3
    i=$((i + 1))
  done
fi

# 状态 1 & 状态 3 最终启动：原生拉起官方签名 App，由常驻守护动态注入中文与顶栏
/usr/bin/open -a "$APP_BUNDLE" --args --remote-debugging-port="$CDP_PORT"
exit 0
