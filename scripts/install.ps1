#Requires -Version 5.1
<#
  Antigravity 中文版 (antigravity-cn) — Windows 一键免改盘安装器 (v1.1.0)
  承诺：绝对不修改官方 Antigravity 安装目录与 app.asar，保留官方数字签名。
  支持参数：-Preset a1|a2  -NoChinese  -Tag <tag|latest>
#>

param(
  [ValidateSet('a1', 'a2')]
  [string]$Preset = 'a1',
  [switch]$NoChinese,
  [string]$Tag = ''
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$ViewerRepo = 'elviscjn-cjn/antigravity-context-viewer'
$I18nRepo   = 'antigravity-cn-community/Antigravity-Chinese-Localization'
$RepoRaw    = 'https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main'
$BaseDir    = if ($env:AG_CN_VIEWER_DIR) { $env:AG_CN_VIEWER_DIR } else { Join-Path $env:LOCALAPPDATA 'antigravity-context-viewer' }
$OpsDir     = if ($env:AG_CN_OPS_DIR) { $env:AG_CN_OPS_DIR } else { Join-Path $env:LOCALAPPDATA 'antigravity-zh-ops' }
$StateDir   = Join-Path $env:LOCALAPPDATA 'AntigravityContextMeter'
$AgyCfgDir  = Join-Path $env:USERPROFILE '.gemini\antigravity'
$DesktopDir = if ($env:AG_CN_DESKTOP_DIR) { $env:AG_CN_DESKTOP_DIR } else { [Environment]::GetFolderPath('Desktop') }
$SkipTasks  = ($env:AG_CN_SKIP_SCHTASKS -eq '1')
$ForceNoGit = ($env:AG_CN_NO_GIT -eq '1')
$ScriptDir  = if ($PSScriptRoot) { $PSScriptRoot } else { '' }

if (-not $Tag -and $env:AG_CN_VIEWER_TAG) { $Tag = $env:AG_CN_VIEWER_TAG }
$EnableChinese = -not $NoChinese

function Fetch-OrCopy([string]$Rel, [string]$Dst) {
  if ($ScriptDir -and (Test-Path (Join-Path $ScriptDir $Rel))) {
    Copy-Item -Force (Join-Path $ScriptDir $Rel) $Dst
  } else {
    Invoke-WebRequest -UseBasicParsing -Uri "$RepoRaw/scripts/$Rel" -OutFile $Dst
  }
}

Write-Host "==> 检查 Node.js 与官方客户端 (Preset=$Preset, Chinese=$EnableChinese)..."
$NodeCmd = Get-Command node -ErrorAction SilentlyContinue
if (-not $NodeCmd) { throw '未检测到 Node.js (>= 22.4.0)，请先前往 https://nodejs.org 安装。' }
$NodeExe = $NodeCmd.Source
$NodeMajor = [int](& $NodeExe -e "console.log(process.versions.node.split('.')[0])")
if ($NodeMajor -lt 22) { throw 'Node.js 版本过低，需要 >= 22.4.0。' }

$AgyCandidates = @(
  $env:AG_CN_OFFICIAL_EXE,
  (Join-Path $env:LOCALAPPDATA 'Programs\Antigravity\Antigravity.exe'),
  (Join-Path $env:ProgramFiles 'Antigravity\Antigravity.exe')
) | Where-Object { $_ }
$AgyExe = $AgyCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $AgyExe) { throw '未找到官方 Antigravity.exe，请先安装官方 Antigravity 客户端。' }

