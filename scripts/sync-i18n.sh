#!/bin/sh
set -eu

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

# -----------------------------------------------------------------------------
# 锁定主程序（避免自动覆盖本地 35 分钟过期阈值补丁与 A1 克制预设），
# 仅自动同步 Antigravity-Chinese-Localization 最新汉化词库并热生效。
# 特性：双日志 1MB 轮转、客户端版本变化即时检测、20 小时节流、原子替换。
# -----------------------------------------------------------------------------

OPS_DIR="$HOME/.local/share/antigravity-zh-ops"
STATE_FILE="$OPS_DIR/state.json"
DST="$HOME/.local/share/antigravity-context-viewer"
LOG_FILE="$HOME/Library/Logs/antigravity-autoupdate.log"
METER_LOG="$HOME/Library/Logs/antigravity-context-meter.log"
APP_PLIST="/Applications/Antigravity.app/Contents/Info.plist"
UID_NUM=$(/usr/bin/id -u)
THROTTLE_SECONDS=72000

resolve_node() {
  for cand in /opt/homebrew/bin/node /usr/local/bin/node "$(command -v node 2>/dev/null || true)"; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  echo "ERROR: node not found" >&2
  exit 1
}
NODE_BIN=$(resolve_node)

FORCE=0
if [ "${1:-}" = "--force" ]; then
  FORCE=1
fi

/bin/mkdir -p "$OPS_DIR" "$HOME/Library/Logs"

