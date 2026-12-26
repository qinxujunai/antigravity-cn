#Requires -Version 5.1
<#
  Antigravity 中文版 (antigravity-cn) — Windows 一键免改盘安装器
  承诺：绝对不修改官方 Antigravity 安装目录与 app.asar，保留官方数字签名。
  特性：A1 原版克制预设（经典顶栏 + 左下角切号菜单）+ 35 分钟过期阈值补丁 + 无黑框三态启动器。
#>

$ErrorActionPreference = 'Stop'

$ViewerTag = 'v1.0.65'
$BaseDir   = Join-Path $env:LOCALAPPDATA 'antigravity-context-viewer'
$OpsDir    = Join-Path $env:LOCALAPPDATA 'antigravity-zh-ops'
$StateDir  = Join-Path $env:LOCALAPPDATA 'AntigravityContextMeter'
$AgyCfgDir = Join-Path $env:USERPROFILE '.gemini\antigravity'
$RepoRaw   = 'https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main'
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { '' }

function Fetch-OrCopy([string]$Rel, [string]$Dst) {
  if ($ScriptDir -and (Test-Path (Join-Path $ScriptDir $Rel))) {
    Copy-Item -Force (Join-Path $ScriptDir $Rel) $Dst
  } else {
    Invoke-WebRequest -UseBasicParsing -Uri "$RepoRaw/scripts/$Rel" -OutFile $Dst
  }
}

Write-Host '==> 检查 Node.js 与 Git...'
$NodeCmd = Get-Command node -ErrorAction SilentlyContinue
if (-not $NodeCmd) { throw '未检测到 Node.js (>= 22.4.0)，请先前往 https://nodejs.org 安装。' }
$NodeExe = $NodeCmd.Source
$NodeMajor = [int](& $NodeExe -e "console.log(process.versions.node.split('.')[0])")
if ($NodeMajor -lt 22) { throw "Node.js 版本过低，需要 >= 22.4.0。" }
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw '未检测到 git，请先安装 Git for Windows。' }

$AgyCandidates = @(
  (Join-Path $env:LOCALAPPDATA 'Programs\Antigravity\Antigravity.exe'),
  (Join-Path $env:ProgramFiles 'Antigravity\Antigravity.exe')
)
$AgyExe = $AgyCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $AgyExe) { throw '未找到官方 Antigravity.exe，请先安装官方 Antigravity 客户端。' }

New-Item -ItemType Directory -Force -Path $OpsDir, $StateDir, $AgyCfgDir | Out-Null
$TmpDir = Join-Path $env:TEMP ("agy-cn-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $TmpDir | Out-Null

try {
  Fetch-OrCopy 'apply-patches.js' (Join-Path $OpsDir 'apply-patches.js')
  Fetch-OrCopy 'merge-i18n.js'    (Join-Path $OpsDir 'merge-i18n.js')
  Fetch-OrCopy 'verify-live-ui.js' (Join-Path $OpsDir 'verify-live-ui.js')

  Write-Host "==> 拉取锁定稳定版 $ViewerTag ..."
  $StageViewer = Join-Path $TmpDir 'viewer'
  git clone --depth 1 --branch $ViewerTag https://github.com/elviscjn-cjn/antigravity-context-viewer.git $StageViewer | Out-Null
  Remove-Item -Recurse -Force (Join-Path $StageViewer '.git') -ErrorAction SilentlyContinue

  Write-Host '==> 合并社区最新汉化词库...'
  $Commit = Invoke-RestMethod -Uri 'https://api.github.com/repos/antigravity-cn-community/Antigravity-Chinese-Localization/commits/master' -Headers @{ 'User-Agent' = 'antigravity-cn-installer' }
  $DictFile = Join-Path $TmpDir 'dictionary.js'
  Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/antigravity-cn-community/Antigravity-Chinese-Localization/$($Commit.sha)/src/dictionary.js" -OutFile $DictFile
  & $NodeExe (Join-Path $OpsDir 'merge-i18n.js') $DictFile (Join-Path $StageViewer 'i18n\zh-CN.json')

  Write-Host '==> 应用 35 分钟额度过期阈值补丁...'
  & $NodeExe (Join-Path $OpsDir 'apply-patches.js') $StageViewer

  if (Test-Path $BaseDir) {
    $Bak = "$BaseDir.bak"
    if (Test-Path $Bak) { Remove-Item -Recurse -Force $Bak }
    Move-Item $BaseDir $Bak
  }
  Move-Item $StageViewer $BaseDir

  Write-Host '==> 写入 A1 原版克制预设...'
  $PresetScript = @"
const fs = require('fs');
const path = require('path');
const modPath = path.join(process.argv[1], 'modules.json');
let mod = { schemaVersion: '0.8.8', modules: {} };
try { mod = JSON.parse(fs.readFileSync(modPath, 'utf8')); } catch {}
mod.modules = mod.modules || {};
mod.modules.meter = { ...(mod.modules.meter || {}), enabled: true };
mod.modules.chinese = { ...(mod.modules.chinese || {}), enabled: true, language: 'zh-CN', brandTitle: 'english', desktopOnly: true, lastUpdated: new Date().toISOString() };
fs.writeFileSync(modPath, JSON.stringify(mod, null, 2) + '\n', 'utf8');

const planPath = path.join(process.argv[2], 'custom_plan_v1.json');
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
  sidebarAccountWidgetEnabled: true,
  sessionFourViewsEnabled: false,
  sessionStatusPillEnabled: false,
  radialOrbEnabled: false,
  floatingOrbHidden: true,
  radialBottombarEnabled: false,
  showTopbarThemeSwitch: false
};
cp.updatedAt = new Date().toISOString();
fs.writeFileSync(planPath, JSON.stringify(cp, null, 2) + '\n', 'utf8');
"@
  & $NodeExe -e $PresetScript $StateDir $AgyCfgDir

  Write-Host '==> 生成无黑框三态启动器与桌面快捷方式...'
  $LaunchPs1 = Join-Path $OpsDir 'launch-zh.ps1'
  $LaunchContent = @"
`$ErrorActionPreference = 'SilentlyContinue'
`$AgyExe = '$AgyExe'
`$NodeExe = '$NodeExe'
`$CliJs = '$BaseDir\cli.js'
`$Port = 58321

function Ensure-Watcher {
  `$running = Get-CimInstance Win32_Process | Where-Object { `$_.CommandLine -like '*antigravity-context-viewer*cli.js*watch*' }
  if (-not `$running) {
    Start-Process -FilePath `$NodeExe -ArgumentList @(`$CliJs, 'watch', '--no-launch', '--persistent', '--live-only', '--chinese') -WindowStyle Hidden
  }
}