New-Item -ItemType Directory -Force -Path $OpsDir, $StateDir, $AgyCfgDir, $DesktopDir | Out-Null
$TmpDir = Join-Path $env:TEMP ('agy-cn-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $TmpDir | Out-Null

try {
  # 读取单一真相源 manifest.json
  $ManifestPath = Join-Path $TmpDir 'manifest.json'
  $LocalManifest = if ($ScriptDir) { Join-Path (Split-Path $ScriptDir -Parent) 'manifest.json' } else { '' }
  if ($LocalManifest -and (Test-Path $LocalManifest)) {
    Copy-Item -Force $LocalManifest $ManifestPath
  } else {
    try {
      Invoke-WebRequest -UseBasicParsing -Uri "$RepoRaw/manifest.json" -OutFile $ManifestPath
    } catch {
      '{"verifiedViewerTag":"v1.0.65","i18n":{"sha":""}}' | Set-Content -Path $ManifestPath -Encoding UTF8
    }
  }
  $Manifest = Get-Content -Raw -Encoding UTF8 $ManifestPath | ConvertFrom-Json
  $ViewerTag = if ($Tag -eq 'latest') {
    (Invoke-RestMethod -Uri "https://api.github.com/repos/$ViewerRepo/releases/latest" -Headers @{ 'User-Agent' = 'antigravity-cn-installer' }).tag_name
  } elseif ($Tag) {
    $Tag
  } else {
    $Manifest.verifiedViewerTag
  }
  if (-not $ViewerTag) { $ViewerTag = 'v1.0.65' }

  Fetch-OrCopy 'apply-patches.js' (Join-Path $OpsDir 'apply-patches.js')
  Fetch-OrCopy 'merge-i18n.js'    (Join-Path $OpsDir 'merge-i18n.js')
  Fetch-OrCopy 'verify-live-ui.js' (Join-Path $OpsDir 'verify-live-ui.js')
  Fetch-OrCopy 'doctor.js'        (Join-Path $OpsDir 'doctor.js')

  Write-Host "==> 拉取上游运行时 ($ViewerRepo @ $ViewerTag)..."
  $StageViewer = Join-Path $TmpDir 'viewer'
  $GitCmd = Get-Command git -ErrorAction SilentlyContinue
  if ((-not $ForceNoGit) -and $GitCmd) {
    & $GitCmd.Source clone --depth 1 --branch $ViewerTag "https://github.com/$ViewerRepo.git" $StageViewer | Out-Null
    Remove-Item -Recurse -Force (Join-Path $StageViewer '.git') -ErrorAction SilentlyContinue
  } else {
    Write-Host '   (使用免 git ZIP 通道下载)'
    $ZipFile = Join-Path $TmpDir 'viewer.zip'
    $ExtractDir = Join-Path $TmpDir 'zip_extract'
    Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/$ViewerRepo/zip/refs/tags/$ViewerTag" -OutFile $ZipFile
    Expand-Archive -Path $ZipFile -DestinationPath $ExtractDir -Force
    $Inner = Get-ChildItem -Path $ExtractDir -Directory | Select-Object -First 1
    if (-not $Inner) { throw 'ZIP 解压失败。' }
    Move-Item $Inner.FullName $StageViewer
  }

  $I18nSha = if ($Manifest.i18n -and $Manifest.i18n.sha) { $Manifest.i18n.sha } else { '' }
  if ($EnableChinese) {
    Write-Host '==> 合并社区最新汉化词库...'
    try {
      $Commit = Invoke-RestMethod -Uri "https://api.github.com/repos/$I18nRepo/commits/master" -Headers @{ 'User-Agent' = 'antigravity-cn-installer' }
      if ($Commit.sha) { $I18nSha = $Commit.sha }
    } catch {}
    if (-not $I18nSha) { throw '无法获取汉化词库 commit SHA。' }
    $DictFile = Join-Path $TmpDir 'dictionary.js'
    Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/$I18nRepo/$I18nSha/src/dictionary.js" -OutFile $DictFile
    & $NodeExe (Join-Path $OpsDir 'merge-i18n.js') $DictFile (Join-Path $StageViewer 'i18n\zh-CN.json')
  } else {
    Write-Host '==> 已指定 -NoChinese，跳过汉化词库合并（官方原生中文模式）。'
  }

  Write-Host '==> 应用语义化 35 分钟额度过期阈值补丁并审计开关...'
  & $NodeExe (Join-Path $OpsDir 'apply-patches.js') $StageViewer --audit-switches
  if ($LASTEXITCODE -ne 0) { throw '补丁或开关审计失败。' }

  if (Test-Path $BaseDir) {
    $Bak = "$BaseDir.bak"
    if (Test-Path $Bak) { Remove-Item -Recurse -Force $Bak }
    Move-Item $BaseDir $Bak
  }
  Move-Item $StageViewer $BaseDir

  Write-Host "==> 写入预设配置 (Preset=$Preset, Chinese=$EnableChinese)..."
  $ZhFlag = if ($EnableChinese) { '1' } else { '0' }
  $PresetScript = @"
const fs = require('fs');
const path = require('path');
const [stateDir, cfgDir, preset, zhFlag] = process.argv.slice(1);
const chineseOn = zhFlag === '1';

const modPath = path.join(stateDir, 'modules.json');
let mod = { schemaVersion: '0.8.8', modules: {} };
try { mod = JSON.parse(fs.readFileSync(modPath, 'utf8')); } catch {}
mod.modules = mod.modules || {};
mod.modules.meter = { ...(mod.modules.meter || {}), enabled: true };
mod.modules.chinese = { ...(mod.modules.chinese || {}), enabled: chineseOn, language: chineseOn ? 'zh-CN' : 'en', brandTitle: 'english', desktopOnly: true, lastUpdated: new Date().toISOString() };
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
"@
  & $NodeExe -e $PresetScript $StateDir $AgyCfgDir $Preset $ZhFlag

  Write-Host '==> 生成无黑框三态启动器与桌面快捷方式...'
  $ChineseArg = if ($EnableChinese) { ", '--chinese'" } else { '' }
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
    Start-Process -FilePath `$NodeExe -ArgumentList @(`$CliJs, 'watch', '--no-launch', '--persistent', '--live-only'$ChineseArg) -WindowStyle Hidden
  }
}