TMP_DIR=$(/usr/bin/mktemp -d "/tmp/agy-sync.XXXXXX")
cleanup() {
  /bin/rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

# 双日志安全轮转（超过 1MB 保留末尾 100KB）
if [ -f "$LOG_FILE" ]; then
  LOG_SIZE=$(/usr/bin/stat -f%z "$LOG_FILE" 2>/dev/null || echo 0)
  if [ "$LOG_SIZE" -gt 1048576 ]; then
    /usr/bin/tail -c 102400 "$LOG_FILE" > "$TMP_DIR/autoupdate.tail" && /bin/mv "$TMP_DIR/autoupdate.tail" "$LOG_FILE"
  fi
fi

if [ -f "$METER_LOG" ]; then
  METER_LOG_SIZE=$(/usr/bin/stat -f%z "$METER_LOG" 2>/dev/null || echo 0)
  if [ "$METER_LOG_SIZE" -gt 1048576 ]; then
    /usr/bin/tail -c 102400 "$METER_LOG" > "$TMP_DIR/meter.tail" && /bin/cat "$TMP_DIR/meter.tail" > "$METER_LOG"
  fi
fi

log() {
  printf '[%s] %s\n' "$(/bin/date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE"
  printf '%s\n' "$*"
}

PINNED_VER="1.0.65"
if [ -f "$DST/package.json" ]; then
  PINNED_VER=$("$NODE_BIN" -e "try{console.log(JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')).version||'1.0.65')}catch{console.log('1.0.65')}" "$DST/package.json" 2>/dev/null || echo "1.0.65")
fi

APP_VER=""
if [ -f "$APP_PLIST" ]; then
  APP_VER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_PLIST" 2>/dev/null || true)
fi

STATE_INFO=$("$NODE_BIN" -e "
const fs = require('fs');
let s = {};
try { s = JSON.parse(fs.readFileSync(process.argv[1], 'utf8')); } catch {}
const prevApp = s.appVersion || '';
const prevSha = s.i18nSha || '';
const prevUpdatedAt = s.updatedAt || '';
const lastMs = Date.parse(s.lastCheckedAt || s.updatedAt || '');
const ageSec = Number.isFinite(lastMs) ? Math.floor((Date.now() - lastMs) / 1000) : 9999999;
console.log(JSON.stringify({ prevApp, prevSha, prevUpdatedAt, ageSec }));
" "$STATE_FILE" 2>/dev/null || echo '{"prevApp":"","prevSha":"","prevUpdatedAt":"","ageSec":9999999}')

PREV_APP_VER=$("$NODE_BIN" -e "console.log(JSON.parse(process.argv[1]).prevApp)" "$STATE_INFO")
PREV_I18N_SHA=$("$NODE_BIN" -e "console.log(JSON.parse(process.argv[1]).prevSha)" "$STATE_INFO")
PREV_UPDATED_AT=$("$NODE_BIN" -e "console.log(JSON.parse(process.argv[1]).prevUpdatedAt)" "$STATE_INFO")
AGE_SEC=$("$NODE_BIN" -e "console.log(JSON.parse(process.argv[1]).ageSec)" "$STATE_INFO")

if [ "$FORCE" -eq 0 ] && [ -n "$PREV_APP_VER" ] && [ "$PREV_APP_VER" = "$APP_VER" ] && [ "$AGE_SEC" -ge 0 ] && [ "$AGE_SEC" -lt "$THROTTLE_SECONDS" ]; then
  log "Skipped check (throttled: age=${AGE_SEC}s < ${THROTTLE_SECONDS}s, appVersion=${APP_VER:-unknown}, viewer=v$PINNED_VER)."
  exit 0
fi

if [ -n "$APP_VER" ] && [ "$PREV_APP_VER" != "$APP_VER" ]; then
  log "Detected Antigravity.app version change (${PREV_APP_VER:-none} -> $APP_VER); checking upstream i18n immediately."
fi

LATEST_SHA=$("$NODE_BIN" -e "
(async () => {
  const res = await fetch('https://api.github.com/repos/antigravity-cn-community/Antigravity-Chinese-Localization/commits/master', {
    headers: { 'User-Agent': 'antigravity-cn-sync' },
    signal: AbortSignal.timeout(10000)
  });
  if (!res.ok) throw new Error('i18n commit HTTP ' + res.status);
  const com = await res.json();
  if (!com || !com.sha) throw new Error('missing commit sha');
  console.log(com.sha);
})().catch(e => { console.error(e.message); process.exit(1); });
")

I18N_UPDATED=0
APP_CHANGED=0
if [ -n "$APP_VER" ] && [ "$PREV_APP_VER" != "$APP_VER" ]; then
  APP_CHANGED=1
fi

if [ "$FORCE" -eq 1 ] || [ "$APP_CHANGED" -eq 1 ] || [ "$PREV_I18N_SHA" != "$LATEST_SHA" ]; then
  log "Fetching latest i18n dictionary ($LATEST_SHA) for pinned viewer v$PINNED_VER (app=${APP_VER:-unknown})..."
  /usr/bin/curl -fsSL --max-time 25 \
    "https://raw.githubusercontent.com/antigravity-cn-community/Antigravity-Chinese-Localization/${LATEST_SHA}/src/dictionary.js" \
    -o "$TMP_DIR/dictionary.js"

  "$NODE_BIN" -e "
    const mod = require(process.argv[1]);
    const cnt = Object.keys(mod.dictionary || {}).length;
    if (cnt < 5000 || !mod.coreWords) {
      throw new Error('Invalid dictionary count: ' + cnt);
    }
  " "$TMP_DIR/dictionary.js"

  /bin/cp "$DST/i18n/zh-CN.json" "$TMP_DIR/zh-CN.json"
  MERGE_MSG=$("$NODE_BIN" "$OPS_DIR/merge-i18n.js" "$TMP_DIR/dictionary.js" "$TMP_DIR/zh-CN.json")

  /bin/cp "$TMP_DIR/zh-CN.json" "$DST/i18n/zh-CN.json.tmp"
  /bin/mv "$DST/i18n/zh-CN.json.tmp" "$DST/i18n/zh-CN.json"

  LIVE_RT_I18N="$HOME/Library/Application Support/AntigravityContextMeter/live-runtime/i18n"
  if [ -d "$LIVE_RT_I18N" ]; then
    /bin/cp "$DST/i18n/zh-CN.json" "$LIVE_RT_I18N/zh-CN.json.tmp"
    /bin/mv "$LIVE_RT_I18N/zh-CN.json.tmp" "$LIVE_RT_I18N/zh-CN.json"
  fi

  I18N_UPDATED=1
  log "Synced i18n: $MERGE_MSG"
fi

"$NODE_BIN" -e "
const fs = require('fs');
const [p, ver, appVer, sha, prevUpdated, updatedFlag] = process.argv.slice(1);
const nowIso = new Date().toISOString();
const tmp = p + '.tmp.' + process.pid;
fs.writeFileSync(tmp, JSON.stringify({
  viewerTag: 'v' + ver,
  viewerVersion: ver,
  viewerPinned: true,
  quotaStalePatchedMs: 2100000,
  preset: 'A1_classic_with_account_menu',
  appVersion: appVer,
  i18nSha: sha,
  lastCheckedAt: nowIso,
  updatedAt: updatedFlag === '1' ? nowIso : (prevUpdated || nowIso)
}, null, 2) + '\n');
fs.renameSync(tmp, p);
" "$STATE_FILE" "$PINNED_VER" "$APP_VER" "$LATEST_SHA" "$PREV_UPDATED_AT" "$I18N_UPDATED"

if [ "$I18N_UPDATED" -eq 1 ]; then
  /bin/launchctl kickstart -k "gui/$UID_NUM/com.elviscjn.antigravity-context-meter" >/dev/null 2>&1 || true
  log "Reloaded watcher with updated i18n dictionary."
else
  log "Already up to date (viewer=v$PINNED_VER, app=${APP_VER:-unknown}, i18n=$LATEST_SHA)."
fi
