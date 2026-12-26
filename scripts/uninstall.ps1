#Requires -Version 5.1
<#
  Antigravity 中文版 (antigravity-cn) — Windows 一键干净卸载器
  绝不触碰官方 Antigravity 安装目录与数字签名。
#>

$ErrorActionPreference = 'SilentlyContinue'

$BaseDir    = if ($env:AG_CN_VIEWER_DIR) { $env:AG_CN_VIEWER_DIR } else { Join-Path $env:LOCALAPPDATA 'antigravity-context-viewer' }
$OpsDir     = if ($env:AG_CN_OPS_DIR) { $env:AG_CN_OPS_DIR } else { Join-Path $env:LOCALAPPDATA 'antigravity-zh-ops' }
$DesktopDir = if ($env:AG_CN_DESKTOP_DIR) { $env:AG_CN_DESKTOP_DIR } else { [Environment]::GetFolderPath('Desktop') }
$SkipTasks  = ($env:AG_CN_SKIP_SCHTASKS -eq '1')
$LnkPath    = Join-Path $DesktopDir 'Antigravity 中文版.lnk'

Write-Host '==> 停止并移除计划任务与后台守护...'
if (-not $SkipTasks) {
  Unregister-ScheduledTask -TaskName 'AntigravityCN-Watcher' -Confirm:$false
  if (Test-Path (Join-Path $BaseDir 'cli.js')) {
    node (Join-Path $BaseDir 'cli.js') stop-watch
  }
}

Write-Host '==> 删除桌面快捷方式与本地运行时...'
Remove-Item -Force $LnkPath -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force $BaseDir, "$BaseDir.bak", $OpsDir -ErrorAction SilentlyContinue

Write-Host '✅ 卸载完成！官方 Antigravity 未受任何影响。'