`$procs = Get-CimInstance Win32_Process -Filter "Name='Antigravity.exe'" | Where-Object { `$_.CommandLine -notlike '*--type=*' }
if (`$procs) {
  `$withCdp = `$procs | Where-Object { `$_.CommandLine -like '*--remote-debugging-port=*' }
  if (`$withCdp) {
    Ensure-Watcher
    Start-Process -FilePath `$NodeExe -ArgumentList @(`$CliJs, 'live', '--no-launch', '--chinese') -WindowStyle Hidden
    exit 0
  }
  Add-Type -AssemblyName System.Windows.Forms
  `$ans = [System.Windows.Forms.MessageBox]::Show(
    '检测到 Antigravity 原版英文版正在运行，但未开启调试端口。是否关闭后以中文版模式重启？',
    'Antigravity 中文版',
    [System.Windows.Forms.MessageBoxButtons]::YesNo,
    [System.Windows.Forms.MessageBoxIcon]::Question
  )
  if (`$ans -ne [System.Windows.Forms.DialogResult]::Yes) { exit 0 }
  `$procs | ForEach-Object { Stop-Process -Id `$_.ProcessId -Force:$false }
  Start-Sleep -Milliseconds 1200
}

Ensure-Watcher
Start-Process -FilePath `$AgyExe -ArgumentList @("--remote-debugging-port=`$Port")
"@
  Set-Content -Path $LaunchPs1 -Value $LaunchContent -Encoding UTF8

  $VbsPath = Join-Path $OpsDir 'launch-zh.vbs'
  $VbsContent = "CreateObject(""WScript.Shell"").Run ""powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """"$LaunchPs1"""""", 0, False"
  Set-Content -Path $VbsPath -Value $VbsContent -Encoding ASCII

  $Wsh = New-Object -ComObject WScript.Shell
  $Desktop = [Environment]::GetFolderPath('Desktop')
  $Shortcut = $Wsh.CreateShortcut((Join-Path $Desktop 'Antigravity 中文版.lnk'))
  $Shortcut.TargetPath = 'wscript.exe'
  $Shortcut.Arguments = "`"$VbsPath`""
  $Shortcut.IconLocation = "$AgyExe,0"
  $Shortcut.WorkingDirectory = $OpsDir
  $Shortcut.Save()

  Write-Host '==> 配置登录自启计划任务（无黑框后台守护）...'
  $TaskName = 'AntigravityCN-Watcher'
  $Action = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "`"$VbsPath`""
  $Trigger = New-ScheduledTaskTrigger -AtLogOn
  Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger -Force | Out-Null

  Write-Host ''
  Write-Host '✅ 安装完成！'
  Write-Host '   启动方式：双击桌面「Antigravity 中文版」快捷方式'
  Write-Host "   自检命令：node `"$OpsDir\verify-live-ui.js`""
} finally {
  Remove-Item -Recurse -Force $TmpDir -ErrorAction SilentlyContinue
}