`$procs = Get-CimInstance Win32_Process -Filter "Name='Antigravity.exe'" | Where-Object { `$_.CommandLine -notlike '*--type=*' }
if (`$procs) {
  `$withCdp = `$procs | Where-Object { `$_.CommandLine -like '*--remote-debugging-port=*' }
  if (`$withCdp) {
    Ensure-Watcher
    Start-Process -FilePath `$NodeExe -ArgumentList @(`$CliJs, 'live', '--no-launch'$ChineseArg) -WindowStyle Hidden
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
  `$procs | ForEach-Object { Stop-Process -Id `$_.ProcessId }
  Start-Sleep -Milliseconds 1200
}

Ensure-Watcher
Start-Process -FilePath `$AgyExe -ArgumentList @("--remote-debugging-port=`$Port")
"@
  [System.IO.File]::WriteAllText($LaunchPs1, $LaunchContent, (New-Object System.Text.UTF8Encoding($true)))

  $VbsPath = Join-Path $OpsDir 'launch-zh.vbs'
  $VbsContent = "CreateObject(""WScript.Shell"").Run ""powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """"$LaunchPs1"""""", 0, False"
  [System.IO.File]::WriteAllText($VbsPath, $VbsContent, [System.Text.Encoding]::Unicode)

  # 通过 ASCII 临时名绕过 WScript.Shell COM 在英文 Windows (CP1252) 下的中文文件名乱码 (???) 问题
  $Wsh = New-Object -ComObject WScript.Shell
  $TempLnk = Join-Path $DesktopDir 'Antigravity-CN.tmp.lnk'
  $FinalLnk = Join-Path $DesktopDir 'Antigravity 中文版.lnk'
  $Shortcut = $Wsh.CreateShortcut($TempLnk)
  $Shortcut.TargetPath = 'wscript.exe'
  $Shortcut.Arguments = "`"$VbsPath`""
  $Shortcut.IconLocation = "$AgyExe,0"
  $Shortcut.WorkingDirectory = $OpsDir
  $Shortcut.Save()
  Move-Item -Force -Path $TempLnk -Destination $FinalLnk

  if (-not $SkipTasks) {
    Write-Host '==> 配置登录自启计划任务（无黑框后台守护）...'
    $TaskName = 'AntigravityCN-Watcher'
    $Action = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "`"$VbsPath`""
    $Trigger = New-ScheduledTaskTrigger -AtLogOn
    Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger -Force | Out-Null
  }

  Write-Host ''
  Write-Host "✅ 安装完成！(version=$ViewerTag, preset=$Preset, chinese=$EnableChinese)"
  Write-Host '   启动方式：双击桌面「Antigravity 中文版」快捷方式'
  Write-Host "   诊断命令：node `"$OpsDir\doctor.js`""
  Write-Host "   验收命令：node `"$OpsDir\verify-live-ui.js`" --preset $Preset$(if ($NoChinese) { ' --no-chinese' })"
} finally {
  Remove-Item -Recurse -Force $TmpDir -ErrorAction SilentlyContinue
}
