#!/bin/sh
set -eu

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

# -----------------------------------------------------------------------------
# Antigravity 中文版 (antigravity-cn) — macOS 一键免改盘安装器 (v1.1.0)
# 承诺：绝对不修改 /Applications/Antigravity.app，100% 保留 Google 官方签名。
# 参数：
#   --preset a1|a2   a1=经典顶栏+左下角切号菜单（默认），a2=100%纯净原版设置
#   --no-chinese     关闭 DOM 汉化注入（适配未来官方原生中文，仅保留增强功能）
#   --tag <tag>      指定上游版本标签，或传 latest 尝试最新稳定版（逃生模式）
# -----------------------------------------------------------------------------

REPO_RAW="https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main"
VIEWER_REPO="elviscjn-cjn/antigravity-context-viewer"
I18N_REPO="antigravity-cn-community/Antigravity-Chinese-Localization"

PRESET="a1"
ENABLE_CHINESE=1
CUSTOM_TAG="${AG_CN_VIEWER_TAG:-}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --preset)
      PRESET="${2:-a1}"
      shift 2
      ;;
    --preset=*)
      PRESET="${1#*=}"
      shift
      ;;
    --no-chinese)
      ENABLE_CHINESE=0
      shift
      ;;
    --chinese)
      ENABLE_CHINESE=1
      shift
      ;;
    --tag)
      CUSTOM_TAG="${2:-}"
      shift 2
      ;;
    --tag=*)
      CUSTOM_TAG="${1#*=}"
      shift
      ;;
    -h|--help)
      echo "Usage: install.sh [--preset a1|a2] [--no-chinese] [--tag <tag|latest>]"
      exit 0
      ;;
    *)
      echo "WARN: ignoring unknown argument: $1" >&2
      shift
      ;;
  esac
done

case "$PRESET" in
  a1|A1) PRESET="a1" ;;
  a2|A2) PRESET="a2" ;;
  *)
    echo "ERROR: 无效预设 '$PRESET'，仅支持 a1 或 a2。" >&2
    exit 1
    ;;
esac

VIEWER_DIR="${AG_CN_VIEWER_DIR:-$HOME/.local/share/antigravity-context-viewer}"
OPS_DIR="${AG_CN_OPS_DIR:-$HOME/.local/share/antigravity-zh-ops}"
METER_STATE_DIR="$HOME/Library/Application Support/AntigravityContextMeter"
AGY_CONFIG_DIR="$HOME/.gemini/antigravity"
LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"
METER_PLIST="$LAUNCH_AGENTS_DIR/com.elviscjn.antigravity-context-meter.plist"
SYNC_PLIST="$LAUNCH_AGENTS_DIR/com.antigravity-cn.autoupdate.plist"
LEGACY_SYNC_PLIST="$LAUNCH_AGENTS_DIR/com.junzi.antigravity-zh-autoupdate.plist"
OFFICIAL_APP="${AG_CN_OFFICIAL_APP:-/Applications/Antigravity.app}"
LAUNCHER_APP="${AG_CN_LAUNCHER_APP:-/Applications/Antigravity 中文版.app}"
SKIP_LAUNCHCTL="${AG_CN_SKIP_LAUNCHCTL:-0}"
FORCE_NO_GIT="${AG_CN_NO_GIT:-0}"
UID_NUM=$(/usr/bin/id -u)

SCRIPT_DIR=""
if [ -n "${0:-}" ] && [ -f "$0" ]; then
  SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
fi

fetch_or_copy() {
  rel="$1"
  dst="$2"
  if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/$rel" ]; then
    /bin/cp "$SCRIPT_DIR/$rel" "$dst"
  else
    /usr/bin/curl -fsSL --max-time 25 "$REPO_RAW/scripts/$rel" -o "$dst"
  fi
}

echo "==> 检查运行环境 (preset=$PRESET, chinese=$ENABLE_CHINESE)..."
if [ "$(uname -s)" != "Darwin" ]; then
  echo "ERROR: 本脚本仅适用于 macOS，Windows 请使用 scripts/install.ps1" >&2
  exit 1
fi
if [ ! -d "$OFFICIAL_APP" ]; then
  echo "ERROR: 未找到 ${OFFICIAL_APP}，请先安装官方 Antigravity 客户端。" >&2
  exit 1
fi

NODE_BIN=""
for cand in /opt/homebrew/bin/node /usr/local/bin/node "$(command -v node 2>/dev/null || true)"; do
  if [ -n "$cand" ] && [ -x "$cand" ]; then
    NODE_BIN="$cand"
    break
  fi
done
if [ -z "$NODE_BIN" ]; then
  echo "ERROR: 未检测到 Node.js (>= 22.4.0)。请先安装：brew install node" >&2
  exit 1
fi
NODE_MAJOR=$("$NODE_BIN" -e "console.log(process.versions.node.split('.')[0])")
if [ "$NODE_MAJOR" -lt 22 ]; then
  echo "ERROR: Node.js 版本过低（当前 $("$NODE_BIN" -v)），需要 >= 22.4.0。" >&2
  exit 1
fi
command -v curl >/dev/null 2>&1 || { echo "ERROR: 缺少 curl 命令。" >&2; exit 1; }

/bin/mkdir -p "$OPS_DIR" "$METER_STATE_DIR" "$AGY_CONFIG_DIR" "$LAUNCH_AGENTS_DIR" "$HOME/Library/Logs"

TMP_DIR=$(/usr/bin/mktemp -d "/tmp/agy-cn-install.XXXXXX")
cleanup() {
  /bin/rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

# 读取单一真相源 manifest.json
MANIFEST_FILE="$TMP_DIR/manifest.json"
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/../manifest.json" ]; then
  /bin/cp "$SCRIPT_DIR/../manifest.json" "$MANIFEST_FILE"
else
  /usr/bin/curl -fsSL --max-time 15 "$REPO_RAW/manifest.json" -o "$MANIFEST_FILE" 2>/dev/null || \
    printf '%s\n' '{"verifiedViewerTag":"v1.0.65","i18n":{"sha":""}}' > "$MANIFEST_FILE"
fi

MANIFEST_TAG=$("$NODE_BIN" -e "try{console.log(JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')).verifiedViewerTag||'v1.0.65')}catch{console.log('v1.0.65')}" "$MANIFEST_FILE")
MANIFEST_I18N_SHA=$("$NODE_BIN" -e "try{console.log((JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')).i18n||{}).sha||'')}catch{console.log('')}" "$MANIFEST_FILE")

if [ "$CUSTOM_TAG" = "latest" ]; then
  echo "==> 逃生模式：正在查询上游最新稳定 Release..."
  VIEWER_TAG=$("$NODE_BIN" -e "
    (async () => {
      const res = await fetch('https://api.github.com/repos/$VIEWER_REPO/releases/latest', {
        headers: { 'User-Agent': 'antigravity-cn-installer' },
        signal: AbortSignal.timeout(10000)
      });
      if (!res.ok) throw new Error('HTTP ' + res.status);
      const rel = await res.json();
      console.log(rel.tag_name);
    })().catch(e => { console.error(e.message); process.exit(1); });
  ")
elif [ -n "$CUSTOM_TAG" ]; then
  VIEWER_TAG="$CUSTOM_TAG"
else
  VIEWER_TAG="$MANIFEST_TAG"
fi

echo "==> 拷贝运维、补丁与诊断脚本到 $OPS_DIR ..."
fetch_or_copy "apply-patches.js" "$OPS_DIR/apply-patches.js"
fetch_or_copy "merge-i18n.js" "$OPS_DIR/merge-i18n.js"
fetch_or_copy "sync-i18n.sh" "$OPS_DIR/sync-i18n.sh"
fetch_or_copy "verify-live-ui.js" "$OPS_DIR/verify-live-ui.js"
fetch_or_copy "doctor.js" "$OPS_DIR/doctor.js"
fetch_or_copy "update.sh" "$OPS_DIR/update.sh"
/bin/chmod +x "$OPS_DIR/sync-i18n.sh" "$OPS_DIR/verify-live-ui.js" "$OPS_DIR/doctor.js" "$OPS_DIR/update.sh"

echo "==> 下载上游运行时 ($VIEWER_REPO @ $VIEWER_TAG)..."
/bin/rm -rf "$TMP_DIR/viewer"
if [ "$FORCE_NO_GIT" != "1" ] && command -v git >/dev/null 2>&1; then
  git clone --depth 1 --branch "$VIEWER_TAG" "https://github.com/${VIEWER_REPO}.git" "$TMP_DIR/viewer" >/dev/null 2>&1
  /bin/rm -rf "$TMP_DIR/viewer/.git"
else
  echo "   (使用免 git tarball 通道下载)"
  /bin/mkdir -p "$TMP_DIR/tar_extract"
  /usr/bin/curl -fsSL --max-time 60 \
    "https://codeload.github.com/${VIEWER_REPO}/tar.gz/refs/tags/${VIEWER_TAG}" \
    | /usr/bin/tar -xz -C "$TMP_DIR/tar_extract"
  EXTRACTED_DIR=$(/usr/bin/find "$TMP_DIR/tar_extract" -mindepth 1 -maxdepth 1 -type d | /usr/bin/head -n 1)
  if [ -z "$EXTRACTED_DIR" ]; then
    echo "ERROR: tarball 解压失败。" >&2
    exit 1
  fi
  /bin/mv "$EXTRACTED_DIR" "$TMP_DIR/viewer"
fi

LATEST_SHA="$MANIFEST_I18N_SHA"
if [ "$ENABLE_CHINESE" -eq 1 ]; then
  echo "==> 合并社区最新汉化词库 ($I18N_REPO)..."
  LATEST_SHA=$("$NODE_BIN" -e "
    (async () => {
      const res = await fetch('https://api.github.com/repos/$I18N_REPO/commits/master', {
        headers: { 'User-Agent': 'antigravity-cn-installer' },
        signal: AbortSignal.timeout(10000)
      });
      if (!res.ok) throw new Error('HTTP ' + res.status);
      const d = await res.json();
      console.log(d.sha);
    })().catch(() => { if (process.argv[1]) console.log(process.argv[1]); else process.exit(1); });
  " "$MANIFEST_I18N_SHA")
  /usr/bin/curl -fsSL --max-time 25 \
    "https://raw.githubusercontent.com/${I18N_REPO}/${LATEST_SHA}/src/dictionary.js" \
    -o "$TMP_DIR/dictionary.js"
  "$NODE_BIN" "$OPS_DIR/merge-i18n.js" "$TMP_DIR/dictionary.js" "$TMP_DIR/viewer/i18n/zh-CN.json"
else
  echo "==> 已指定 --no-chinese，跳过汉化词库合并（官方原生中文模式）。"
fi

echo "==> 应用语义化 35 分钟额度过期阈值补丁并审计开关..."
"$NODE_BIN" "$OPS_DIR/apply-patches.js" "$TMP_DIR/viewer" --audit-switches

echo "==> 原子部署运行时到 $VIEWER_DIR ..."
if [ -d "$VIEWER_DIR" ]; then
  /bin/rm -rf "${VIEWER_DIR}.bak"
  /bin/mv "$VIEWER_DIR" "${VIEWER_DIR}.bak"
fi
/bin/mv "$TMP_DIR/viewer" "$VIEWER_DIR"
/bin/rm -rf "$METER_STATE_DIR/live-runtime"

echo "==> 写入预设配置 (preset=$PRESET, chinese=$ENABLE_CHINESE)..."
"$NODE_BIN" -e "
const fs = require('fs');
const path = require('path');
const [stateDir, cfgDir, preset, zhFlag] = process.argv.slice(1);
const chineseOn = zhFlag === '1';

const modPath = path.join(stateDir, 'modules.json');
let mod = { schemaVersion: '0.8.8', modules: {} };
try { mod = JSON.parse(fs.readFileSync(modPath, 'utf8')); } catch {}
mod.modules = mod.modules || {};
mod.modules.meter = { ...(mod.modules.meter || {}), enabled: true };
mod.modules.chinese = {
  ...(mod.modules.chinese || {}),
  enabled: chineseOn,
  language: chineseOn ? 'zh-CN' : 'en',
  brandTitle: 'english',
  desktopOnly: true,
  lastUpdated: new Date().toISOString()
};
fs.writeFileSync(modPath, JSON.stringify(mod, null, 2) + '\n', 'utf8');

const planPath = path.join(cfgDir, 'custom_plan_v1.json');
let cp = { version: 1, updatedAt: new Date().toISOString(), uiPreferences: {} };
try { cp = JSON.parse(fs.readFileSync(planPath, 'utf8')); } catch {}
cp.uiPreferences = {
  ...(cp.uiPreferences || {}),
  autoQuotaRefreshEnabled: true,
  autoQuotaRefreshIntervalMin: 15,
  perTurnQuotaStatsEnabled: true,
  directBackupAccountQuotaQueryEnabled: false,
  topbarUsageStyle: 'classic',
  mainCapsuleEnabled: false,
  sidebarAccountWidgetEnabled: preset === 'a1',
  sessionFourViewsEnabled: false,
  sessionStatusPillEnabled: false,
  radialOrbEnabled: false,
  floatingOrbHidden: true,
  radialBottombarEnabled: false,
  showTopbarThemeSwitch: false
};
cp.updatedAt = new Date().toISOString();
fs.writeFileSync(planPath, JSON.stringify(cp, null, 2) + '\n', 'utf8');
" "$METER_STATE_DIR" "$AGY_CONFIG_DIR" "$PRESET" "$ENABLE_CHINESE"

echo "==> 构建原生图标启动器 ${LAUNCHER_APP}（零改动官方 App）..."
/bin/mkdir -p "$TMP_DIR/AntigravityCN.app/Contents/MacOS" "$TMP_DIR/AntigravityCN.app/Contents/Resources"
fetch_or_copy "macos/launch.sh" "$TMP_DIR/AntigravityCN.app/Contents/Resources/launch.sh"
/bin/chmod +x "$TMP_DIR/AntigravityCN.app/Contents/Resources/launch.sh"

for asset in Assets.car icon.icns; do
  if [ -f "$OFFICIAL_APP/Contents/Resources/$asset" ]; then
    /bin/cp "$OFFICIAL_APP/Contents/Resources/$asset" "$TMP_DIR/AntigravityCN.app/Contents/Resources/$asset"
  fi
done

if command -v clang >/dev/null 2>&1; then
  fetch_or_copy "macos/launcher.c" "$TMP_DIR/launcher.c"
  clang -O2 -Wall -Wextra "$TMP_DIR/launcher.c" -o "$TMP_DIR/AntigravityCN.app/Contents/MacOS/AntigravityCN"
else
  cat > "$TMP_DIR/AntigravityCN.app/Contents/MacOS/AntigravityCN" <<'EOF'
#!/bin/sh
DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec /bin/sh "$DIR/Resources/launch.sh"
EOF
fi
/bin/chmod +x "$TMP_DIR/AntigravityCN.app/Contents/MacOS/AntigravityCN"

cat > "$TMP_DIR/AntigravityCN.app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDisplayName</key>
  <string>Antigravity 中文版</string>
  <key>CFBundleExecutable</key>
  <string>AntigravityCN</string>
  <key>CFBundleIconFile</key>
  <string>icon.icns</string>
  <key>CFBundleIconName</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.qinxujunai.antigravity-cn.launcher</string>
  <key>CFBundleName</key>
  <string>Antigravity 中文版</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.1.0</string>
  <key>CFBundleVersion</key>
  <string>1.1.0</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

/usr/bin/codesign --force --deep --sign - "$TMP_DIR/AntigravityCN.app" >/dev/null 2>&1
/bin/rm -rf "$LAUNCHER_APP"
/bin/mv "$TMP_DIR/AntigravityCN.app" "$LAUNCHER_APP"

CHINESE_ARG_XML=""
if [ "$ENABLE_CHINESE" -eq 1 ]; then
  CHINESE_ARG_XML="    <string>--chinese</string>"
fi

echo "==> 生成 LaunchAgent 配置（常驻守护与防休眠每日词库同步）..."
cat > "$METER_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.elviscjn.antigravity-context-meter</string>
  <key>ProgramArguments</key>
  <array>
    <string>$NODE_BIN</string>
    <string>$VIEWER_DIR/cli.js</string>
    <string>watch</string>
    <string>--no-launch</string>
    <string>--persistent</string>
    <string>--live-only</string>
$CHINESE_ARG_XML
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    <key>HOME</key>
    <string>$HOME</string>
  </dict>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>AbandonProcessGroup</key>
  <true/>
  <key>ThrottleInterval</key>
  <integer>5</integer>
  <key>ProcessType</key>
  <string>Interactive</string>
  <key>StandardOutPath</key>
  <string>$HOME/Library/Logs/antigravity-context-meter.log</string>
  <key>StandardErrorPath</key>
  <string>$HOME/Library/Logs/antigravity-context-meter.log</string>
</dict>
</plist>
EOF

cat > "$SYNC_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.antigravity-cn.autoupdate</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string>
    <string>$OPS_DIR/sync-i18n.sh</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    <key>HOME</key>
    <string>$HOME</string>
  </dict>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Hour</key>
    <integer>12</integer>
    <key>Minute</key>
    <integer>0</integer>
  </dict>
  <key>ProcessType</key>
  <string>Background</string>
  <key>StandardOutPath</key>
  <string>$HOME/Library/Logs/antigravity-autoupdate.log</string>
  <key>StandardErrorPath</key>
  <string>$HOME/Library/Logs/antigravity-autoupdate.log</string>
</dict>
</plist>
EOF

APP_VER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$OFFICIAL_APP/Contents/Info.plist" 2>/dev/null || echo "")
"$NODE_BIN" -e "
const fs = require('fs');
const [stateFile, tag, appVer, sha, preset, zhFlag] = process.argv.slice(1);
fs.writeFileSync(stateFile, JSON.stringify({
  viewerTag: tag,
  viewerVersion: tag.replace(/^v/, ''),
  viewerPinned: true,
  quotaStalePatchedMs: 2100000,
  preset,
  chineseEnabled: zhFlag === '1',
  appVersion: appVer,
  i18nSha: sha,
  lastCheckedAt: new Date().toISOString(),
  updatedAt: new Date().toISOString()
}, null, 2) + '\n', 'utf8');
" "$OPS_DIR/state.json" "$VIEWER_TAG" "$APP_VER" "$LATEST_SHA" "$PRESET" "$ENABLE_CHINESE"

/usr/bin/plutil -lint "$METER_PLIST" >/dev/null
/usr/bin/plutil -lint "$SYNC_PLIST" >/dev/null

if [ "$SKIP_LAUNCHCTL" != "1" ]; then
  /bin/launchctl bootout "gui/$UID_NUM/com.elviscjn.antigravity-context-meter" >/dev/null 2>&1 || true
  /bin/launchctl bootstrap "gui/$UID_NUM" "$METER_PLIST"
  if [ "$ENABLE_CHINESE" -eq 1 ] && [ ! -f "$LEGACY_SYNC_PLIST" ]; then
    /bin/launchctl bootout "gui/$UID_NUM/com.antigravity-cn.autoupdate" >/dev/null 2>&1 || true
    /bin/launchctl bootstrap "gui/$UID_NUM" "$SYNC_PLIST"
  fi
fi

echo "==> 校验启动器签名完整性..."
/usr/bin/codesign --verify --deep --strict "$LAUNCHER_APP"
if [ "$SKIP_LAUNCHCTL" != "1" ]; then
  /usr/bin/codesign --verify --deep --strict "$OFFICIAL_APP"
fi

echo ""
echo "✅ 安装完成！(version=$VIEWER_TAG, preset=$PRESET, chinese=$ENABLE_CHINESE)"
echo "   启动方式：在「应用程序」或启动台打开「Antigravity 中文版」"
echo "   诊断命令：node \"$OPS_DIR/doctor.js\""
echo "   验收命令：node \"$OPS_DIR/verify-live-ui.js\" --preset $PRESET$([ "$ENABLE_CHINESE" -eq 0 ] && printf ' --no-chinese')"
echo "   升级命令：sh \"$OPS_DIR/update.sh\""
